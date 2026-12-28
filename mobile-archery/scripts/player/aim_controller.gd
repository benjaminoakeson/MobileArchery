class_name AimController
extends Node3D
## Rotates itself, and so the camera and arrow spawn under it, but only while engaged.
## It turns all the way around. Only looking up and down has a limit.

@export var sources: Array[AimSource] = []
## Turns sideways along with the aim, but never tilts. Without it the player's body stays behind and
## gets in the way of the camera. Leave empty for nothing.
@export var body: Node3D
## How far the aim goes up and down. The camera swings the other way, so far up it nears the ground.
@export_range(0.0, 85.0, 0.5, "radians_as_degrees") var max_pitch: float = deg_to_rad(45.0)
## Time to turn back to straight ahead when recentering.
@export_range(0.0, 3.0, 0.05, "suffix:s") var recenter_time: float = 0.4

var engaged: bool = false:
	set(value):
		engaged = value
		set_process(engaged)
		if engaged and _recenter_tween != null:
			_recenter_tween.kill()

var _recenter_tween: Tween


func _ready() -> void:
	set_process(engaged)


func _process(delta: float) -> void:
	var rate := Vector2.ZERO
	for source in sources:
		rate += source.get_turn_rate()
	if rate.is_zero_approx():
		return
	_turn_to(Vector3(
		clampf(rotation.x + rate.y * delta, -max_pitch, max_pitch),
		# Kept within half a turn to either side, so recentering takes the short way back.
		wrapf(rotation.y + rate.x * delta, -PI, PI),
		0.0
	))


## Eases back to straight ahead unless it should be instant. Aiming again stops it.
func recenter(is_instant: bool = false) -> void:
	if _recenter_tween != null:
		_recenter_tween.kill()
	if is_instant:
		_turn_to(Vector3.ZERO)
		return
	_recenter_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_recenter_tween.tween_method(_turn_to, rotation, Vector3.ZERO, recenter_time)


func _turn_to(angles: Vector3) -> void:
	rotation = angles
	if body != null:
		body.rotation.y = angles.y
