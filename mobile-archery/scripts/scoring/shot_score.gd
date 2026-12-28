class_name ShotScore
extends RefCounted
## What a shot is worth. A miss has no points and no tricks.

## Points of the ring it hit.
var points: int = 0
var tricks: Array[TrickData] = []
## What each of the tricks multiplies the points by.
var multipliers: PackedInt32Array = []


func add_trick(trick: TrickData, times: int = 1) -> void:
	tricks.append(trick)
	multipliers.append(trick.get_multiplier(times))


func get_total() -> int:
	return get_points_after(tricks.size())


## The points with only the first few tricks counted.
func get_points_after(trick_count: int) -> int:
	var total := points
	for i in mini(trick_count, multipliers.size()):
		total *= multipliers[i]
	return total


## Such as "Ricochet ×3".
func get_trick_text(index: int) -> String:
	return "%s ×%d" % [tricks[index].title, multipliers[index]]
