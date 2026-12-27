class_name AimSource
extends Node
## Base for anything that can steer the aim.


## Turning speed in rad/s: x turns left (+) or right (-), y looks up (+) or down (-).
func get_turn_rate() -> Vector2:
	return Vector2.ZERO
