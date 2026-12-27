class_name ShotRound
extends Node
## Counts the shots of one round and remembers the points of each.

## A round has started with this many arrows.
signal began(arrows: int)
## An arrow has left the bow.
signal arrow_used(arrows_left: int)
## The last shot has left the bow.
signal last_shot_fired
## Every shot has landed and the camera is done showing the last one. Misses are 0 points.
signal finished(shot_points: PackedInt32Array)
## The round is over, whether it was finished or stopped early.
signal ended

@export var arrow_system: ArrowSystem
## Holds back the end of the round until it is done with the last shot. Leave empty to not wait.
@export var shot_camera: ShotCamera
@export_range(1, 20) var shots: int = 3
## Pause between the last shot and the end of the round.
@export_range(0.0, 5.0, 0.1, "suffix:s") var end_pause: float = 0.6

var _fired: int = 0
var _points: PackedInt32Array = []
## The arrow of each shot in _points, or null for one that hit nothing.
var _arrows: Array[Arrow] = []
var _is_running: bool = false


func _ready() -> void:
	if arrow_system == null:
		push_error("%s needs an arrow system." % get_path())
		return
	arrow_system.arrow_fired.connect(_on_arrow_fired)
	arrow_system.arrow_landed.connect(_on_arrow_landed)
	arrow_system.arrow_missed.connect(_on_arrow_missed)
	if shot_camera != null:
		shot_camera.view_changed.connect(_on_view_changed)


func begin() -> void:
	_fired = 0
	_points.clear()
	_arrows.clear()
	_is_running = true
	began.emit(shots)


## Ends the round early, without a result.
func stop() -> void:
	if _is_running:
		_is_running = false
		ended.emit()


## The points of a shot of the last round, counted from 0.
func get_points(shot: int) -> int:
	return _points[shot] if shot < _points.size() else 0


## The arrow of a shot of the last round, or null if it is gone or hit nothing.
func get_arrow(shot: int) -> Arrow:
	return _arrows[shot] if shot < _arrows.size() and is_instance_valid(_arrows[shot]) else null


func _on_arrow_fired(_arrow: Arrow) -> void:
	if not _is_running:
		return
	_fired += 1
	arrow_used.emit(shots - _fired)
	if _fired == shots:
		last_shot_fired.emit()


func _on_arrow_landed(arrow: Arrow) -> void:
	_add_shot(arrow, arrow.hit_surface.target.get_points(arrow.hit_local_point) if arrow.is_on_target() else 0)


func _on_arrow_missed(_arrow: Arrow) -> void:
	_add_shot(null, 0)


func _on_view_changed(is_active: bool) -> void:
	if not is_active:
		_finish_if_done()


func _add_shot(arrow: Arrow, points: int) -> void:
	if not _is_running:
		return
	_points.append(points)
	_arrows.append(arrow)
	if shot_camera == null or not shot_camera.is_active():
		_finish_if_done()


func _finish_if_done() -> void:
	if not _is_running or _points.size() < shots:
		return
	_is_running = false
	var tween := create_tween()
	tween.tween_interval(end_pause)
	tween.tween_callback(_finish)


func _finish() -> void:
	ended.emit()
	finished.emit(_points.duplicate())
