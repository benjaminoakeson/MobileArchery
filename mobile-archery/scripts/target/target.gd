class_name Target
extends Node3D
## A target with equally wide scoring rings.

## Rings count from 0 in the center, and the outline is OUTLINE.
signal scored(points: int, ring: int)

const NO_RING := -1
const OUTLINE := -2

@export var surface: DiscSurface
## Points for each ring, from the center outward. Keep the count in step with the shader's rings.
@export var ring_points: PackedInt32Array = PackedInt32Array([10, 9, 8, 7, 6, 5, 4, 3, 2, 1])
## Played instead of the surface's hit sound for a hit in the center ring or on the outline. Leave empty for none.
@export var bullseye_sound: AudioStream

@export_group("Outline")
## Points for hitting the outline around the rings. 0 for no outline, so that the last ring goes on to the rim.
@export_range(0, 100, 1, "or_greater") var outline_points: int = 0
## As a fraction of the radius. Keep it in step with the shader's outline.
@export_range(0.0, 0.3, 0.001) var outline_width: float = 0.05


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


## The ring at a point in the surface's local space, OUTLINE on the outline, or NO_RING behind the front face.
func get_ring(local_point: Vector3) -> int:
	# Only the front face scores.
	if local_point.y <= 0.0:
		return NO_RING
	var fraction := surface.get_radius_fraction(local_point)
	if outline_points > 0 and fraction >= 1.0 - outline_width:
		return OUTLINE
	var ring := int(fraction * ring_points.size())
	return mini(ring, ring_points.size() - 1)


## The points for a hit at a point in the surface's local space, 0 behind the front face.
func get_points(local_point: Vector3) -> int:
	match get_ring(local_point):
		NO_RING:
			return 0
		OUTLINE:
			return outline_points
		var ring:
			return ring_points[ring]


func is_outline(local_point: Vector3) -> bool:
	return get_ring(local_point) == OUTLINE


func is_bullseye(local_point: Vector3) -> bool:
	return get_ring(local_point) == 0


func _on_surface_struck(local_point: Vector3) -> void:
	var ring := get_ring(local_point)
	if ring != NO_RING:
		scored.emit(get_points(local_point), ring)
