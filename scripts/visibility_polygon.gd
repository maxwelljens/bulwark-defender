class_name VisibilityPolygon
extends RefCounted
## Ordered XZ visibility endpoints from a fan of 3D physics rays.
##
## Turns one eye point and a heading into the endpoint polygon a presenter can
## triangulate. Physics timing, node access, cursor aim and rendering are the
## caller's job; this helper only owns the ray fan and its ordering.
##
## The returned endpoints are the lit region: a presenter that triangulates
## observer + adjacent endpoints draws exactly the area the fan sees, and
## is_inside_fan tests that same region.


## Returns ray_count + 1 ordered endpoints (y = eye.y), sweeping
## -field_of_view/2 to +field_of_view/2 around forward. `forward` must be
## normalized and horizontal — the caller owns that contract. Each endpoint is
## pushed `hit_margin` further along its ray, past its hit or past max range, so
## the returned polygon is the lit region including that overshoot. Returns
## empty when the inputs cannot describe a fan.
static func calculate(
	space: PhysicsDirectSpaceState3D,
	eye: Vector3,
	forward: Vector3,
	field_of_view: float,
	vision_range: float,
	ray_count: int,
	blocker_mask: int,
	exclude: Array[RID],
	hit_margin: float = 0.0,
) -> PackedVector3Array:
	var points := PackedVector3Array()
	if ray_count < 2 or vision_range <= 0.0 or field_of_view <= 0.0:
		return points
	# create() copies `exclude` on read, so callers should reuse one array
	# instead of building a fresh one per ray.
	var query := PhysicsRayQueryParameters3D.create(eye, eye, blocker_mask, exclude)
	var half_angle := field_of_view * 0.5
	for i in ray_count + 1:
		var angle := lerpf(-half_angle, half_angle, float(i) / ray_count)
		var direction := forward.rotated(Vector3.UP, angle)
		var max_end := eye + direction * vision_range
		query.from = eye
		query.to = max_end
		var hit := space.intersect_ray(query)
		var endpoint: Vector3 = max_end
		if not hit.is_empty():
			endpoint = hit["position"]
		if hit_margin > 0.0:
			# XZ only: the fan is a height band, so the overshoot stays on it.
			endpoint += Vector3(direction.x, 0.0, direction.z).normalized() * hit_margin
		points.append(endpoint)
	return points


## Whether an XZ point lies inside the lit fan polygon defined by observer
## and the ordered endpoints from calculate (star-shaped: one triangle per
## adjacent endpoint pair). Matches the region VisionMask renders as lit.
## The observer's own position counts as inside.
static func is_inside_fan(
	point: Vector3,
	observer: Vector3,
	endpoints: PackedVector3Array,
) -> bool:
	if endpoints.size() < 2:
		return false
	var p := Vector2(point.x, point.z)
	var o := Vector2(observer.x, observer.z)
	if p.is_equal_approx(o):
		return true
	for i in endpoints.size() - 1:
		var a := Vector2(endpoints[i].x, endpoints[i].z)
		var b := Vector2(endpoints[i + 1].x, endpoints[i + 1].z)
		# Inclusive edge epsilon so points on a triangle border count as lit.
		var e0 := (a - o).cross(p - o)
		var e1 := (b - a).cross(p - a)
		var e2 := (o - b).cross(p - b)
		var eps := 0.0001
		if (e0 >= -eps and e1 >= -eps and e2 >= -eps) \
				or (e0 <= eps and e1 <= eps and e2 <= eps):
			return true
	return false
