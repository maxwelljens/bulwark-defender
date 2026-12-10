@icon("res://addons/at-icons/node3d/crate.svg")
class_name Crate
extends StaticBody3D
## A loot crate opened by interaction: plays the lid animation and OpenSound,
## then delivers its loot sequentially — every deploy_delay it emits SmokeEffect,
## plays DeploySound and launches one ballistic Item, until the variant count
## is reached.
##
## _roll_loot() is the single extension point for future weighted loot tables;
## the deployment code only consumes the returned ItemData list. The crate root
## sits on the world+item layers (9) so the player hover ray finds it while it
## still blocks movement and shots.
##
## shortcut: the collision box is derived from the appended model's AABB at
## _ready; re-derive it if a crate ever swaps models at runtime.

enum CrateType { SMALL, MEDIUM, LARGE }
enum State { CLOSED, OPENING, EMPTY }

## Items deployed per variant.
const ITEM_COUNTS := {CrateType.SMALL: 1, CrateType.MEDIUM: 2, CrateType.LARGE: 3}
## Variant visual appended under crate_model; LARGE uses the wide crate.
const MODEL_SCENES := {
	CrateType.SMALL: preload("res://models/props/crate-small.glb"),
	CrateType.MEDIUM: preload("res://models/props/crate-medium.glb"),
	CrateType.LARGE: preload("res://models/props/crate-wide.glb"),
}
const ITEM_SCENE := preload("res://entities/item.tscn")
## The only loot definition that exists so far.
const DEFAULT_ITEM: ItemData = preload("res://data/items/xm_90.tres")

@export var crate_type: CrateType = CrateType.SMALL
## Seconds between deployments: the lid opens first, then one smoke/launch step
## runs every interval (the first step follows the lid by the same gap).
@export var deploy_delay: float = 0.6
## Horizontal arc, centred on the crate's front (-Z), through which items are
## launched; set 360 for a full circle. Rotate the crate instance to aim its loot.
@export var deploy_arc_degrees: float = 220.0

@export_category("Nodes")
@export var crate_model: Node3D
@export var collision_shape: CollisionShape3D
@export var open_sound: AudioStreamPlayer3D
@export var deploy_sound: AudioStreamPlayer3D
@export var smoke_effect: GPUParticles3D
@export var gleam_overlay: GleamOverlay

var _state: State = State.CLOSED
var _anim: AnimationPlayer
## Crate-local spawn point above the lid, clear of the crate's own collision.
var _deploy_point := Vector3.UP
## Rolled once when the deployment sequence starts.
var _loot: Array[ItemData] = []
var _deploy_index := 0


func _ready() -> void:
	if crate_model.get_child_count() == 0:
		crate_model.add_child(MODEL_SCENES[crate_type].instantiate())
	_anim = crate_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var bounds := _model_bounds()
	var box := BoxShape3D.new()
	box.size = bounds.size
	collision_shape.shape = box
	collision_shape.position = bounds.get_center()
	# Raised above the model so a spawned RigidBody cannot be depenetration-launched.
	_deploy_point = crate_model.transform * Vector3(
		bounds.get_center().x, bounds.end.y + 0.4, bounds.get_center().z
	)


## Duck-typed interaction entry point; only the first call does anything.
func interact() -> void:
	if _state != State.CLOSED:
		return
	_state = State.OPENING
	open_sound.play()
	if gleam_overlay != null:
		gleam_overlay.set_enabled(false)
	if _anim != null and _anim.has_animation(&"open"):
		_anim.play(&"open")
	get_tree().create_timer(deploy_delay).timeout.connect(_deploy_next)


## Loot table extension point: replace the constant roll with weighted
## probabilities per crate_type when more items exist.
func _roll_loot(count: int) -> Array[ItemData]:
	var loot: Array[ItemData] = []
	loot.resize(count)
	loot.fill(DEFAULT_ITEM)
	return loot


func _model_bounds() -> AABB:
	var bounds := AABB()
	for node in crate_model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var local := crate_model.global_transform.affine_inverse() * mesh.global_transform
		bounds = bounds.merge(local * mesh.get_aabb())
	return bounds


## One deployment step: smoke, DeploySound and a single ballistic item, then
## schedules the next step until the variant count is reached.
func _deploy_next() -> void:
	if _loot.is_empty():
		_loot = _roll_loot(ITEM_COUNTS[crate_type])
	if _deploy_index < _loot.size():
		smoke_effect.restart()
		deploy_sound.play()
		_deploy_item(_loot[_deploy_index], _deploy_index, _loot.size())
		_deploy_index += 1
	if _deploy_index < _loot.size():
		get_tree().create_timer(deploy_delay).timeout.connect(_deploy_next)
	else:
		_state = State.EMPTY


func _deploy_item(data: ItemData, index: int, total: int) -> void:
	var item := ITEM_SCENE.instantiate() as Item
	# Set before entering the tree so Item builds the right model.
	item.data = data
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	scene_root.add_child(item)
	item.global_position = to_global(_deploy_point)
	var arc := deg_to_rad(deploy_arc_degrees)
	var slot := arc / total
	var angle := (
		lerpf(-arc * 0.5, arc * 0.5, (index + 0.5) / total)
		+ randf_range(-0.2, 0.2) * slot
	)
	var direction := global_transform.basis * Vector3(-sin(angle), 0.0, -cos(angle))
	direction.y = 0.0
	item.linear_velocity = (
		direction.normalized() * randf_range(1.5, 3.5)
		+ Vector3.UP * randf_range(3.0, 4.0)
	)
	item.angular_velocity = Vector3(
		randf_range(-3.0, 3.0), randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)
	)
