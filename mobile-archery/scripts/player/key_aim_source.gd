class_name KeyAimSource
extends AimSource
## Arrow-key aiming for testing on desktop, where there is no gyro. Does nothing on phones.

@export_range(1.0, 90.0, 1.0, "radians_as_degrees") var turn_speed: float = deg_to_rad(10.0)

var _available: bool = not OS.has_feature("mobile")


func get_turn_rate() -> Vector2:
	if not _available:
		return Vector2.ZERO
	return Input.get_vector(&"ui_right", &"ui_left", &"ui_down", &"ui_up") * turn_speed
