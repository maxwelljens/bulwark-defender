class_name MaterialChain
extends RefCounted
## Composes next_pass overlay chains on a visual subtree.
##
## Duplicates each mesh material under root and inserts a per-surface copy of
## overlay at the HEAD of its next_pass chain (copy.next_pass = previous head).
## A later overlay is inserted in front of an earlier one, so several overlays
## can stack. Duplicating the base material first keeps shared imported GLB
## resources untouched, and material_override is never used, so nothing the
## caller (or OccludedOutline, which appends at the chain tail) installed is
## replaced. Returns the inserted copies so callers can animate their uniforms;
## triggering, timing and animation are left to callers.
##
## Every installed override is recorded in `installed`; clear_installed must be
## called from the owning component's NOTIFICATION_PREDELETE, because a mesh
## that carries a material_override never registers its surface overrides as
## renderer dependencies and would otherwise query their destroyed RIDs.
##
## The returned copies are not identity-stable: OccludedOutline duplicates every
## link of the chain it finds, so an object insert_overlay returned may no longer
## be in the rendered chain. A caller that animates a link must pass a `tag` and
## resolve the live links with live_tagged before writing its uniforms.

## Inserts one copy of overlay per surface of every mesh under root and returns
## those copies. Meshes already recorded in installed are skipped, so callers can
## rescan after late-added meshes without stacking a second overlay. Installed
## overrides are appended to installed as [mesh, surface, material,
## previous_override]. A non-empty tag is written as `chain_tag` metadata on each
## copy, which survives later chain duplication, so live_tagged can find it.
static func insert_overlay(
	root: Node3D,
	overlay: Material,
	installed: Array = [],
	tag: StringName = &""
) -> Array[Material]:
	var copies: Array[Material] = []
	if root == null or overlay == null:
		return copies
	var done := {}
	for entry in installed:
		done[entry[0]] = true
	var meshes: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		meshes.append(root as MeshInstance3D)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	for mesh: MeshInstance3D in meshes:
		if done.has(mesh):
			continue
		_apply_to_mesh(mesh, overlay, copies, installed, tag)
	return copies


## Every currently rendered overlay link tagged `tag` reachable from the
## recorded entry's live chain head (material_override for surface -1, else the
## surface override material). Chain rewrites may replace overlay copies, so
## callers animating uniforms must resolve through this, not through the objects
## insert_overlay returned.
static func live_tagged(entry: Array, tag: StringName) -> Array[Material]:
	var found: Array[Material] = []
	# Checked before the cast: a freed object raises on `as`.
	if not is_instance_valid(entry[0]):
		return found
	var mesh := entry[0] as MeshInstance3D
	var surface: int = entry[1]
	var link: Material
	if surface < 0:
		link = mesh.material_override
	else:
		link = mesh.get_surface_override_material(surface)
	var depth := 0
	while link != null and depth < 64:
		if link.has_meta(&"chain_tag") and link.get_meta(&"chain_tag") == tag:
			found.append(link)
		link = link.next_pass
		depth += 1
	return found


## True when node is a mesh inside root: the cheap first filter for the
## SceneTree node_added rescan that overlay components run.
static func is_mesh_under(root: Node, node: Node) -> bool:
	return node is MeshInstance3D and root != null and is_instance_valid(root) \
		and (node == root or root.is_ancestor_of(node))


static func _apply_to_mesh(
	mesh: MeshInstance3D,
	overlay: Material,
	copies: Array[Material],
	installed: Array,
	tag: StringName
) -> void:
	if mesh.mesh == null:
		return
	if mesh.material_override != null:
		var wrapper := mesh.material_override.duplicate() as Material
		if wrapper == null:
			return
		var previous := mesh.material_override
		mesh.material_override = wrapper
		installed.append([mesh, -1, wrapper, previous])
		copies.append(_insert(wrapper, overlay, tag))
		return
	for surface: int in mesh.mesh.get_surface_count():
		var original := mesh.get_active_material(surface)
		if original == null:
			continue
		var wrapper := original.duplicate() as Material
		if wrapper == null:
			continue
		mesh.set_surface_override_material(surface, wrapper)
		installed.append([mesh, surface, wrapper, null])
		copies.append(_insert(wrapper, overlay, tag))


## Detaches overlays installed by insert_overlay so a later free cannot query
## destroyed material RIDs. Call from NOTIFICATION_PREDELETE.
static func clear_installed(installed: Array) -> void:
	for entry in installed:
		var record: Variant = entry[0]
		# Checked before the cast: a freed object raises on `as`.
		if not is_instance_valid(record):
			continue
		var mesh := record as MeshInstance3D
		if mesh.mesh == null:
			continue
		var surface: int = entry[1]
		var installed_material: Material = entry[2]
		if surface < 0:
			if mesh.material_override == installed_material:
				mesh.material_override = entry[3]
		elif surface < mesh.mesh.get_surface_count():
			if mesh.get_surface_override_material(surface) == installed_material:
				mesh.set_surface_override_material(surface, null)


static func _insert(wrapper: Material, overlay: Material, tag: StringName) -> Material:
	var copy := overlay.duplicate() as Material
	if tag != &"":
		# Metadata is carried by Material.duplicate(), so the tag survives an
		# OccludedOutline chain rewrite.
		copy.set_meta(&"chain_tag", tag)
	copy.next_pass = wrapper.next_pass
	wrapper.next_pass = copy
	return copy
