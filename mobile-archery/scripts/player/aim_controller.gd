class_name AimController
extends Node3D
## Rotates itself, and so the camera and arrow spawn under it, but only while engaged.

@export var sources: Array[AimSource] = []
@export_range(0.0, 90.0, 0.5, "radians_as_degrees") var max_yaw: float = deg_to_rad(35.0)
@export_range(0.0, 85.0, 0.5, "radians_as_degrees") var max_pitch: float = deg_to_rad(25.0)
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
	rotation = Vector3(
		clampf(rotation.x + rate.y * delta, -max_pitch, max_pitch),
		clampf(rotation.y + rate.x * delta, -max_yaw, max_yaw),
		0.0
	)


## Eases back to straight ahead. Aiming again stops it.
func recenter() -> void:
	if _recenter_tween != null:
		_recenter_tween.kill()
	_recenter_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_recenter_tween.tween_property(self, ^"rotation", Vector3.ZERO, recenter_time)
