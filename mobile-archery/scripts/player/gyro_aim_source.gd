class_name GyroAimSource
extends AimSource
## Aims by turning the phone. At sensitivity 1 the view turns exactly as far as the phone does.

@export_range(0.1, 5.0, 0.05) var sensitivity: float = 1.0
@export var invert_horizontal: bool = false
@export var invert_vertical: bool = false


func get_turn_rate() -> Vector2:
	var gyro := Input.get_gyroscope()
	var rate := Vector2(gyro.y, gyro.x) * sensitivity
	if invert_horizontal:
		rate.x = -rate.x
	if invert_vertical:
		rate.y = -rate.y
	return rate
