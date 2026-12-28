class_name OrbStream
extends Control
## Orbs that fly from one point on the screen to a line, one after another, each on its own curve.
## Draws all of them itself, so they need no nodes.

## One of the orbs has arrived, counted from 0.
signal arrived(index: int)
signal finished

## Spreads the curves evenly without a visible pattern.
const GOLDEN_RATIO := 0.618034

@export var texture: Texture2D
@export_range(1.0, 300.0, 1.0, "suffix:px") var orb_size: float = 84.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var fly_time: float = 0.45
## How far the curves swing out to either side.
@export_range(0.0, 1000.0, 1.0, "or_greater", "suffix:px") var spread: float = 420.0

@export_group("Trail")
@export_range(0, 10) var trail_length: int = 4
@export_range(0.0, 0.2, 0.005, "suffix:s") var trail_spacing: float = 0.018

## How many times faster the orbs fly.
var speed_scale: float = 1.0

var _from: Vector2
var _first_goal: Vector2
var _last_goal: Vector2
var _count: int = 0
var _arrived: int = 0
## Time between one orb and the next.
var _interval: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	if texture == null:
		push_error("%s needs a texture." % get_path())


func _process(delta: float) -> void:
	_time += delta * speed_scale
	while _arrived < _count and _time >= _arrived * _interval + fly_time:
		_arrived += 1
		arrived.emit(_arrived - 1)
	queue_redraw()
	if _arrived >= _count and is_processing():
		set_process(false)
		finished.emit()


func _draw() -> void:
	for i in range(_arrived, _count):
		var time := _time - i * _interval
		if time <= 0.0:
			break
		for step in range(trail_length, -1, -1):
			var progress := (time - step * trail_spacing) / fly_time
			if progress <= 0.0:
				continue
			var fade := 1.0 - float(step) / (trail_length + 1)
			# Pops up at the start.
			var length := orb_size * lerpf(0.35, 1.0, fade) * minf(progress * 5.0, 1.0)
			var corner := _get_point(i, progress) - Vector2.ONE * length * 0.5
			draw_texture_rect(
				texture, Rect2(corner, Vector2.ONE * length), false, Color(1.0, 1.0, 1.0, fade * fade)
			)


## Points are on the screen. The first orb goes to the first goal and the last one to the last goal.
func stream(from: Vector2, first_goal: Vector2, last_goal: Vector2, count: int, time: float) -> void:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	_from = to_local * from
	_first_goal = to_local * first_goal
	_last_goal = to_local * last_goal
	_count = maxi(count, 1)
	_interval = time / _count
	_arrived = 0
	_time = 0.0
	set_process(true)


## Takes all orbs away without finishing.
func stop() -> void:
	_count = 0
	_arrived = 0
	set_process(false)
	queue_redraw()


func _get_point(index: int, progress: float) -> Vector2:
	var goal := _first_goal.lerp(_last_goal, float(index + 1) / _count)
	var side := (fposmod(index * GOLDEN_RATIO, 1.0) * 2.0 - 1.0) * spread
	var middle := _from.lerp(goal, 0.35) + Vector2(side, 0.0)
	# Slow at first, then drawn in.
	var weight := progress * progress * (1.6 - 0.6 * progress)
	return _from.lerp(middle, weight).lerp(middle.lerp(goal, weight), weight)
