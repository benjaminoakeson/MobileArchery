class_name SimulationClock
extends Node
## Owns gameplay time. Always advances in steps of the same size; speed only changes how many
## steps run, so results don't depend on frame rate or game speed.

## Emitted once per simulation step. All gameplay simulation runs from this.
signal stepped(step_delta: float)
signal paused_changed(is_paused: bool)
signal speed_changed(speed: float)

@export_range(30, 240, 1, "suffix:Hz") var steps_per_second: int = 120
## 1 is normal speed, 0.5 is half speed, 2 is double speed.
@export_range(0.0, 4.0, 0.01, "or_greater") var speed: float = 1.0:
	set(value):
		if speed == value:
			return
		speed = value
		speed_changed.emit(get_speed())
@export var paused: bool = false:
	set(value):
		if paused == value:
			return
		paused = value
		paused_changed.emit(paused)
## Longest real frame that is simulated. After a longer hitch the game resumes instead of catching up.
@export_range(0.02, 0.5, 0.01, "suffix:s") var max_frame_time: float = 0.1

## Multiplies the speed for a moment, such as while the player hurries something along. Separate, so that
## whatever sets one of them doesn't have to know about the other.
var boost: float = 1.0:
	set(value):
		if boost == value:
			return
		boost = value
		speed_changed.emit(get_speed())
## Steps run so far.
var step_count: int = 0

var _pending: float = 0.0


func _init() -> void:
	# Run before the nodes that draw simulated objects.
	process_priority = -100


func _process(delta: float) -> void:
	if paused:
		return
	var step_delta := get_step_delta()
	_pending += scale_delta(delta)
	while _pending >= step_delta and not paused:
		_pending -= step_delta
		_step(step_delta)


## Game time covered by one step.
func get_step_delta() -> float:
	return 1.0 / steps_per_second


## How fast the game runs right now, with the boost. Being paused is separate.
func get_speed() -> float:
	return maxf(speed * boost, 0.0)


## Converts a real frame time to game time, for visuals that should slow and pause with the game.
func scale_delta(delta: float) -> float:
	return 0.0 if paused else minf(delta, max_frame_time) * get_speed()


## How far time is between the last step and the next one, from 0 to 1. Use it to smooth visuals.
func get_step_fraction() -> float:
	return clampf(_pending * steps_per_second, 0.0, 1.0)


func _step(step_delta: float) -> void:
	step_count += 1
	stepped.emit(step_delta)
