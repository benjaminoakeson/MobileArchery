class_name ScreenFlash
extends TextureRect
## Lights up the screen for a moment. Its texture sets the shape, and should be white.

@export_range(0.05, 2.0, 0.05, "suffix:s") var fade_time: float = 0.4

var _tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


## The alpha of the color is how strong the flash is.
func flash(color: Color) -> void:
	if _tween != null:
		_tween.kill()
	modulate = color
	show()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"modulate:a", 0.0, fade_time)
	_tween.tween_callback(hide)
