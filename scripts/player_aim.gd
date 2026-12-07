class_name PlayerAim
extends RefCounted
## Cursor-ray geometry for the fixed aerial player camera.
##
## The camera is orthographic and looks down at the player, so its cursor ray
## starts far from the player on the near plane. Callers gate range themselves;
## these helpers only turn a screen position into world-space rays and points.

## Origin and normal of the cursor ray at screen_position.
static func ray_state(camera: Camera3D, screen_position: Vector2) -> Dictionary:
	return {
		"origin": camera.project_ray_origin(screen_position),
		"normal": camera.project_ray_normal(screen_position),
	}


## Cursor ray intersection with the horizontal plane at plane_y, by pure math:
## geometry never blocks the aim point. Returns the ray origin when the ray is
## parallel to the plane or points away from it (never true for this camera).
static func plane_point(camera: Camera3D, plane_y: float, screen_position: Vector2) -> Vector3:
	var state := ray_state(camera, screen_position)
	var origin: Vector3 = state["origin"]
	var normal: Vector3 = state["normal"]
	if absf(normal.y) < 1e-6:
		return origin
	var t := (plane_y - origin.y) / normal.y
	if t <= 0.0:
		return origin
	return origin + normal * t


## Cursor ray cast through mask, ignoring exclude. Empty when nothing is hit.
static func ray_query(
	camera: Camera3D,
	screen_position: Vector2,
	mask: int,
	exclude: Array[RID],
	distance: float = 200.0,
) -> Dictionary:
	var state := ray_state(camera, screen_position)
	var origin: Vector3 = state["origin"]
	var normal: Vector3 = state["normal"]
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + normal * distance, mask, exclude
	)
	return camera.get_world_3d().direct_space_state.intersect_ray(query)


## The cursor's XZ point on the raised aim plane: where shots aim.
##
## Intersecting at body_y and raising the result afterwards shifts XZ under an
## angled orthographic camera, so the plane itself is raised first.
static func aim_target(
	camera: Camera3D,
	body_y: float,
	screen_position: Vector2,
	height_offset: float,
) -> Vector3:
	return plane_point(camera, body_y + height_offset, screen_position)
