@icon("res://addons/at-icons/node3d/gem.svg")
class_name Item
extends RigidBody3D
## A world loot object. Its visuals come from ItemData.model_scene.

signal changed

@export_category("Data")
## Static definition (name, rarity, icon, model, slot...).
@export var data: ItemData
@export_category("Nodes")
## Container the data model is instantiated under.
@export var model_root: Node3D

## Rounds left in this instance's magazine; -1 means not yet initialised.
var rounds_in_magazine: int = -1
## Carried items keep their physics state but are hidden, inert and removed from
## world collision queries.
var carried: bool = false

var _model_built: bool = false
## World collision layer saved on carry; 0 while not carried.
var _world_collision_layer: int = 0


func _enter_tree() -> void:
	# Runs before child OccludedOutline._ready(), so its meshes are outlined.
	# Guarded because reparenting (carrying/dropping) re-enters the tree.
	if _model_built or data == null or data.model_scene == null or model_root == null:
		return
	_model_built = true
	var model := data.model_scene.instantiate() as Node3D
	if model == null:
		return
	# The scene keeps an editor-visible placeholder; runtime uses the data model.
	for child in model_root.get_children():
		child.free()
	model_root.add_child(model)


func _ready() -> void:
	if rounds_in_magazine < 0 and data is WeaponData:
		rounds_in_magazine = (data as WeaponData).magazine_size


func set_rounds(value: int) -> void:
	rounds_in_magazine = maxi(value, 0)
	changed.emit()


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
