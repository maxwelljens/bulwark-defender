@icon("res://addons/at-icons/node/footsteps.svg")
extends AudioStreamPlayer
## Plays a surface-specific footstep every stride travelled, choosing the pool
## from the floor collider's "footstep_surface" metadata.
##
## Cadence and surface resolution live in SurfaceFootstepTracker; this node owns
## only the audio stream, the surface pools and playback.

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

var _tracker := SurfaceFootstepTracker.new()


func _ready() -> void:
	if body == null:
		push_error("PlayerFootsteps: assign the body node export in the Inspector.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var steps := _tracker.steps_due(body, delta, walk_stride, sprint_stride, sprint_speed_threshold)
	for _steps in steps:
		_step()


func _step() -> void:
	var surface := _tracker.resolve_surface(body, fallback_surface)
	var pool := surfaces.get(surface) as AudioStreamRandomizer
	if pool == null:
		pool = surfaces.get(fallback_surface) as AudioStreamRandomizer
	if pool == null:
		return
	stream = pool
	play()
