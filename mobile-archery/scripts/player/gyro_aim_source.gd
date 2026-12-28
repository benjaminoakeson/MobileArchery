class_name GyroAimSource
extends AimSource
## Aims by turning the phone. At sensitivity 1 the view turns exactly as far as the phone does.
## Gravity tells which way is up, so turning around counts in full however the phone is held.

@export_range(0.1, 5.0, 0.05) var sensitivity: float = 1.0
@export var invert_horizontal: bool = false
@export var invert_vertical: bool = false

## With the phone overhead, twisting it sideways hardly turns it around the real up. The phone's own
## long axis counts as up there. Both angles are how far the screen faces down, from upright.
@export_group("Lying Down")
## Up to here, only gravity decides.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var gravity_until: float = deg_to_rad(35.0)
## From here on, only the phone's long axis decides.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var phone_axis_from: float = deg_to_rad(60.0)


func get_turn_rate() -> Vector2:
	var gyro := Input.get_gyroscope()
	var up := _get_up(Input.get_gravity())
	# The phone's right side, kept level, so turning with a crooked phone doesn't look up or down.
	var right := (Vector3.RIGHT - up * up.x).normalized()
	var rate := Vector2(gyro.dot(up), gyro.dot(right)) * sensitivity
	if invert_horizontal:
		rate.x = -rate.x
	if invert_vertical:
		rate.y = -rate.y
	return rate


## The direction to turn around, in the phone's own axes: x right, y along its length, z out of the screen.
func _get_up(gravity: Vector3) -> Vector3:
	if gravity.is_zero_approx():
		# No sensor, or no reading yet.
		return Vector3.UP
	var up := -gravity.normalized()
	var lying := smoothstep(sin(gravity_until), sin(phone_axis_from), -up.z)
	return up.lerp(Vector3.UP, lying).normalized()
