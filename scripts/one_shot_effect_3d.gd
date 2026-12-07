@icon("res://addons/at-icons/node3d/explosion.svg")
class_name OneShotEffect3D
extends Node3D
## Self-cleaning root for transient effects such as muzzle flashes and casings.
##
## Waits for the lifetime fallback and every tracked one-shot emitter that can
## report completion, then frees itself. Emitters are exported references, so a
## scene only counts the particles it actually owns.

@export_category("Nodes")
## One-shot emitters that must finish before this effect is freed.
@export var particle_nodes: Array[GPUParticles3D]

@export_category("Cleanup")
## Fallback/minimum lifetime. Use it to cover effects that report no completion.
@export var lifetime: float = 1.0
## Extra wait after every condition is met, before freeing.
@export var cleanup_delay: float = 0.0

var _pending := 0
var _lifetime_done := false
var _finishing := false


func _ready() -> void:
	for particles in particle_nodes:
		if not is_instance_valid(particles):
			continue
		if particles.one_shot:
			_pending += 1
			particles.finished.connect(_on_component_finished, CONNECT_ONE_SHOT)
			# Start the cycle here so saved emitting state cannot skip the burst.
			particles.restart()
		else:
			particles.emitting = true
	get_tree().create_timer(lifetime).timeout.connect(_on_lifetime_timeout)


func _on_lifetime_timeout() -> void:
	_lifetime_done = true
	_try_finish()


func _on_component_finished() -> void:
	_pending -= 1
	_try_finish()


func _try_finish() -> void:
	if not _lifetime_done or _pending > 0 or _finishing:
		return
	_finishing = true
	if cleanup_delay > 0.0:
		get_tree().create_timer(cleanup_delay).timeout.connect(queue_free)
	else:
		queue_free()
