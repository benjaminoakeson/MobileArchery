class_name CurrencyCollector
extends Node
## Catches currency in the air and flies it into a place on the screen, such as a bag.
## Visual only, and slows and pauses with the game. Without it, currency falls to the ground.

## A piece worth this much has arrived.
signal collected(value: int)

@export var clock: SimulationClock
@export var spray: CurrencySpray

@export_group("Flight")
@export_range(0.05, 3.0, 0.05, "suffix:s") var fly_time: float = 0.6
## Shortest time between one piece being caught and the next.
@export_range(0.0, 0.5, 0.01, "suffix:s") var stagger_time: float = 0.07
## How far above the goal the path aims before dropping in, as a fraction of the screen's height.
@export_range(0.0, 1.0, 0.01) var arc_height: float = 0.22
## Distance to the camera on arrival. Closer looks bigger.
@export_range(0.1, 10.0, 0.05, "suffix:m") var arrive_distance: float = 1.5
## Size on arrival, compared to the size before.
@export_range(0.05, 2.0, 0.05) var arrive_size: float = 0.6
@export_range(0.0, 5.0, 0.05, "suffix:turns/s") var turn_speed: float = 1.0

## Where the pieces fly to. They aren't caught while this is empty.
var goal: Control

var _flights: Array[Flight] = []
## Time until another piece may set off.
var _next_start: float = 0.0


class Flight:
	var item: CurrencyItem
	## Where it was caught.
	var start: Transform3D
	## Counts up from below 0 while it waits for its turn.
	var time: float
	var has_set_off: bool = false
	## Where it set off on the screen, and how far from the camera.
	var screen_start: Vector2
	var start_distance: float


func _ready() -> void:
	set_process(false)
	if clock == null or spray == null:
		push_error("%s needs a clock and a currency spray." % get_path())
		return
	spray.collectable.connect(_on_collectable)


func _process(delta: float) -> void:
	var time := clock.scale_delta(delta)
	_next_start = maxf(_next_start - time, 0.0)
	var camera := get_viewport().get_camera_3d()
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		flight.time += time
		if flight.time < fly_time and _move(flight, camera):
			continue
		_flights.remove_at(i)
		spray.put_back(flight.item)
		collected.emit(spray.get_value(flight.item))
	if _flights.is_empty() and _next_start <= 0.0:
		set_process(false)


## Returns false if the piece can't be shown on its way.
func _move(flight: Flight, camera: Camera3D) -> bool:
	if flight.time <= 0.0:
		return true
	if camera == null or not is_instance_valid(goal):
		return false
	# Follows a curve on the screen, because the goal can move on the way, and the camera can even jump.
	if not flight.has_set_off:
		if camera.is_position_behind(flight.start.origin):
			return false
		flight.has_set_off = true
		flight.screen_start = camera.unproject_position(flight.start.origin)
		flight.start_distance = -(camera.global_transform.affine_inverse() * flight.start.origin).z
	var from := flight.screen_start
	var to := goal.get_global_transform_with_canvas() * (goal.size * 0.5)
	var above := Vector2(to.x, minf(from.y, to.y) - arc_height * get_viewport().get_visible_rect().size.y)
	var progress := flight.time / fly_time
	# Slow at first, as if it hangs in the air.
	var weight := progress * progress * (2.0 - progress)
	var point := from.lerp(above, weight).lerp(above.lerp(to, weight), weight)
	var distance := lerpf(flight.start_distance, arrive_distance, weight)
	var turned := flight.start.basis.rotated(Vector3.UP, flight.time * turn_speed * TAU)
	flight.item.global_transform = Transform3D(turned, camera.project_position(point, distance))
	flight.item.set_model_size(spray.get_item_size(flight.item) * lerpf(1.0, arrive_size, weight))
	return true


func _on_collectable(item: CurrencyItem) -> void:
	if not is_instance_valid(goal):
		return
	spray.take_out(item)
	var flight := Flight.new()
	flight.item = item
	flight.start = item.get_global_transform_interpolated()
	item.pick_up()
	flight.time = -_next_start
	_flights.append(flight)
	_next_start += stagger_time
	set_process(true)
