class_name ShotPath
extends RefCounted
## Where a shot would fly, one point per simulation step. Filled by ArrowSystem.predict().

## Ends at the hit, or where the arrow runs out of flight time.
var points: PackedVector3Array = []
## What the arrow would hit first, or null if it hits nothing.
var hit_surface: ArrowSurface


func clear() -> void:
	points.clear()
	hit_surface = null


func is_hit() -> bool:
	return hit_surface != null


## Whether the hit is on a target, instead of the ground or something else.
func is_on_target() -> bool:
	return is_hit() and hit_surface.target != null


## The hit point, or the last point if it hits nothing.
func get_end() -> Vector3:
	return Vector3.ZERO if points.is_empty() else points[-1]


## Where the path first crosses a plane, or its end if it never does.
func get_plane_crossing(plane: Plane) -> Vector3:
	for i in range(1, points.size()):
		var before := plane.distance_to(points[i - 1])
		var after := plane.distance_to(points[i])
		if (before < 0.0) != (after < 0.0):
			return points[i - 1].lerp(points[i], before / (before - after))
	return get_end()
