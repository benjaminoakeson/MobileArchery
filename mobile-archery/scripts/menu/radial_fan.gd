class_name RadialFan
extends Control
## Spreads its children over part of a circle around a point, such as options around the button that opened
## them. They fly out from there and back in. The children stay inside of this control, so make it as large
## as the part of the screen they may cover.

## From the point to the middle of each child.
@export_range(0.0, 2000.0, 1.0, "or_greater", "suffix:px") var radius: float = 480.0
## The part of the circle to use. 0 is straight up and 90 is to the right. A single child goes in the middle.
@export_range(-360.0, 360.0, 1.0, "radians_as_degrees") var first_angle: float = 0.0
@export_range(-360.0, 360.0, 1.0, "radians_as_degrees") var last_angle: float = deg_to_rad(90.0)

@export_group("Movement")
@export_range(0.05, 2.0, 0.01, "suffix:s") var fly_time: float = 0.35
## Time between one child flying out and the next.
@export_range(0.0, 0.5, 0.01, "suffix:s") var stagger_time: float = 0.05
## Size of the children at the point.
@export_range(0.0, 1.0, 0.05) var start_scale: float = 0.2

## The point they spread around, on the screen.
var _point: Vector2
var _tween: Tween


func _ready() -> void:
	resized.connect(_place)
	for option in _get_options():
		option.offset_transform_enabled = true
		option.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


## Flies out from a point on the screen.
func spread(point: Vector2) -> void:
	_point = point
	_place()
	_move(0.0, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)


## Flies back into the same point.
func gather() -> void:
	_move(1.0, 0.0, Tween.TRANS_CUBIC, Tween.EASE_IN)


func _place() -> void:
	var options := _get_options()
	var center := _get_center()
	for i in options.size():
		var weight := 0.5 if options.size() == 1 else float(i) / (options.size() - 1)
		var direction := Vector2.UP.rotated(lerpf(first_angle, last_angle, weight))
		var corner := center + direction * radius - options[i].size * 0.5
		options[i].position = corner.clamp(Vector2.ZERO, (size - options[i].size).max(Vector2.ZERO))


func _move(from: float, to: float, trans: Tween.TransitionType, tween_ease: Tween.EaseType) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(trans).set_ease(tween_ease)
	var options := _get_options()
	for i in options.size():
		_set_spread(from, options[i])
		(
			_tween.tween_method(_set_spread.bind(options[i]), from, to, fly_time)
			.set_delay(i * stagger_time)
		)


## Puts an option on its way, from 0 at the point to 1 in its place. Only what is seen moves.
func _set_spread(amount: float, option: Control) -> void:
	var way := _get_center() - (option.position + option.size * 0.5)
	option.offset_transform_position = way * (1.0 - amount)
	option.offset_transform_scale = Vector2.ONE * lerpf(start_scale, 1.0, amount)


func _get_center() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * _point


func _get_options() -> Array[Control]:
	var options: Array[Control] = []
	for child in get_children():
		if child is Control and child.visible:
			options.append(child)
	return options
