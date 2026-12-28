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


## The points with all tricks counted, and the tricks below that.
func show_shot(score: ShotScore) -> void:
	var lines: PackedStringArray = ["+%d" % score.get_total()]
	for i in score.tricks.size():
		lines.append(score.get_trick_text(i))
	_show_text("\n".join(lines))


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
