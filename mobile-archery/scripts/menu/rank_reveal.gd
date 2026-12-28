class_name RankReveal
extends Control
## Gives a new rank the whole screen: a badge lands in front of turning rays, with the name under it.

@export var badge: Control
@export var rank_label: Label
@export var level_label: Label
## With %d for the level.
@export var level_text: String = "Level %d"

@export_group("Movement")
@export_range(0.05, 2.0, 0.01, "suffix:s") var land_time: float = 0.4
## Size of the badge when it starts to fall in.
@export_range(1.0, 10.0, 0.1) var start_scale: float = 3.5
## From the badge landing to the name popping up.
@export_range(0.0, 2.0, 0.01, "suffix:s") var name_delay: float = 0.05
@export_range(0.05, 2.0, 0.01, "suffix:s") var name_time: float = 0.35
@export_range(0.05, 2.0, 0.01, "suffix:s") var fade_time: float = 0.2

var _tween: Tween
var _speed: float = 1.0


func _ready() -> void:
	if badge == null or rank_label == null or level_label == null:
		push_error("%s is missing parts." % get_path())
		return
	badge.offset_transform_enabled = true
	rank_label.offset_transform_enabled = true
	hide()


func reveal(progress: LevelProgress) -> void:
	rank_label.text = progress.rank
	level_label.text = level_text % progress.level
	_restart()
	modulate.a = 0.0
	badge.offset_transform_scale = Vector2.ONE * start_scale
	rank_label.offset_transform_scale = Vector2.ZERO
	show()
	_tween.tween_property(self, ^"modulate:a", 1.0, minf(fade_time, land_time))
	(
		_tween.parallel().tween_property(badge, ^"offset_transform_scale", Vector2.ONE, land_time)
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	)
	_tween.tween_interval(name_delay)
	(
		_tween.tween_property(rank_label, ^"offset_transform_scale", Vector2.ONE, name_time)
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func dismiss() -> void:
	if not visible:
		return
	_restart()
	_tween.tween_property(self, ^"modulate:a", 0.0, fade_time)
	_tween.tween_callback(hide)


## How many times faster it moves, also when it is already moving.
func set_speed(speed: float) -> void:
	_speed = speed
	if _tween != null and _tween.is_valid():
		_tween.set_speed_scale(speed)


func _restart() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_speed_scale(_speed)
