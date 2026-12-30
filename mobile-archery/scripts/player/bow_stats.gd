class_name BowStats
extends Resource
## How a bow turns a pull on the screen into arrow speed and curve.

## Distance at which max_curve is measured.
const CURVE_DISTANCE := 10.0

## Arrow speed at the weakest draw that still fires.
@export_range(1.0, 100.0, 0.5, "or_greater", "suffix:m/s") var min_speed: float = 12.0
## Arrow speed at full draw.
@export_range(1.0, 150.0, 0.5, "or_greater", "suffix:m/s") var max_speed: float = 55.0
## How far the finger pulls for a full draw, as a fraction of the screen height. A longer pull gives finer
## control over the strength.
@export_range(0.1, 0.8, 0.005) var full_draw_screen_fraction: float = 0.26

@export_group("Curve")
## How far a fully curved arrow bends sideways over its first 10 m, at any draw strength.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:m") var max_curve: float = 2.0
## How fast a fully curved arrow spins.
@export_range(0.0, 30.0, 0.5, "suffix:turns/s") var max_spin: float = 8.0


func get_speed(strength: float, minimum_strength: float) -> float:
	return lerpf(min_speed, max_speed, clampf(inverse_lerp(minimum_strength, 1.0, strength), 0.0, 1.0))


## Sideways acceleration for a curve from -1 (left) to 1 (right). Scales with speed squared, so
## the arrow follows the same bend however hard the shot is.
func get_curve_acceleration(curve: float, arrow_speed: float) -> float:
	var flight_rate := arrow_speed / CURVE_DISTANCE
	return 2.0 * max_curve * curve * flight_rate * flight_rate


func get_spin(curve: float) -> float:
	return -curve * max_spin * TAU
