@tool
class_name HullMesh
extends ArrayMesh
## A rock, log or other solid thing made of convex blocks, along with the flat sides of each block, so
## that arrows can be tested against exactly what is drawn. Made by rock_import.gd.

const NO_HIT := INF

## Every side of every block: the way it faces, and in W its distance from the origin that way.
@export_storage var sides: PackedVector4Array
## For each block, where its sides end in the list. They start where those of the block before it end.
@export_storage var block_ends: PackedInt32Array
## A ball around each block: its middle, and in W its radius. Lets blocks far from an arrow be skipped.
@export_storage var block_balls: PackedVector4Array

## Which way the side faces that the last hit was on.
var hit_normal: Vector3 = Vector3.UP


## Tests a path in local space. Returns how far along the path the first hit is, from 0 to 1, or
## NO_HIT.
func cast(from: Vector3, to: Vector3) -> float:
	var nearest := NO_HIT
	var start := 0
	var middle := (from + to) * 0.5
	var reach := from.distance_to(to) * 0.5
	for block in block_ends.size():
		var end := block_ends[block]
		var ball := block_balls[block]
		var gap := Vector3(ball.x, ball.y, ball.z).distance_squared_to(middle)
		if gap <= (ball.w + reach) * (ball.w + reach):
			var fraction := _cast_block(start, end, from, to, nearest)
			if fraction < nearest:
				nearest = fraction
		start = end
	return nearest


## Whether a point in local space is inside a block, or less than this far away from it.
func is_near(point: Vector3, distance: float) -> bool:
	var start := 0
	for block in block_ends.size():
		var end := block_ends[block]
		var ball := block_balls[block]
		var reach := ball.w + distance
		if Vector3(ball.x, ball.y, ball.z).distance_squared_to(point) <= reach * reach:
			var is_outside := false
			for i in range(start, end):
				var side := sides[i]
				if side.x * point.x + side.y * point.y + side.z * point.z - side.w > distance:
					is_outside = true
					break
			if not is_outside:
				return true
		start = end
	return false


## The path is inside the block while it is behind all of its sides at once.
func _cast_block(start: int, end: int, from: Vector3, to: Vector3, nearest: float) -> float:
	var enter := 0.0
	var leave := 1.0
	var entered := -1
	for i in range(start, end):
		var side := sides[i]
		var gap := side.x * from.x + side.y * from.y + side.z * from.z - side.w
		var end_gap := side.x * to.x + side.y * to.y + side.z * to.z - side.w
		if gap > 0.0 and end_gap > 0.0:
			return NO_HIT
		if gap == end_gap:
			continue
		var fraction := gap / (gap - end_gap)
		if end_gap < gap:
			if fraction >= enter:
				enter = fraction
				entered = i
		else:
			leave = minf(leave, fraction)
	# An arrow that starts on a side and moves away from it leaves at 0.
	if enter > leave or leave <= 0.0 or enter >= nearest:
		return NO_HIT
	if entered >= 0:
		hit_normal = Vector3(sides[entered].x, sides[entered].y, sides[entered].z)
	else:
		# It started inside, so there is no side. Count it as head on.
		hit_normal = to.direction_to(from)
	return enter
