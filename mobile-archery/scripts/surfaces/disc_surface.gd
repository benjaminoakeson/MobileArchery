class_name DiscSurface
extends ArrowSurface
## Exact hit shape for a RoundedDiscMesh, rounded rim included. Place it as a child of the mesh.

const MAX_ITERATIONS := 32
const TOLERANCE := 0.00001

## Use the same mesh resource that is drawn, so the visible and hittable shapes always match.
@export var shape: RoundedDiscMesh


func _ready() -> void:
	super()
	if shape == null:
		push_error("%s has no shape, arrows will pass through it." % get_path())


func get_width() -> float:
	return shape.radius * 2.0 if shape != null else 0.0


## Without the rounded rim, which makes no visible difference to things bumping into it.
func create_physics_shape() -> Shape3D:
	if shape == null:
		return null
	var physics_shape := CylinderShape3D.new()
	physics_shape.radius = shape.radius
	physics_shape.height = shape.thickness
	return physics_shape


## The distance to a convex shape along a straight path is itself convex, so stepping by
## distance / closing speed never passes the first contact and settles in a few iterations.
func _cast_local(from: Vector3, to: Vector3) -> float:
	if shape == null:
		return NO_HIT
	var path := to - from
	var half := shape.thickness * 0.5
	var edge := minf(shape.edge_radius, minf(half, shape.radius))
	var flat_radius := shape.radius - edge
	var flat_half := half - edge
	var fraction := 0.0

	for i in MAX_ITERATIONS:
		var point := from + path * fraction
		var axis_distance := Vector2(point.x, point.z).length()
		var out := axis_distance - flat_radius
		var up := absf(point.y) - flat_half

		# Distance to the surface, and the surface direction as (away from axis, along axis).
		var distance: float
		var normal: Vector2
		if out > 0.0 and up > 0.0:
			var corner := Vector2(out, up)
			distance = corner.length() - edge
			normal = corner.normalized()
		elif out > up:
			distance = out - edge
			normal = Vector2(1.0, 0.0)
		else:
			distance = up - edge
			normal = Vector2(0.0, 1.0)

		var outward_speed := 0.0
		if axis_distance > 0.0:
			outward_speed = (point.x * path.x + point.z * path.z) / axis_distance
		var closing := -(normal.x * outward_speed + normal.y * signf(point.y) * path.y)
		if closing <= 0.0:
			return NO_HIT
		if distance <= TOLERANCE:
			return fraction
		fraction += distance / closing
		if fraction > 1.0:
			return NO_HIT
	return NO_HIT


## Distance from the center line as a fraction of the radius: 0 in the center, 1 at the rim.
func get_radius_fraction(local_point: Vector3) -> float:
	return Vector2(local_point.x, local_point.z).length() / shape.radius
