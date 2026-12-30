class_name ArrowStats
extends Resource
## What the weight of an arrow does to a shot. A light one leaves the bow faster, and a heavy one keeps more
## of its speed when it glances off something. The curve bends all of them the same.

## An arrow of this weight gets exactly the speed of the bow, and glances off as SurfaceData says.
const NORMAL_WEIGHT := 26.0
## The bow also has to move its own string and limbs, in grams. The more that is, the less the weight of the
## arrow matters for its speed.
const MOVING_BOW_WEIGHT := 8.0

@export_range(10.0, 60.0, 0.5, "or_greater", "suffix:g") var weight: float = 26.0


## What the arrow speed of a bow is multiplied with. The bow puts the same energy into every arrow.
func get_speed_factor() -> float:
	return sqrt((NORMAL_WEIGHT + MOVING_BOW_WEIGHT) / (weight + MOVING_BOW_WEIGHT))


## How hard a glance slows it down, for ShotData.
func get_glance_loss() -> float:
	return NORMAL_WEIGHT / weight
