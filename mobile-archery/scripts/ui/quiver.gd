class_name Quiver
extends Control
## Shows how many arrows are left: one in the quiver for each, and a number.
## Slides in when it is filled and out when it is put away. Its offset transform in the scene is
## where it rests, so it can be tilted and hang off the screen. It has to count for touches as well, or they
## would only work where the quiver isn't drawn.

## The quiver was tapped, as long as it isn't put away.
signal pressed

@export var arrow_texture: Texture2D:
	set(value):
		arrow_texture = value
		queue_redraw()
@export var count_label: Label
## Covers the quiver and its arrows.
@export var button: BaseButton

@export_group("Arrows")
@export var arrow_size: Vector2 = Vector2(108.0, 540.0)
## The point all arrows lean out from, usually near the bottom of the quiver.
@export var arrow_root: Vector2 = Vector2(195.0, 500.0)
## Lean of the outermost arrows to either side.
@export_range(0.0, 45.0, 0.5, "radians_as_degrees") var max_lean: float = deg_to_rad(11.0)
## Lean between two arrows, as long as they fit within the outermost ones.
@export_range(0.0, 45.0, 0.5, "radians_as_degrees") var arrow_lean: float = deg_to_rad(11.0)

@export_group("Movement")
## Where it slides in from and out to, relative to where it rests.
@export var slide: Vector2 = Vector2(-320.0, 420.0)
@export_range(0.05, 2.0, 0.05, "suffix:s") var slide_time: float = 0.45
## How far a shot arrow flies out before it is gone.
@export_range(0.0, 500.0, 1.0, "or_greater", "suffix:px") var leave_distance: float = 300.0
@export_range(0.05, 2.0, 0.05, "suffix:s") var leave_time: float = 0.3

var _rest_offset: Vector2
var _capacity: int = 0
var _arrows_left: int = 0
## How far along the arrow that was just taken out is, from 0 to 1.
var _leaving: float = 1.0
var _slide_tween: Tween
var _leave_tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if arrow_texture == null or count_label == null or button == null:
		push_error("%s needs an arrow texture, a count label and a button." % get_path())
	else:
		button.pressed.connect(pressed.emit)
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	offset_transform_enabled = true
	_rest_offset = offset_transform_position
	offset_transform_position = _rest_offset + slide
	modulate.a = 0.0
	hide()


## Shows a full quiver.
func fill(arrows: int) -> void:
	_capacity = arrows
	if _leave_tween != null:
		_leave_tween.kill()
	_set_leaving(1.0)
	_set_arrows_left(arrows)
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	show()
	_slide_to(_rest_offset, 1.0, Tween.EASE_OUT)


## Takes out one arrow, leaving this many.
func take_arrow(arrows_left: int) -> void:
	_set_arrows_left(arrows_left)
	if _leave_tween != null:
		_leave_tween.kill()
	_leave_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_leave_tween.tween_method(_set_leaving, 0.0, 1.0, leave_time)


func put_away() -> void:
	# Touches go straight through while it leaves.
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_slide_to(_rest_offset + slide, 0.0, Tween.EASE_IN)
	_slide_tween.chain().tween_callback(hide)


## The middle of its bottom part, on the screen.
func get_screen_center() -> Vector2:
	return get_global_transform_with_canvas() * offset_transform_pivot


func _draw() -> void:
	if arrow_texture == null:
		return
	for i in _arrows_left:
		_draw_arrow(i, 0.0, 1.0)
	if _leaving < 1.0:
		_draw_arrow(_arrows_left, _leaving * leave_distance, 1.0 - _leaving)


func _draw_arrow(index: int, raised: float, alpha: float) -> void:
	var half_count := (_capacity - 1) * 0.5
	var lean := 0.0
	if half_count > 0.0:
		lean = (index - half_count) * minf(arrow_lean, max_lean / half_count)
	draw_set_transform(arrow_root, lean)
	var corner := Vector2(-arrow_size.x * 0.5, -arrow_size.y - raised)
	draw_texture_rect(arrow_texture, Rect2(corner, arrow_size), false, Color(1.0, 1.0, 1.0, alpha))


func _set_arrows_left(arrows: int) -> void:
	_arrows_left = maxi(arrows, 0)
	if count_label != null:
		count_label.text = str(_arrows_left)
	queue_redraw()


func _set_leaving(amount: float) -> void:
	_leaving = amount
	queue_redraw()


func _slide_to(offset: Vector2, alpha: float, tween_ease: Tween.EaseType) -> void:
	if _slide_tween != null:
		_slide_tween.kill()
	_slide_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(tween_ease)
	_slide_tween.tween_property(self, ^"offset_transform_position", offset, slide_time)
	_slide_tween.tween_property(self, ^"modulate:a", alpha, slide_time)
