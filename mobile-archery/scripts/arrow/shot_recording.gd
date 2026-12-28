class_name ShotRecording
extends RefCounted
## The path one arrow flew, one entry per simulation step, for playing it back later.

var _points: PackedVector3Array = []
var _directions: PackedVector3Array = []
var _rolls: PackedFloat32Array = []
## Distance flown up to each entry.
var _distances: PackedFloat32Array = []
## Distance flown up to each glance, and what it glanced off.
var _glance_distances: PackedFloat32Array = []
var _glance_data: Array[SurfaceData] = []


func clear() -> void:
	_points.clear()
	_directions.clear()
	_rolls.clear()
	_distances.clear()
	_glance_distances.clear()
	_glance_data.clear()


func add(point: Vector3, direction: Vector3, roll: float) -> void:
	var distance := 0.0
	if not _points.is_empty():
		distance = _distances[-1] + _points[-1].distance_to(point)
	_points.append(point)
	_directions.append(direction)
	_rolls.append(roll)
	_distances.append(distance)


## Moves the last entry, for a step that was cut short by a hit.
func correct_last(point: Vector3) -> void:
	var last := _points.size() - 1
	if last < 1:
		return
	_points[last] = point
	_distances[last] = _distances[last - 1] + _points[last - 1].distance_to(point)


## Marks the last entry as a glance.
func add_glance(data: SurfaceData) -> void:
	_glance_distances.append(get_length())
	_glance_data.append(data)


func get_glance_count() -> int:
	return _glance_distances.size()


## How far the arrow had flown at a glance, counted from 0.
func get_glance_distance(glance: int) -> float:
	return _glance_distances[glance]


func get_glance_data(glance: int) -> SurfaceData:
	return _glance_data[glance]


func get_length() -> float:
	return 0.0 if _distances.is_empty() else _distances[-1]


func get_last_step() -> int:
	return maxi(_points.size() - 1, 0)


## The step at a distance along the path, with a fraction for in between two steps.
func get_step_at(distance: float) -> float:
	if _points.size() < 2:
		return 0.0
	var next := clampi(_distances.bsearch(distance), 1, _points.size() - 1)
	var previous := next - 1
	var span := _distances[next] - _distances[previous]
	if span <= 0.0:
		return next
	return previous + clampf((distance - _distances[previous]) / span, 0.0, 1.0)


func get_point(step: float) -> Vector3:
	var previous := _get_previous(step)
	return _points[previous].lerp(_points[_get_next(previous)], step - previous)


func get_direction(step: float) -> Vector3:
	var previous := _get_previous(step)
	return _directions[previous].lerp(_directions[_get_next(previous)], step - previous)


func get_roll(step: float) -> float:
	var previous := _get_previous(step)
	return lerpf(_rolls[previous], _rolls[_get_next(previous)], step - previous)


## Poses an arrow at a distance along the recorded path.
func apply(arrow: Arrow, distance: float) -> void:
	if _points.size() < 2:
		return
	var step := get_step_at(distance)
	arrow.show_pose(get_point(step), get_direction(step), get_roll(step))


func _get_previous(step: float) -> int:
	return clampi(floori(step), 0, _points.size() - 1)


func _get_next(previous: int) -> int:
	return mini(previous + 1, _points.size() - 1)
