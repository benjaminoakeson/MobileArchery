class_name ResultsScreen
extends MenuScreen
## Adds up the points of a round: each shot's points pop up, tricks multiply them, and they fly into the
## score. The shots at one target come before those at the next. After the last stage of a set, the score of
## the whole set follows, and its XP. The button shows up once all of that is over. Tapping hurries one part
## along: the count at a target, or one of the moments of the XP.

## The final points of a shot are shown.
signal shot_shown(score: ShotScore)
## The shots at another target are next. Isn't sent for the first one.
signal target_changed(target: Target)

enum Part { NONE, COUNT, SET_TOTAL, XP }

const NO_SET_TOTAL := -1

@export var total_label: Label
## Shows the points of one shot. Placed freely, so it can't be inside a container.
@export var points_label: Label
## Names a trick of that shot. Placed freely as well.
@export var trick_label: Label
@export var score_sounds: ScoreSoundPlayer
@export var wallet_display: WalletDisplay
## Shows the score of a whole set. It is inside of set_score, which is hidden the rest of the time.
@export var set_total_label: Label
@export var set_score: Control
@export var xp_finale: XpFinale

@export_group("Gems")
## A shot worth at least this much pays gems. It gets a flash, a sound and a vibration.
@export_range(1, 100) var gem_points: int = 10
@export var gem_sound: AudioStreamPlayer
@export var flash: ScreenFlash
@export var gem_flash: Color = Color(0.65, 1.0, 0.8, 0.5)
@export_range(0, 1000, 5, "suffix:ms") var gem_vibration: int = 40

@export_group("Tricks")
@export var trick_sound: AudioStreamPlayer
## Time for a trick to slam in. The sounds are made for this.
@export_range(0.05, 1.0, 0.01, "suffix:s") var trick_land_time: float = 0.14
## Time from then on until the next trick, or until the points fly off.
@export_range(0.1, 3.0, 0.05, "suffix:s") var trick_time: float = 0.6
## Size of a trick when it starts to slam in.
@export_range(1.0, 10.0, 0.1) var trick_scale: float = 3.0
## Where tricks land, as a fraction of the screen from the top.
@export_range(0.0, 1.0, 0.01) var trick_height: float = 0.62

@export_group("Counting")
## Pause before the first shot at each target, while the camera moves there.
@export_range(0.0, 5.0, 0.05, "suffix:s") var start_pause: float = 1.2
## Time for a shot's points to pop up.
@export_range(0.05, 2.0, 0.05, "suffix:s") var pop_time: float = 0.3
## Time the points stay before they fly off.
@export_range(0.0, 2.0, 0.05, "suffix:s") var hold_time: float = 0.3
@export_range(0.05, 2.0, 0.05, "suffix:s") var fly_time: float = 0.4
## Time between points arriving and the next ones popping up.
@export_range(0.0, 5.0, 0.05, "suffix:s") var shot_pause: float = 0.55
## Time the score of the whole set stands on its own before its XP.
@export_range(0.0, 5.0, 0.05, "suffix:s") var set_total_time: float = 0.5
@export_range(0.05, 2.0, 0.05, "suffix:s") var button_fade_time: float = 0.25

## How many times faster a part runs after a tap.
@export_range(1.0, 20.0, 0.5, "suffix:x") var skip_speed: float = 4.0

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
var _trick_tween: Tween
var _scores: Array[ShotScore] = []
var _total: int = 0
var _set_total: int = NO_SET_TOTAL
var _xp_steps: Array[LevelProgress] = []
## What a tap hurries along.
var _part := Part.NONE
## How many times faster that runs.
var _speed: float = 1.0


func _ready() -> void:
	super()
	set_process_unhandled_input(false)
	if (
		total_label == null or points_label == null or score_sounds == null or wallet_display == null
		or set_total_label == null or set_score == null or xp_finale == null
		or gem_sound == null or flash == null or trick_label == null or trick_sound == null
	):
		push_error("%s is missing parts." % get_path())
		return
	total_label.offset_transform_enabled = true
	# Grow away from the word in front of it.
	total_label.offset_transform_pivot_ratio = Vector2(0.0, 0.5)
	set_score.offset_transform_enabled = true
	set_score.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	points_label.hide()
	trick_label.hide()
	xp_finale.finished.connect(_show_button)


## Only listens while there is something to hurry along.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		get_viewport().set_input_as_handled()
		_skip()


## Counts the points of a round, in this order. Shots at the same target have to be together. With a set total,
## that shows up at the end, and then the XP for it.
func show_scores(
	scores: Array[ShotScore], button_text: String, set_total: int = NO_SET_TOTAL,
	xp_steps: Array[LevelProgress] = []
) -> void:
	_scores = scores
	_set_total = set_total
	_xp_steps = xp_steps
	xp_finale.reset()
	button.text = button_text
	# Keeps its place while it can't be seen, so nothing moves when it shows up.
	set_score.modulate.a = 0.0
	set_score.visible = set_total != NO_SET_TOTAL
	_total = 0
	total_label.text = "0"
	button.hide()
	button.disabled = true
	open()
	_start_part(Part.COUNT)
	set_process_unhandled_input(true)
	if _count_tween != null:
		_count_tween.kill()
	_count_tween = _create_tween()
	_count_tween.tween_interval(start_pause)
	var target: Target = null
	for score in _scores:
		if score.target != null and score.target != target:
			if target != null:
				_count_tween.tween_callback(_go_to_target.bind(score.target))
				_count_tween.tween_interval(start_pause)
			target = score.target
		_count_tween.tween_callback(_show_shot.bind(score))
		(
			_count_tween.tween_method(_pop, 0.0, 1.0, pop_time)
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)
		_count_tween.tween_interval(hold_time)
		for trick in score.tricks.size():
			_count_tween.tween_callback(_show_trick.bind(score, trick))
			_count_tween.tween_interval(trick_land_time)
			_count_tween.tween_callback(_land_trick.bind(score, trick))
			(
				_count_tween.tween_method(_pop, punch_scale, 1.0, punch_time)
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			)
			_count_tween.tween_interval(maxf(trick_time - punch_time, 0.0))
		_count_tween.tween_callback(trick_label.hide)
		(
			_count_tween.tween_method(_fly, 0.0, 1.0, fly_time)
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		)
		_count_tween.tween_callback(_add_shot.bind(score.get_total()))
		_count_tween.tween_interval(shot_pause)
	_count_tween.tween_callback(_finish_count)


func _skip() -> void:
	if _part == Part.XP:
		xp_finale.skip()
	else:
		_set_speed(skip_speed)


## Every part starts at normal speed.
func _start_part(part: Part) -> void:
	_part = part
	_set_speed(1.0)


func _set_speed(speed: float) -> void:
	_speed = speed
	for tween: Tween in [_count_tween, _punch_tween, _trick_tween]:
		if tween != null and tween.is_valid():
			tween.set_speed_scale(speed)


func _create_tween() -> Tween:
	return create_tween().set_speed_scale(_speed)


## The shots at each target are a part of their own, so a tap doesn't hurry the next one.
func _go_to_target(target: Target) -> void:
	_start_part(Part.COUNT)
	target_changed.emit(target)


func _show_shot(score: ShotScore) -> void:
	_set_text(points_label, "+%d" % score.points)
	_pop(0.0)
	points_label.show()
	if score.tricks.is_empty():
		_pay_shot(score)


## Slams the name of a trick onto the screen.
func _show_trick(score: ShotScore, trick: int) -> void:
	_set_text(trick_label, score.get_trick_text(trick))
	trick_label.add_theme_color_override(&"font_color", score.tricks[trick].color)
	trick_sound.stream = score.tricks[trick].sound
	trick_sound.play()
	_slam(0.0)
	trick_label.show()
	if _trick_tween != null:
		_trick_tween.kill()
	_trick_tween = _create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_trick_tween.tween_method(_slam, 0.0, 1.0, trick_land_time)


## The points are multiplied as the trick lands.
func _land_trick(score: ShotScore, trick: int) -> void:
	_set_text(points_label, "+%d" % score.get_points_after(trick + 1))
	if trick == score.tricks.size() - 1:
		_pay_shot(score)


func _pay_shot(score: ShotScore) -> void:
	if score.get_total() >= gem_points:
		flash.flash(gem_flash)
		gem_sound.play()
		Input.vibrate_handheld(gem_vibration)
	shot_shown.emit(score)


func _pop(amount: float) -> void:
	_place_points(_get_pop_point(), amount)


func _slam(progress: float) -> void:
	# Can be seen well before it lands.
	trick_label.modulate.a = sqrt(progress)
	_place(trick_label, _get_point(trick_height), lerpf(trick_scale, 1.0, progress))


func _fly(amount: float) -> void:
	# Read the score's place every time, because the screen can still move or change size.
	var goal := total_label.get_global_rect().get_center()
	_place_points(_get_pop_point().lerp(goal, amount), lerpf(1.0, arrive_scale, amount))


func _add_shot(points: int) -> void:
	points_label.hide()
	_total += points
	total_label.text = str(_total)
	score_sounds.play_score(_total)
	if _punch_tween != null:
		_punch_tween.kill()
	_punch_tween = _punch(total_label)


## Makes something bigger for a moment.
func _punch(control: Control) -> Tween:
	control.offset_transform_scale = Vector2.ONE * punch_scale
	var tween := _create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, ^"offset_transform_scale", Vector2.ONE, punch_time)
	return tween


func _finish_count() -> void:
	if _set_total == NO_SET_TOTAL:
		_show_button()
		return
	set_total_label.text = str(_set_total)
	set_score.modulate.a = 1.0
	_punch(set_score)
	if _xp_steps.is_empty():
		_show_button()
		return
	_start_part(Part.SET_TOTAL)
	_count_tween = _create_tween()
	_count_tween.tween_interval(set_total_time)
	_count_tween.tween_callback(_show_xp)


func _show_xp() -> void:
	_start_part(Part.XP)
	xp_finale.play(_xp_steps, set_total_label.get_global_rect().get_center())


func _show_button() -> void:
	_start_part(Part.NONE)
	set_process_unhandled_input(false)
	button.modulate.a = 0.0
	button.show()
	# Only works once it is visible, so a tap that hurries things along can't press it.
	_count_tween = _create_tween()
	_count_tween.tween_property(button, ^"modulate:a", 1.0, button_fade_time)
	_count_tween.tween_callback(button.set_disabled.bind(false))


func _get_pop_point() -> Vector2:
	return _get_point(pop_height)


## In the middle, at a fraction of the screen from the top.
func _get_point(height: float) -> Vector2:
	return global_position + size * Vector2(0.5, height)


func _place_points(center: Vector2, points_scale: float) -> void:
	_place(points_label, center, points_scale)


func _set_text(label: Label, text: String) -> void:
	label.text = text
	label.reset_size()
	label.pivot_offset = label.size * 0.5


func _place(label: Label, center: Vector2, label_scale: float) -> void:
	label.scale = Vector2.ONE * label_scale
	label.position = center - global_position - label.pivot_offset
