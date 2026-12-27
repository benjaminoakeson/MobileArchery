class_name BoxSurface
extends ArrowSurface
## Exact hit shape for a CSGBox3D, for ground, walls and other blocks. Place it as a child of the
## box, without an offset. Shapes cut out of the box by other CSG nodes are not taken into account.

## The box that is drawn, so the visible and hittable shapes always match.
@export var box: CSGBox3D


func _ready() -> void:
	super()
	if box == null:
		push_error("%s has no box, arrows will pass through it." % get_path())


## The way the side at this point faces, in world space.
func get_normal(local_point: Vector3) -> Vector3:
	if box == null:
		return super(local_point)
	var side := local_point / (box.size * 0.5)
	var axis := side.abs().max_axis_index()
	var normal := Vector3.ZERO
	normal[axis] = signf(side[axis])
	return (global_basis * normal).normalized()


func create_physics_shape() -> Shape3D:
	if box == null:
		return null
	var physics_shape := BoxShape3D.new()
	physics_shape.size = box.size
	return physics_shape


## The path is inside the box while it is between all three pairs of opposite sides at once.
func _cast_local(from: Vector3, to: Vector3) -> float:
	if box == null:
		return NO_HIT
	var path := to - from
	var half := box.size * 0.5
	var enter := 0.0
	var leave := 1.0
	for axis in 3:
		if path[axis] == 0.0:
			if absf(from[axis]) > half[axis]:
				return NO_HIT
			continue
		var first := (-half[axis] - from[axis]) / path[axis]
		var second := (half[axis] - from[axis]) / path[axis]
		enter = maxf(enter, minf(first, second))
		leave = minf(leave, maxf(first, second))
	# An arrow that starts on a side and moves away from it leaves at 0.
	if enter > leave or leave <= 0.0:
		return NO_HIT
	return enter
