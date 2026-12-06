@icon("res://addons/at-icons/node/footsteps.svg")
extends AudioStreamPlayer
## Plays a surface-specific footstep every stride travelled, choosing the pool
## from the floor collider's "footstep_surface" metadata.

@export_category("References")
## The character whose floor and travel drive the footsteps.
@export var body: CharacterBody3D

@export_category("Footsteps")
## Metres travelled per step while walking.
@export var walk_stride: float = 0.67
## Metres travelled per step while sprinting.
@export var sprint_stride: float = 1.0
## Horizontal speed from which the sprint stride applies.
@export var sprint_speed_threshold: float = 3.0
## Surface used when the floor has no metadata or no matching pool.
@export var fallback_surface: StringName = &"default"
@export var surfaces: Dictionary[StringName, AudioStreamRandomizer] = {
	&"default": preload("res://audio/footsteps/default.tres"),
	&"grass": preload("res://audio/footsteps/grass.tres"),
	&"tile": preload("res://audio/footsteps/tile.tres"),
	&"water": preload("res://audio/footsteps/water.tres"),
	&"wood": preload("res://audio/footsteps/wood.tres"),
}

var _travelled: float = 0.0


func _ready() -> void:
	if body == null:
		push_error("PlayerFootsteps: assign the body node export in the Inspector.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var real := body.get_real_velocity()
	var speed := Vector2(real.x, real.z).length()
	if not body.is_on_floor() or speed < 0.15:
		_travelled = 0.0
		return
	_travelled += speed * delta
	var stride := sprint_stride if speed >= sprint_speed_threshold else walk_stride
	while _travelled >= stride:
		_travelled -= stride
		_step()


func _step() -> void:
	var query := PhysicsRayQueryParameters3D.create(
		body.global_position + Vector3.UP * 0.25,
		body.global_position + Vector3.DOWN * 0.5,
		body.collision_mask,
		[body.get_rid()],
	)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	var surface := fallback_surface
	if not hit.is_empty():
		var node := hit.get("collider") as Node
		while node != null:
			if node.has_meta(&"footstep_surface"):
				surface = StringName(node.get_meta(&"footstep_surface"))
				break
			node = node.get_parent()
	var pool := surfaces.get(surface) as AudioStreamRandomizer
	if pool == null:
		pool = surfaces.get(fallback_surface) as AudioStreamRandomizer
	if pool == null:
		return
	stream = pool
	play()
