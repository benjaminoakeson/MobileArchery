class_name Target
extends Node3D
## A target with equally wide scoring rings.

## Rings count from 0 in the center.
signal scored(points: int, ring: int)

const NO_RING := -1

@export var surface: DiscSurface
## Points for each ring, from the center outward. Keep the count in step with the shader's rings.
@export var ring_points: PackedInt32Array = [10, 9, 8, 7, 6, 5, 4, 3, 2, 1]
## Played instead of the surface's hit sound for a hit in the center ring. Leave empty for none.
@export var bullseye_sound: AudioStream


func _ready() -> void:
	if surface == null or ring_points.is_empty():
		push_error("%s needs a surface and ring points to score." % get_path())
		return
	surface.target = self
	surface.struck.connect(_on_surface_struck)


## The direction the scoring side faces, in world space.
func get_front() -> Vector3:
	return surface.get_front() if surface != null else global_basis.z.normalized()


func get_width() -> float:
	return surface.get_width() if surface != null else 0.0


## The ring at a point in the surface's local space, or NO_RING behind the front face.
func get_ring(local_point: Vector3) -> int:
	# Only the front face scores.
	if local_point.y <= 0.0:
		return NO_RING
	var ring := int(surface.get_radius_fraction(local_point) * ring_points.size())
	return mini(ring, ring_points.size() - 1)


## The points for a hit at a point in the surface's local space, 0 behind the front face.
func get_points(local_point: Vector3) -> int:
	var ring := get_ring(local_point)
	return 0 if ring == NO_RING else ring_points[ring]


func is_bullseye(local_point: Vector3) -> bool:
	return get_ring(local_point) == 0


func _on_surface_struck(local_point: Vector3) -> void:
	var ring := get_ring(local_point)
	if ring != NO_RING:
		scored.emit(ring_points[ring], ring)
