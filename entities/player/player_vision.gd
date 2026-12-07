@icon("res://addons/at-icons/node/field_of_view.svg")
class_name PlayerVision
extends Node
## Player-owned source for the vision cone.
##
## Supplies the observer eye and aim heading to VisibilityPolygon, runs the
## queries in physics timing, and forwards the ordered endpoints to the
## VisionMask presenter. Geometry lives in VisibilityPolygon, presentation in
## VisionMask. It also drives the optional entity gating: VisionGate members
## outside the lit fan stop rendering, so entities are hidden exactly where the
## scene is dimmed.

const VISION_GROUP := &"vision_gated"

@export_category("Nodes")
@export var body: CharacterBody3D
@export var camera: Camera3D
@export var mask: VisionMask

@export_category("Tuning")
## The cone follows the instantaneous cursor aim (twin-stick), not the model's facing.
@export var field_of_view_degrees: float = 110.0
@export var vision_range: float = 12.0
## Observer eye height in metres above the Player root.
@export var eye_height: float = 1.5
@export var ray_count: int = 128
## Fan endpoints overshoot their ray hits by this much so obstacle footprints
## sit inside the lit region. The same endpoints feed the mask and the entity
## gating, so the rendered dimming and the gates agree.
@export var sight_margin: float = 0.35

@export_category("Sight")
## World + vehicle only. Items, zombies and the hostile head hitbox must never
## become sight blockers, so this stays at 3.
@export_flags_3d_physics var blocker_mask: int = 3
## Hides entities wherever the scene is dimmed (models and outlines), including
## wall shadows inside the cone. Entities inside the lit fan, or within
## VisionMask's always-visible radius, stay visible.
@export var hide_outside_sector: bool = true

var _exclude: Array[RID] = []


func _ready() -> void:
	if body == null or camera == null or mask == null:
		push_error("PlayerVision: assign the body, camera and mask node exports in the Inspector.")
		set_physics_process(false)
		return
	# Reused for every query; the query API copies it on read.
	_exclude = [body.get_rid()]


func _physics_process(_delta: float) -> void:
	# Direct space-state queries belong here: the physics space is locked
	# outside this callback.
	var aim := PlayerAim.plane_point(
		camera, body.global_position.y, get_viewport().get_mouse_position()
	)
	var forward := aim - body.global_position
	forward.y = 0.0
	if forward.length() < 0.1:
		# Cursor on the body: keep the previous polygon instead of thrashing.
		# Gating is skipped with it so the fan and the gates never disagree.
		return
	forward = forward.normalized()
	var eye := body.global_position + Vector3.UP * eye_height
	var points := VisibilityPolygon.calculate(
		body.get_world_3d().direct_space_state,
		eye,
		forward,
		deg_to_rad(field_of_view_degrees),
		vision_range,
		ray_count,
		blocker_mask,
		_exclude,
		sight_margin,
	)
	# One polygon, two consumers: the mask draws it, the gates test against it.
	mask.update_visibility(points, eye)
	_update_gates(eye, points)


func _update_gates(eye: Vector3, points: PackedVector3Array) -> void:
	var eye_xz := Vector2(eye.x, eye.z)
	for node: Node in get_tree().get_nodes_in_group(VISION_GROUP):
		var gate := node as VisionGate
		if not is_instance_valid(gate):
			continue
		var position := gate.global_position
		var near := Vector2(position.x, position.z).distance_squared_to(eye_xz) \
			<= mask.always_visible_radius * mask.always_visible_radius
		gate.set_vision_visible(
			not hide_outside_sector or near
			or VisibilityPolygon.is_inside_fan(position, eye, points)
		)
