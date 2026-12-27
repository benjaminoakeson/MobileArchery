class_name MenuScreen
extends Control
## A screen with one button that slides and fades in and out. Can turn around halfway.

## The button was pressed.
signal confirmed

@export var button: Button
## The part that slides. The rest of the screen only fades.
@export var content: Control
## Where the content slides in from and out to.
@export var slide: Vector2 = Vector2(0.0, 220.0)
@export_range(0.05, 2.0, 0.05, "suffix:s") var transition_time: float = 0.45

var _is_open: bool = false
var _tween: Tween


func _ready() -> void:
	if button == null or content == null:
		push_error("%s needs a button and content." % get_path())
		return
	button.pressed.connect(_on_button_pressed)
	content.offset_transform_enabled = true
	content.offset_transform_position = slide
	modulate.a = 0.0
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	hide()


func open() -> void:
	_is_open = true
	show()
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	_move(1.0, Vector2.ZERO, Tween.EASE_OUT)


func close() -> void:
	_is_open = false
	# Touches go straight through while it leaves.
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_move(0.0, slide, Tween.EASE_IN)
	_tween.chain().tween_callback(hide)


func _move(alpha: float, offset: Vector2, tween_ease: Tween.EaseType) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(tween_ease)
	_tween.tween_property(self, ^"modulate:a", alpha, transition_time)
	_tween.tween_property(content, ^"offset_transform_position", offset, transition_time)


func _on_button_pressed() -> void:
	if _is_open:
		confirmed.emit()
