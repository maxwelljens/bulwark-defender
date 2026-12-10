@tool
extends RefCounted

const PROFILES_PATH := "res://collision_profiles.json"
const BODY_NAME := "CollisionBody"
const SHAPE_NAME := "CollisionShape"
const MIN_BOX_THICKNESS := 0.02
const IMPORT_SCRIPT_PATH := "res://addons/collision_generator/collision_import.gd"

const FALLBACK_DEFAULT := {"profile": "convex", "collision_layer": 1, "collision_mask": 1}


static func load_profiles() -> Dictionary:
	var text := FileAccess.get_file_as_string(PROFILES_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and (parsed as Dictionary).has("default"):
		return parsed as Dictionary
	push_warning("Collision Generator: cannot read %s, using fallback profile." % PROFILES_PATH)
	return {"default": FALLBACK_DEFAULT.duplicate(), "rules": []}


static func match_profile(source_file: String, profiles: Dictionary) -> Dictionary:
	var base_name := source_file.get_file().get_basename()
	var default_prof: Dictionary = profiles.get("default", FALLBACK_DEFAULT)
	var result: Dictionary = default_prof.duplicate()
	var rules: Array = profiles.get("rules", [])
	for rule: Dictionary in rules:
		var patterns: Array = rule.get("match", [])
		for pattern: String in patterns:
			if base_name.matchn(pattern):
				for key in rule:
					if key != "match" and key != "comment":
						result[key] = rule[key]
				result["matched"] = str(rule.get("comment", pattern))
				return _typed(result)
	result["matched"] = "default"
	return _typed(result)


static func attach_collision(mi: MeshInstance3D, prof: Dictionary, scene_root: Node) -> bool:
	var kind := str(prof.get("profile", "convex"))
	if kind == "none":
		return false
	if _is_ignored(mi.name):
		return false
	if mi.mesh == null:
		return false

	# Idempotency: free a previously generated body (import context, no tree, no queue_free).
	var existing := mi.get_node_or_null(BODY_NAME)
	if existing != null:
		existing.free()

	var aabb := mi.mesh.get_aabb()
	var shape: Shape3D = null
	var offset := Vector3.ZERO
	match kind:
		"box":
			shape = _box_from_aabb(aabb)
			offset = aabb.position + aabb.size * 0.5
		"trimesh":
			shape = mi.mesh.create_trimesh_shape()
		_:
			shape = mi.mesh.create_convex_shape(true, true)
	if shape == null:
		# Degenerate mesh: a thin AABB box is still better than no collision.
		shape = _box_from_aabb(aabb)
		offset = aabb.position + aabb.size * 0.5

	var body := StaticBody3D.new()
	body.name = BODY_NAME
	body.collision_layer = int(prof.get("collision_layer", 1))
	body.collision_mask = int(prof.get("collision_mask", 1))

	var cs := CollisionShape3D.new()
	cs.name = SHAPE_NAME
	cs.shape = shape
	cs.position = offset
	body.add_child(cs)
	mi.add_child(body)

	# PackedScene only saves nodes owned by the scene root; without this the body vanishes on save.
	body.owner = scene_root
	cs.owner = scene_root
	return true


static func process_scene(scene: Node, source_file: String, profiles: Dictionary) -> Dictionary:
	var prof := match_profile(source_file, profiles)
	var meshes := 0
	var bodies := 0
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		# Collect children before attaching: the generated body/shape must never be walked.
		for child in n.get_children():
			stack.append(child)
		if n is MeshInstance3D:
			meshes += 1
			if attach_collision(n as MeshInstance3D, prof, scene):
				bodies += 1
	return {
		"meshes": meshes,
		"bodies": bodies,
		"profile": prof["profile"],
		"matched": prof["matched"],
		"source_file": source_file,
	}


static func audit_scene(scene: Node, source_file: String, profiles: Dictionary) -> Dictionary:
	var prof := match_profile(source_file, profiles)
	var meshes := 0
	var with_col := 0
	var missing: Array[String] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child in n.get_children():
			stack.append(child)
		if n is not MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		if _is_ignored(mi.name) or mi.mesh == null:
			continue
		meshes += 1
		if _has_valid_collision(mi):
			with_col += 1
		else:
			missing.append(String(mi.name))
	return {
		"source_file": source_file,
		"profile": prof["profile"],
		"matched": prof["matched"],
		"meshes": meshes,
		"with_col": with_col,
		"missing": missing,
		"ok": prof["profile"] == "none" or with_col == meshes,
	}


static func list_model_files() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_model_files("res://models", out)
	out.sort()
	return out


static func _collect_model_files(path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file in dir.get_files():
		if file.ends_with(".glb"):
			out.append(path.path_join(file))
	for subdir in dir.get_directories():
		_collect_model_files(path.path_join(subdir), out)


static func _has_valid_collision(mi: MeshInstance3D) -> bool:
	var body := mi.get_node_or_null(BODY_NAME)
	if body is not StaticBody3D:
		return false
	for child in body.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape != null:
			return true
	return false


static func _is_ignored(node_name: StringName) -> bool:
	return String(node_name).begins_with("(_ignore)")


static func _box_from_aabb(aabb: AABB) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = Vector3(
		maxf(aabb.size.x, MIN_BOX_THICKNESS),
		maxf(aabb.size.y, MIN_BOX_THICKNESS),
		maxf(aabb.size.z, MIN_BOX_THICKNESS)
	)
	return box


static func _typed(prof: Dictionary) -> Dictionary:
	prof["profile"] = str(prof.get("profile", "convex"))
	prof["collision_layer"] = int(prof.get("collision_layer", 1))
	prof["collision_mask"] = int(prof.get("collision_mask", 1))
	prof["matched"] = str(prof.get("matched", "default"))
	return prof
