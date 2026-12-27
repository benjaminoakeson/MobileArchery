class_name ResultsScreen
extends MenuScreen
## Adds up the points of a round: each shot's points pop up and fly into the score.
## Tapping skips to the final score. The button shows up once everything is counted.

## The points of a shot pop up, or were skipped to. Shots count from 0.
signal shot_shown(shot: int)

@export var total_label: Label
## Shows the points of one shot. Placed freely, so it can't be inside a container.
@export var points_label: Label
@export var score_sounds: ScoreSoundPlayer
@export var wallet_display: WalletDisplay

@export_group("Counting")
## Pause before the first shot, while the camera moves to the target.
@export_range(0.0, 5.0, 0.05, "suffix:s") var start_pause: float = 1.2
## Time for a shot's points to pop up.
@export_range(0.05, 2.0, 0.05, "suffix:s") var pop_time: float = 0.3
## Time the points stay before they fly off.
@export_range(0.0, 2.0, 0.05, "suffix:s") var hold_time: float = 0.3
@export_range(0.05, 2.0, 0.05, "suffix:s") var fly_time: float = 0.4
## Time between points arriving and the next ones popping up.
@export_range(0.0, 5.0, 0.05, "suffix:s") var shot_pause: float = 0.55
@export_range(0.05, 2.0, 0.05, "suffix:s") var button_fade_time: float = 0.25

@export_group("Look")
## Where the points pop up, as a fraction of the screen from the top.
@export_range(0.0, 1.0, 0.01) var pop_height: float = 0.72
## Size of the points as they reach the score.
@export_range(0.05, 1.0, 0.05) var arrive_scale: float = 0.45
## How big the score gets for a moment when points arrive.
@export_range(1.0, 3.0, 0.05) var punch_scale: float = 1.4
@export_range(0.05, 2.0, 0.05, "suffix:s") var punch_time: float = 0.35

var _count_tween: Tween
var _punch_tween: Tween
var _points: PackedInt32Array = []
var _total: int = 0
var _shots_added: int = 0
var _shots_shown: int = 0


func _ready() -> void:
	super()
	set_process_unhandled_input(false)
	if total_label == null or points_label == null or score_sounds == null or wallet_display == null:
		push_error("%s is missing parts." % get_path())
		return
	total_label.offset_transform_enabled = true
	# Grow away from the word in front of it.
	total_label.offset_transform_pivot_ratio = Vector2(0.0, 0.5)
	points_label.hide()


## Only listens while counting.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		get_viewport().set_input_as_handled()
		_skip()


func show_points(shot_points: PackedInt32Array) -> void:
	_points = shot_points
	_total = 0
	_shots_added = 0
	_shots_shown = 0
	total_label.text = "0"
	button.hide()
	button.disabled = true
	open()
	set_process_unhandled_input(true)
	if _count_tween != null:
		_count_tween.kill()
	_count_tween = create_tween()
	_count_tween.tween_interval(start_pause)
	for points in _points:
		_count_tween.tween_callback(_show_shot.bind(points))
		(
			_count_tween.tween_method(_pop, 0.0, 1.0, pop_time)
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)
		_count_tween.tween_interval(hold_time)
		(
			_count_tween.tween_method(_fly, 0.0, 1.0, fly_time)
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		)
		_count_tween.tween_callback(_add_shot.bind(points))
		_count_tween.tween_interval(shot_pause)
	_count_tween.tween_callback(_finish_count)


## Jumps to the final score.
func _skip() -> void:
	_count_tween.kill()
	if _shots_added < _points.size():
		for i in range(_shots_added, _points.size()):
			_total += _points[i]
		_shots_added = _points.size()
		_show_total(true)
	while _shots_shown < _points.size():
		_announce_shot()
	_finish_count()


func _show_shot(points: int) -> void:
	points_label.text = "+%d" % points
	points_label.reset_size()
	points_label.pivot_offset = points_label.size * 0.5
	_pop(0.0)
	points_label.show()
	_announce_shot()


func _announce_shot() -> void:
	_shots_shown += 1
	shot_shown.emit(_shots_shown - 1)


func _pop(amount: float) -> void:
	_place_points(_get_pop_point(), amount)


func _fly(amount: float) -> void:
	# Read the score's place every time, because the screen can still move or change size.
	var goal := total_label.get_global_rect().get_center()
	_place_points(_get_pop_point().lerp(goal, amount), lerpf(1.0, arrive_scale, amount))


func _add_shot(points: int) -> void:
	points_label.hide()
	_total += points
	_shots_added += 1
	_show_total(false)


func _show_total(is_skipped: bool) -> void:
	total_label.text = str(_total)
	score_sounds.play_score(_total, is_skipped)
	if _punch_tween != null:
		_punch_tween.kill()
	total_label.offset_transform_scale = Vector2.ONE * punch_scale
	_punch_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_punch_tween.tween_property(total_label, ^"offset_transform_scale", Vector2.ONE, punch_time)


func _finish_count() -> void:
	set_process_unhandled_input(false)
	points_label.hide()
	button.modulate.a = 0.0
	button.show()
	# Only works once it is visible, so the tap that skips can't press it.
	_count_tween = create_tween()
	_count_tween.tween_property(button, ^"modulate:a", 1.0, button_fade_time)
	_count_tween.tween_callback(button.set_disabled.bind(false))


func _get_pop_point() -> Vector2:
	return global_position + size * Vector2(0.5, pop_height)


func _place_points(center: Vector2, points_scale: float) -> void:
	points_label.scale = Vector2.ONE * points_scale
	points_label.position = center - global_position - points_label.pivot_offset
