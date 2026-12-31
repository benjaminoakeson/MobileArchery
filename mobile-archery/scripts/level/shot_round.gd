class_name ShotRound
extends Node
## Counts the shots of one round and remembers the score of each.

## A round has started with this many arrows.
signal began(arrows: int)
## An arrow has left the bow.
signal arrow_used(arrows_left: int)
## The last shot has left the bow.
signal last_shot_fired
## A shot has hit a target.
signal shot_scored(score: ShotScore)
## Every shot has landed and the camera is done showing the last one. Misses are 0 points.
signal finished(scores: Array[ShotScore])
## The round is over, whether it was finished or stopped early.
signal ended

@export var arrow_system: ArrowSystem
## Holds back the end of the round until it is done with the last shot. Leave empty to not wait.
@export var shot_camera: ShotCamera
## What tricks are worth.
@export var tricks: TrickRules
@export_range(1, 20) var shots: int = 3
## The result of the last shot is shown for at least this long before the round ends. In game time.
@export_range(0.0, 5.0, 0.1, "suffix:s") var end_pause: float = 0.6

var _fired: int = 0
var _scores: Array[ShotScore] = []
var _is_running: bool = false
## Game time that is left of the end pause.
var _pause_left: float = 0.0


func _ready() -> void:
	if arrow_system == null or arrow_system.clock == null:
		push_error("%s needs an arrow system with a clock." % get_path())
		return
	if tricks == null:
		push_warning("%s has no trick rules, so tricks give nothing extra." % get_path())
		tricks = TrickRules.new()
	arrow_system.arrow_fired.connect(_on_arrow_fired)
	arrow_system.arrow_landed.connect(_on_arrow_landed)
	arrow_system.arrow_missed.connect(_on_arrow_missed)
	arrow_system.clock.stepped.connect(_on_clock_stepped)
	if shot_camera != null:
		shot_camera.view_changed.connect(_on_view_changed)


func begin() -> void:
	_fired = 0
	_scores.clear()
	_is_running = true
	_pause_left = end_pause
	if shot_camera != null:
		shot_camera.returns_view = true
	began.emit(shots)


## Ends the round early, without a result.
func stop() -> void:
	if _is_running:
		_is_running = false
		ended.emit()
	if shot_camera != null:
		shot_camera.stop()


func _on_arrow_fired(_arrow: Arrow) -> void:
	if not _is_running:
		return
	_fired += 1
	arrow_used.emit(shots - _fired)
	if _fired == shots:
		if shot_camera != null:
			# Straight on to the results, instead of back to the player first.
			shot_camera.returns_view = false
		last_shot_fired.emit()


func _on_arrow_landed(arrow: Arrow) -> void:
	_add_shot(tricks.get_score(arrow))


func _on_arrow_missed(_arrow: Arrow) -> void:
	_add_shot(ShotScore.new())


func _on_view_changed(is_active: bool) -> void:
	if not is_active:
		_finish_if_done()


func _add_shot(score: ShotScore) -> void:
	if not _is_running:
		return
	_scores.append(score)
	if score.points > 0:
		shot_scored.emit(score)


func _on_clock_stepped(step_delta: float) -> void:
	if _is_running and _scores.size() == shots and _pause_left > 0.0:
		_pause_left -= step_delta
		_finish_if_done()


## Both the camera and the pause have to be over, in either order.
func _finish_if_done() -> void:
	if not _is_running or _scores.size() < shots or _pause_left > 0.0:
		return
	if shot_camera != null and shot_camera.is_active():
		return
	_is_running = false
	ended.emit()
	finished.emit(_scores.duplicate())
