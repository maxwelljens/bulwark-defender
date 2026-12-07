@icon("res://addons/at-icons/node3d/footsteps.svg")
class_name ZombieFootsteps3D
extends AudioStreamPlayer3D
## Surface-aware zombie footsteps driven by horizontal travel.
##
## Cadence and surface resolution live in SurfaceFootstepTracker; this node owns
## only the audio stream, the surface pools and playback. When no pool resolves,
## the step is silent.

@export_category("References")
## The zombie body whose floor and travel drive the footsteps.
@export var body: CharacterBody3D

@export_category("Footsteps")
## Metres travelled per step while walking.
@export var walk_stride: float = 0.75
## Metres travelled per step at or above the sprint threshold.
@export var sprint_stride: float = 1.1
## Horizontal speed from which the sprint stride applies.
@export var sprint_speed_threshold: float = 3.0
## Surface used when the floor has no metadata or no matching pool.
@export var fallback_surface: StringName = &"default"
@export var surfaces: Dictionary[StringName, AudioStreamRandomizer] = {}

var _tracker := SurfaceFootstepTracker.new()


func _ready() -> void:
	if body == null:
		push_error("ZombieFootsteps3D: assign the body node export in the Inspector.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var steps := _tracker.steps_due(body, delta, walk_stride, sprint_stride, sprint_speed_threshold)
	for _steps in steps:
		_step()


## Silences footsteps for good, for a body that will never step again.
func deactivate() -> void:
	set_physics_process(false)
	stop()


func _step() -> void:
	var surface := _tracker.resolve_surface(body, fallback_surface)
	var pool := surfaces.get(surface) as AudioStreamRandomizer
	if pool == null:
		pool = surfaces.get(fallback_surface) as AudioStreamRandomizer
	if pool == null:
		return
	stream = pool
	play()
