@tool
@icon("res://addons/at-icons/node3d/gem.svg")
class_name Item
extends RigidBody3D
## A world loot object. Its visuals come from ItemData.model_scene.
##
## In the editor it previews data.model_scene under model_root and hides the
## authored placeholder, which stays as the data-less fallback (hidden, never
## freed: freeing it in the editor would destroy the saved scene). The preview
## node is owner = null so it is never saved.

signal changed

@export_category("Data")
## Static definition (name, rarity, icon, model, slot...).
@export var data: ItemData:
	set(value):
		data = value
		_refresh_preview()

@export_category("Nodes")
## Container the data model is instantiated under.
@export var model_root: Node3D
## World collider, refitted to the built model (see _fit_collision_shape).
@export var collision_shape: CollisionShape3D

## Rounds left in this instance's magazine; -1 means not yet initialised.
var rounds_in_magazine: int = -1
## Gold rounds at the top of the stack: shown at the right edge of the live
## cartridges and consumed before normal rounds; set by a successful active
## reload. Weapons only in practice.
var bonus_rounds: int = 0
## Carried items keep their physics state but are hidden, inert and removed from
## world collision queries.
var carried: bool = false

var _model_built: bool = false
## World collision layer saved on carry; 0 while not carried.
var _world_collision_layer: int = 0
## Editor preview instance of data.model_scene (owner = null, never saved).
var _preview: Node3D


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		# @tool: the preview is built in _ready; never free authored children.
		return
	# Runs before child OccludedOutline._ready(), so its meshes are outlined.
	# Guarded because reparenting (carrying/dropping) re-enters the tree.
	if _model_built or data == null or data.model_scene == null or model_root == null:
		return
	_model_built = true
	var model := data.model_scene.instantiate() as Node3D
	if model == null:
		return
	for child in model_root.get_children():
		child.free()
	model_root.add_child(model)
	_fit_collision_shape()


## Editor-only; rebuilds the preview after a data change.
func _refresh_preview() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_build_preview()


## Shows data.model_scene under model_root, hiding the authored placeholder.
## Exposed unguarded so probes can call it; it never touches the collision box,
## which would serialize shape overrides on scene save.
func _build_preview() -> void:
	if model_root == null:
		return
	var model: Node3D = null
	if data != null and data.model_scene != null:
		model = data.model_scene.instantiate() as Node3D
	if _preview != null and is_instance_valid(_preview):
		_preview.free()
	_preview = model
	for child in model_root.get_children():
		if child is Node3D:
			(child as Node3D).visible = _preview == null
	if _preview == null:
		return
	# shortcut: hiding the placeholder is visual only, so saving item.tscn with
	# a preview active can persist visible = false on it; upgrade to a preview
	# root node if that ever matters.
	_preview.owner = null
	model_root.add_child(_preview)


## Replaces the authored rifle-sized box with one fitted to the built model, so a
## small model such as a magazine rests on the floor instead of floating on it.
## The box is created fresh: item.tscn's authored shape is shared by every
## instance. A model with no meshes keeps the authored box.
func _fit_collision_shape() -> void:
	if collision_shape == null:
		return
	var bounds := _model_bounds()
	if bounds.size == Vector3.ZERO:
		return
	var box := BoxShape3D.new()
	box.size = bounds.size
	collision_shape.shape = box
	collision_shape.position = bounds.get_center()


## Combined mesh AABB in this item's space. Walks local transforms because the
## built model is not inside the tree yet when _enter_tree fits the box, where
## global transforms are unavailable.
func _model_bounds() -> AABB:
	var bounds := AABB()
	var first := true
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var local := mesh.transform
		var ancestor := mesh.get_parent() as Node3D
		while ancestor != null and ancestor != self:
			local = ancestor.transform * local
			ancestor = ancestor.get_parent() as Node3D
		if first:
			bounds = local * mesh.get_aabb()
			first = false
		else:
			bounds = bounds.merge(local * mesh.get_aabb())
	return bounds


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	if rounds_in_magazine < 0:
		if data is WeaponData:
			rounds_in_magazine = (data as WeaponData).magazine_size
		elif data is MagazineData:
			rounds_in_magazine = (data as MagazineData).max_rounds


func set_rounds(value: int) -> void:
	rounds_in_magazine = maxi(value, 0)
	changed.emit()


## Live carried weight: a magazine weighs its authored full weight in proportion
## to the rounds left in it.
func get_weight() -> float:
	if data == null:
		return 0.0
	var magazine := data as MagazineData
	if magazine == null or magazine.max_rounds <= 0:
		return data.weight
	return data.weight * maxi(rounds_in_magazine, 0) / magazine.max_rounds


func set_carried(value: bool) -> void:
	if carried == value:
		return
	carried = value
	visible = not value
	freeze = value
	process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	input_ray_pickable = not value
	if value:
		# A carried item must not intercept weapon or crosshair rays.
		_world_collision_layer = collision_layer
		collision_layer = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	else:
		collision_layer = _world_collision_layer
