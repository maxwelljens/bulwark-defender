@tool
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
## In the editor it previews the crate_type variant under crate_model and draws
## a facing marker: a bold arrow along the front (-Z) plus the deploy_arc_degrees
## fan. Preview nodes are owner = null so they are never saved, and _ready stays
## inert there so no model or collision box is baked into the scene.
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
const ITEM_SCENE := preload("res://entities/loot/item.tscn")
## The only loot definition that exists so far.
const DEFAULT_ITEM: ItemData = preload("res://data/items/xm_90.tres")

const MARKER_COLOR := Color(1.0, 0.85, 0.2)
## Radius the arc rays are drawn at, roughly where loot lands.
const MARKER_RADIUS := 2.0
## Fan rays, both edges included.
const MARKER_RAYS := 13
const ARROW_LENGTH := 1.9
const ARROW_SPREAD := 0.45
const ARROW_BARB := 0.5

@export var crate_type: CrateType = CrateType.SMALL:
	set(value):
		crate_type = value
		_refresh_preview()
## Seconds between deployments: the lid opens first, then one smoke/launch step
## runs every interval (the first step follows the lid by the same gap).
@export var deploy_delay: float = 0.6
## Horizontal arc, centred on the crate's front (-Z), through which items are
## launched; set 360 for a full circle. Rotate the crate instance to aim its loot.
@export var deploy_arc_degrees: float = 220.0:
	set(value):
		deploy_arc_degrees = value
		_refresh_preview()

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
## Editor preview instance of the variant model (owner = null, never saved).
var _preview: Node3D
var _marker: MeshInstance3D


func _ready() -> void:
	# Never append the model or fit the collision box in the editor: the append
	# would duplicate the preview and the fit would serialize shape overrides.
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	if crate_model.get_child_count() == 0:
		crate_model.add_child(_variant_scene().instantiate())
	_anim = crate_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var bounds := _model_bounds()
	var box := BoxShape3D.new()
	box.size = bounds.size
	collision_shape.shape = box
	collision_shape.position = bounds.get_center()
	_deploy_point = _launch_point(bounds)


## Editor-only; rebuilds the preview after an export change.
func _refresh_preview() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_build_preview()


## Builds the variant model preview and the facing marker. Exposed unguarded so
## probes can call it; only _refresh_preview (editor) reaches it in normal use.
func _build_preview() -> void:
	if crate_model == null:
		return
	_build_model_preview()
	_build_marker()


## Shows the crate_type variant under crate_model, hiding (never freeing) any
## authored placeholder so saving the scene keeps it.
func _build_model_preview() -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.free()
	_preview = _variant_scene().instantiate() as Node3D
	for child in crate_model.get_children():
		if child is Node3D:
			(child as Node3D).visible = _preview == null
	if _preview == null:
		return
	# shortcut: hiding the placeholder is visual only, so saving a scene with a
	# preview active can persist visible = false on it; upgrade to a preview root
	# node if that ever matters.
	_preview.owner = null
	crate_model.add_child(_preview)


## Draws the front arrow along -Z and the deploy_arc_degrees fan around it.
func _build_marker() -> void:
	if _marker == null or not is_instance_valid(_marker):
		_marker = MeshInstance3D.new()
		_marker.name = "EditorMarker"
		_marker.mesh = ImmediateMesh.new()
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = true
		material.albedo_color = MARKER_COLOR
		_marker.material_override = material
		# owner stays null: a script-made child is never serialized.
		add_child(_marker)
	var mesh := _marker.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var arc := deg_to_rad(deploy_arc_degrees)
	for _i in MARKER_RAYS:
		var angle := lerpf(-arc * 0.5, arc * 0.5, float(_i) / float(MARKER_RAYS - 1))
		var edge := _front(angle) * MARKER_RADIUS
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(edge)
		# Rim between neighbouring rays so the fan's reach reads as an arc.
		if _i > 0:
			var prev := lerpf(-arc * 0.5, arc * 0.5, float(_i - 1) / float(MARKER_RAYS - 1))
			mesh.surface_add_vertex(_front(prev) * MARKER_RADIUS)
			mesh.surface_add_vertex(edge)
	# Bold arrow along -Z: shaft plus two barbs. Front (-Z) is the spawn heading.
	var tip := Vector3(0.0, 0.0, -ARROW_LENGTH)
	mesh.surface_add_vertex(Vector3.ZERO)
	mesh.surface_add_vertex(tip)
	mesh.surface_add_vertex(tip)
	mesh.surface_add_vertex(tip + Vector3(ARROW_SPREAD, 0.0, ARROW_BARB))
	mesh.surface_add_vertex(tip)
	mesh.surface_add_vertex(tip + Vector3(-ARROW_SPREAD, 0.0, ARROW_BARB))
	# Tick at the launch height.
	var bounds := _model_bounds()
	if bounds.size != Vector3.ZERO:
		var launch := _launch_point(bounds)
		const TICK := 0.15
		mesh.surface_add_vertex(launch - Vector3.RIGHT * TICK)
		mesh.surface_add_vertex(launch + Vector3.RIGHT * TICK)
		mesh.surface_add_vertex(launch - Vector3.FORWARD * TICK)
		mesh.surface_add_vertex(launch + Vector3.FORWARD * TICK)
	mesh.surface_end()


## Packs the crate_type visual, shared by the runtime append and the preview.
func _variant_scene() -> PackedScene:
	return MODEL_SCENES[crate_type] as PackedScene


## Unit heading of deploy angle, matching the velocity basis in _deploy_item.
func _front(angle: float) -> Vector3:
	return Vector3(-sin(angle), 0.0, -cos(angle))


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


## Crate-local release point, raised above the model so a spawned RigidBody cannot
## be depenetration-launched.
func _launch_point(bounds: AABB) -> Vector3:
	return crate_model.transform * Vector3(
		bounds.get_center().x, bounds.end.y + 0.4, bounds.get_center().z
	)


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
