class_name ShotResultLabel
extends Label
## Briefly shows the result of a shot.

@export_range(0.1, 10.0, 0.1, "suffix:s") var show_time: float = 1.5
@export var miss_text: String = "Miss"

var _tween: Tween


func _ready() -> void:
	hide()


func show_score(points: int, _ring: int) -> void:
	_show_text("+%d" % points)


func show_miss(_arrow: Arrow) -> void:
	_show_text(miss_text)


## Landing anywhere but in a target is a miss too.
func show_landing(arrow: Arrow) -> void:
	if not arrow.is_on_target():
		show_miss(arrow)


func _show_text(new_text: String) -> void:
	text = new_text
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(show_time)
	_tween.tween_callback(hide)
