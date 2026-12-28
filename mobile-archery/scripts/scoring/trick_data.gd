class_name TrickData
extends Resource
## A special way to hit a target, which multiplies the points of the shot.

@export var title: String = "Trick"
@export_range(1, 20) var multiplier: int = 2
## Added every further time it was done in the same shot, such as for more bounces.
@export_range(0, 20) var extra_multiplier: int = 0

@export_group("Look")
@export var color: Color = Color.WHITE
@export var sound: AudioStream


func get_multiplier(times: int) -> int:
	return multiplier + maxi(times - 1, 0) * extra_multiplier
