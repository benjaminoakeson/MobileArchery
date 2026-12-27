class_name DrawInput
extends Node
## Turns one finger into a bow draw: hold to engage, pull back for strength, angle the
## pull sideways for curve, let go to shoot. Letting go before the minimum strength cancels.

signal engaged(anchor: Vector2)
## The handle is the finger position, held inside a fan that opens downward from the anchor.
## Curve goes from -1 (left) to 1 (right).
signal drawn(handle: Vector2, strength: float, curve: float)
signal released(strength: float, curve: float)
signal cancelled

const NO_FINGER := -1

## How far the finger pulls for a full draw, as a fraction of the screen height.
@export_range(0.1, 0.8, 0.005) var full_draw_screen_fraction: float = 0.26
## The draw needed before letting go will shoot.
@export_range(0.0, 0.5, 0.01) var minimum_strength: float = 0.05

@export_group("Curve")
## Pull angle for a full curve, measured to either side of straight down. The pull can't go past it.
@export_range(10.0, 89.0, 1.0, "radians_as_degrees") var full_curve_angle: float = deg_to_rad(80.0)
## Pulls closer to straight down than this don't curve.
@export_range(0.0, 45.0, 0.5, "radians_as_degrees") var straight_angle: float = deg_to_rad(5.0)

## Turning this off cancels the current draw.
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			cancel()

var _finger: int = NO_FINGER
var _anchor: Vector2
var _strength: float = 0.0
var _curve: float = 0.0


func _notification(what: int) -> void:
	# The release event can be lost when the app goes to the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag and event.index == _finger:
		_update_draw(event.position)


func is_engaged() -> bool:
	return _finger != NO_FINGER


func cancel() -> void:
	if is_engaged():
		_finger = NO_FINGER
		cancelled.emit()


func get_full_draw_pixels() -> float:
	return maxf(get_viewport().get_visible_rect().size.y * full_draw_screen_fraction, 1.0)


func get_deadzone_pixels() -> float:
	return get_full_draw_pixels() * minimum_strength


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if enabled and not is_engaged():
			_finger = event.index
			_anchor = event.position
			_strength = 0.0
			_curve = 0.0
			engaged.emit(_anchor)
	elif event.index == _finger:
		if event.canceled:
			cancel()
			return
		_update_draw(event.position)
		if _strength < minimum_strength:
			cancel()
			return
		_finger = NO_FINGER
		released.emit(_strength, _curve)


func _update_draw(finger: Vector2) -> void:
	var full_draw := get_full_draw_pixels()
	var pull := finger - _anchor
	# 0 is straight down, negative is left, positive is right.
	var angle := clampf(atan2(pull.x, pull.y), -full_curve_angle, full_curve_angle)
	var direction := Vector2(sin(angle), cos(angle))
	# A finger outside the fan slides along its edge, so pulling up never adds strength.
	var distance := clampf(pull.dot(direction), 0.0, full_draw)
	_strength = distance / full_draw
	var amount := inverse_lerp(minf(straight_angle, full_curve_angle - 0.01), full_curve_angle, absf(angle))
	_curve = signf(angle) * clampf(amount, 0.0, 1.0)
	drawn.emit(_anchor + direction * distance, _strength, _curve)
