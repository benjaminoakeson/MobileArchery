class_name XpFinale
extends Control
## Pays out the XP of a set. Orbs stream into a large XP bar, a full bar bursts into the next level, and a
## new rank gets the whole screen. Skipping goes on to the next of those moments, or else to the end.

signal finished

enum Phase { IDLE, FILLING, LEVEL_UP, DONE }

@export var panel: Control
## The part of the panel that makes room when a new level lands on it.
@export var summary: Control
@export var gained_label: Label
@export var level_label: Label
@export var rank_label: Label
@export var xp_bar: XpBar
@export var orbs: OrbStream
## Bursts out of the bar when it is full.
@export var sparks: CPUParticles2D
## Lands on the panel for a new level.
@export var level_up_label: Label
@export var rank_reveal: RankReveal
@export var flash: ScreenFlash

@export_group("Sounds")
@export var orb_sounds: RisingSoundPlayer
@export var level_sound: AudioStreamPlayer
@export var rank_sound: AudioStreamPlayer

@export_group("Texts")
## With %d for the XP of the set.
@export var gained_text: String = "+%d XP"
## With %d for the level.
@export var level_text: String = "Level %d"
@export var level_up_text: String = "Level %d!"

@export_group("Filling")
@export_range(0.05, 2.0, 0.05, "suffix:s") var intro_time: float = 0.35
## For the XP of a whole set.
@export_range(1, 60) var orb_count: int = 14
## Time between the first and the last of them.
@export_range(0.05, 5.0, 0.05, "suffix:s") var stream_time: float = 0.8
## Time the bar takes to catch up with an orb.
@export_range(0.01, 1.0, 0.01, "suffix:s") var catch_up_time: float = 0.12
@export_range(1.0, 2.0, 0.005) var orb_punch: float = 1.02
@export_range(0.05, 1.0, 0.01, "suffix:s") var orb_punch_time: float = 0.15

@export_group("Level Up")
## How long a new level is shown before the bar goes on.
@export_range(0.1, 5.0, 0.05, "suffix:s") var level_time: float = 1.0
## The same for a level that is followed by another one right away.
@export_range(0.1, 5.0, 0.05, "suffix:s") var quick_level_time: float = 0.45
@export_range(0.1, 10.0, 0.05, "suffix:s") var rank_time: float = 1.8
## Time until the new level lands. The sounds are made for this.
@export_range(0.05, 1.0, 0.01, "suffix:s") var land_time: float = 0.18
@export_range(1.0, 10.0, 0.1) var land_scale: float = 3.5
## Time for the new level to make way again.
@export_range(0.05, 1.0, 0.01, "suffix:s") var fade_time: float = 0.2
@export_range(0.0, 100.0, 1.0, "suffix:px") var shake: float = 22.0
@export_range(0.05, 2.0, 0.05, "suffix:s") var shake_time: float = 0.4
@export var level_flash: Color = Color(0.55, 0.85, 1.0, 0.55)
@export var rank_flash: Color = Color(1.0, 0.85, 0.4, 0.7)
@export_range(0, 1000, 5, "suffix:ms") var level_vibration: int = 60
@export_range(0, 1000, 5, "suffix:ms") var rank_vibration: int = 180

## How many times faster a moment runs after skip().
@export_range(1.0, 20.0, 0.5, "suffix:x") var skip_speed: float = 4.0

var _phase := Phase.IDLE
## How many times faster this phase runs.
var _speed: float = 1.0
var _steps: Array[LevelProgress] = []
var _step: int = 0
var _total: int = 0
## Where the orbs come from, on the screen.
var _from: Vector2
var _shown_xp: float = 0.0
var _orbs_in_step: int = 1
## Moves on to what comes next.
var _flow: Tween
var _bar_tween: Tween
var _punch_tween: Tween
var _label_tween: Tween


func _ready() -> void:
	hide()
	if (
		panel == null or summary == null or gained_label == null or level_label == null
		or rank_label == null or xp_bar == null or orbs == null or sparks == null or level_up_label == null
		or rank_reveal == null or flash == null or orb_sounds == null or level_sound == null
		or rank_sound == null
	):
		push_error("%s is missing parts." % get_path())
		return
	for control: Control in [panel, gained_label, level_up_label]:
		control.offset_transform_enabled = true
	level_up_label.hide()
	orbs.arrived.connect(_on_orb_arrived)
	orbs.finished.connect(_finish_step)


## Whether there is anything left to hurry along.
func is_playing() -> bool:
	return _phase == Phase.FILLING or _phase == Phase.LEVEL_UP


## Shows XP flowing out of a point on the screen into these levels.
func play(steps: Array[LevelProgress], from: Vector2) -> void:
	reset()
	if steps.is_empty():
		finished.emit()
		return
	_steps = steps
	_step = 0
	_from = from
	_total = 0
	for step in steps:
		_total += step.to_xp - step.from_xp
	gained_label.text = gained_text % _total
	_show_step()
	orb_sounds.restart()
	_start_phase(Phase.FILLING)
	show()
	modulate.a = 0.0
	panel.offset_transform_scale = Vector2.ONE * 0.8
	gained_label.offset_transform_scale = Vector2.ZERO
	_restart_flow().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flow.tween_property(self, ^"modulate:a", 1.0, intro_time * 0.6).set_trans(Tween.TRANS_LINEAR)
	_flow.tween_property(panel, ^"offset_transform_scale", Vector2.ONE, intro_time)
	_flow.tween_property(gained_label, ^"offset_transform_scale", Vector2.ONE, intro_time)
	_flow.chain().tween_callback(_fill)


## Hurries the bar along until it is full, or a new level until it is over.
func skip() -> void:
	if is_playing():
		_set_speed(skip_speed)


## Takes everything away, ready for the next time.
func reset() -> void:
	for tween: Tween in [_flow, _bar_tween, _punch_tween, _label_tween]:
		if tween != null:
			tween.kill()
	_start_phase(Phase.IDLE)
	orbs.stop()
	sparks.emitting = false
	level_up_label.hide()
	summary.modulate.a = 1.0
	rank_reveal.hide()
	_show_entrance_done()
	hide()


## Every phase starts at normal speed.
func _start_phase(phase: Phase) -> void:
	if phase == _phase:
		return
	_phase = phase
	_set_speed(1.0)


func _set_speed(speed: float) -> void:
	_speed = speed
	orbs.speed_scale = speed
	sparks.speed_scale = speed
	rank_reveal.set_speed(speed)
	for tween: Tween in [_flow, _bar_tween, _punch_tween, _label_tween]:
		if tween != null and tween.is_valid():
			tween.set_speed_scale(speed)


func _create_tween() -> Tween:
	return create_tween().set_speed_scale(_speed)


func _show_entrance_done() -> void:
	modulate.a = 1.0
	panel.offset_transform_scale = Vector2.ONE
	panel.offset_transform_position = Vector2.ZERO
	gained_label.offset_transform_scale = Vector2.ONE


## Shows the level the bar is about to fill.
func _show_step() -> void:
	var step := _steps[_step]
	level_label.text = level_text % step.level
	rank_label.text = step.rank
	_set_shown_xp(step.from_xp)


func _set_shown_xp(amount: float) -> void:
	if _bar_tween != null:
		_bar_tween.kill()
	_move_bar(amount)


func _move_bar(amount: float) -> void:
	_shown_xp = amount
	xp_bar.show_xp(amount, _steps[_step].cost)


func _fill() -> void:
	_start_phase(Phase.FILLING)
	var step := _steps[_step]
	var earned := step.to_xp - step.from_xp
	if earned <= 0:
		_finish_step()
		return
	var share := float(earned) / _total
	_orbs_in_step = maxi(roundi(orb_count * share), 1)
	orbs.stream(
		_from,
		xp_bar.get_point(step.from_xp, step.cost),
		xp_bar.get_point(step.to_xp, step.cost),
		_orbs_in_step,
		stream_time * share
	)


func _on_orb_arrived(index: int) -> void:
	var step := _steps[_step]
	var goal := lerpf(step.from_xp, step.to_xp, float(index + 1) / _orbs_in_step)
	if _bar_tween != null:
		_bar_tween.kill()
	_bar_tween = _create_tween()
	_bar_tween.tween_method(_move_bar, _shown_xp, goal, catch_up_time)
	orb_sounds.play_next()
	_punch(orb_punch)


func _finish_step() -> void:
	if _steps[_step].is_complete():
		_level_up()
		return
	_start_phase(Phase.DONE)
	finished.emit()


func _level_up() -> void:
	_start_phase(Phase.LEVEL_UP)
	sparks.global_position = xp_bar.get_global_rect().get_center()
	sparks.restart()
	_step += 1
	_show_step()
	var step := _steps[_step]
	var is_rank := step.is_new_rank
	if is_rank:
		rank_sound.play()
		rank_reveal.reveal(step)
	else:
		level_sound.play()
		_drop_level_label(level_up_text % step.level)
	var landing := rank_reveal.land_time if is_rank else land_time
	_restart_flow()
	_flow.tween_interval(landing)
	_flow.tween_callback(_land.bind(is_rank))
	var time := quick_level_time if step.is_complete() else level_time
	_flow.tween_interval(maxf((rank_time if is_rank else time) - landing, 0.0))
	_flow.tween_callback(_hide_moment)
	_flow.tween_callback(_fill)


## The moment the new level or rank hits the screen.
func _land(is_rank: bool) -> void:
	flash.flash(rank_flash if is_rank else level_flash)
	Input.vibrate_handheld(rank_vibration if is_rank else level_vibration)
	_restart_punch().tween_method(_shake_panel, 0.0, 1.0, shake_time)


func _shake_panel(progress: float) -> void:
	var strength := shake * (1.0 - progress) * (1.0 - progress)
	panel.offset_transform_position = Vector2(sin(progress * 47.0), cos(progress * 61.0)) * strength


func _drop_level_label(text: String) -> void:
	level_up_label.text = text
	level_up_label.modulate.a = 0.0
	level_up_label.offset_transform_scale = Vector2.ONE * land_scale
	level_up_label.show()
	if _label_tween != null:
		_label_tween.kill()
	_label_tween = _create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_label_tween.tween_property(level_up_label, ^"offset_transform_scale", Vector2.ONE, land_time)
	_label_tween.set_trans(Tween.TRANS_LINEAR)
	_label_tween.tween_property(level_up_label, ^"modulate:a", 1.0, land_time * 0.5)
	_label_tween.tween_property(summary, ^"modulate:a", 0.0, land_time * 0.5)


func _hide_moment() -> void:
	rank_reveal.dismiss()
	if not level_up_label.visible:
		return
	if _label_tween != null:
		_label_tween.kill()
	_label_tween = _create_tween().set_parallel()
	_label_tween.tween_property(level_up_label, ^"modulate:a", 0.0, fade_time)
	_label_tween.tween_property(summary, ^"modulate:a", 1.0, fade_time)
	_label_tween.chain().tween_callback(level_up_label.hide)


## Makes the panel bigger for a moment.
func _punch(strength: float) -> void:
	panel.offset_transform_scale = Vector2.ONE * strength
	_restart_punch().tween_property(panel, ^"offset_transform_scale", Vector2.ONE, orb_punch_time)


func _restart_punch() -> Tween:
	if _punch_tween != null:
		_punch_tween.kill()
	panel.offset_transform_position = Vector2.ZERO
	_punch_tween = _create_tween()
	return _punch_tween


func _restart_flow() -> Tween:
	if _flow != null:
		_flow.kill()
	_flow = _create_tween()
	return _flow
