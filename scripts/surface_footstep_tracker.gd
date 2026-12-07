class_name SurfaceFootstepTracker
extends RefCounted
## Shared stride cadence and floor-surface policy for footstep audio adapters.
##
## Owns the travelled-distance accumulator and the downward floor ray. The
## adapters keep their AudioStreamPlayer/AudioStreamPlayer3D, surface pools and
## play calls; they only ask this tracker when a step is due and what surface
## it lands on.

## Horizontal speed below which travel resets, so a standing body makes no steps.
const MIN_SPEED := 0.15

var _travelled: float = 0.0


## Whole steps earned by body's horizontal travel since the last call. Keeps the
## fractional remainder so cadence is independent of frame rate.
func steps_due(
	body: CharacterBody3D,
	delta: float,
	walk_stride: float,
	sprint_stride: float,
	sprint_speed_threshold: float,
) -> int:
	if body == null:
		return 0
	var real := body.get_real_velocity()
	var speed := Vector2(real.x, real.z).length()
	if not body.is_on_floor() or speed < MIN_SPEED:
		_travelled = 0.0
		return 0
	_travelled += speed * delta
	var stride := sprint_stride if speed >= sprint_speed_threshold else walk_stride
	var steps := 0
	while _travelled >= stride:
		_travelled -= stride
		steps += 1
	return steps


## Surface name for body's current floor: the nearest ancestor with
## "footstep_surface" metadata, else fallback_surface.
func resolve_surface(body: CharacterBody3D, fallback_surface: StringName) -> StringName:
	if body == null:
		return fallback_surface
	var query := PhysicsRayQueryParameters3D.create(
		body.global_position + Vector3.UP * 0.25,
		body.global_position + Vector3.DOWN * 0.5,
		body.collision_mask,
		[body.get_rid()],
	)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return fallback_surface
	var node := hit.get("collider") as Node
	while node != null:
		if node.has_meta(&"footstep_surface"):
			return StringName(node.get_meta(&"footstep_surface"))
		node = node.get_parent()
	return fallback_surface
