class_name ArrowSystem
extends Node3D
## Launches arrows, simulates their flight on the simulation clock and resolves hits.
## Arrows are pooled; the oldest one is reused when all are taken.

signal arrow_fired(arrow: Arrow)
signal arrow_landed(arrow: Arrow)
signal arrow_missed(arrow: Arrow)

@export var clock: SimulationClock
@export var arrow_scene: PackedScene
@export_range(1, 64) var pool_size: int = 12
@export var gravity: Vector3 = Vector3(0.0, -9.8, 0.0)
## An arrow that hits nothing for this long is a miss.
@export_range(0.5, 20.0, 0.1, "suffix:s") var max_flight_time: float = 3.0

var _pool: Array[Arrow] = []
var _next: int = 0
## Flying and landing arrows, oldest first.
var _moving: Array[Arrow] = []
## How far along the step the last hit found by _find_hit() is, from 0 to 1.
var _hit_fraction: float = 0.0


func _ready() -> void:
	set_process(false)
	if clock == null or arrow_scene == null:
		push_error("%s needs a clock and an arrow scene." % get_path())
		return
	for i in pool_size:
		_pool.append(_create_arrow())
	clock.stepped.connect(_on_clock_stepped)


func _process(_delta: float) -> void:
	var fraction := clock.get_step_fraction()
	for arrow in _moving:
		arrow.update_visual(fraction)


func fire(shot: ShotData) -> void:
	if _pool.is_empty() or shot.velocity.is_zero_approx():
		return
	var arrow := _take_arrow()
	arrow.launch(shot)
	set_process(true)
	arrow_fired.emit(arrow)


## Takes every arrow out of the level, flying or lodged, without reporting misses.
func clear() -> void:
	_moving.clear()
	set_process(false)
	for arrow in _pool:
		# A lodged arrow is freed along with the surface it is stuck in.
		if not is_instance_valid(arrow):
			continue
		if arrow.get_parent() != self:
			arrow.reparent(self)
		arrow.reset()
		arrow.clear_trail()


## Works out where a shot would go without firing it, using the same steps and hit tests as a real
## arrow. Surfaces are taken as they are now, so a moving one can still move out of the way.
func predict(shot: ShotData, path: ShotPath) -> void:
	path.clear()
	if clock == null or shot.velocity.is_zero_approx():
		return
	var step_delta := clock.get_step_delta()
	var acceleration := gravity + shot.curve_acceleration
	var velocity := shot.velocity
	var point := shot.origin
	var steps := 0
	path.points.append(point)
	while steps * step_delta < max_flight_time:
		var next := Arrow.get_next_point(point, velocity, acceleration, step_delta)
		velocity += acceleration * step_delta
		steps += 1
		var hit := _find_hit(point, next)
		if hit != null:
			path.points.append(point.lerp(next, _hit_fraction))
			path.hit_surface = hit
			return
		path.points.append(next)
		point = next


func _on_clock_stepped(step_delta: float) -> void:
	for surface in ArrowSurface.active:
		surface.advance()
	var index := 0
	while index < _moving.size():
		var arrow := _moving[index]
		if arrow.state == Arrow.State.LANDING:
			_finish_landing(arrow)
		else:
			arrow.advance(step_delta, gravity)
			if not _resolve_hit(arrow) and arrow.steps_flown * step_delta >= max_flight_time:
				_miss(arrow)
		if arrow.state == Arrow.State.FLYING or arrow.state == Arrow.State.LANDING:
			index += 1
		else:
			_moving.remove_at(index)
	if _moving.is_empty():
		set_process(false)


func _resolve_hit(arrow: Arrow) -> bool:
	var hit := _find_hit(arrow.previous_point, arrow.current_point)
	if hit == null:
		return false
	arrow.land(hit, hit.get_local_point(arrow.previous_point, arrow.current_point, _hit_fraction))
	return true


## Finds the earliest hit along one step's path, and stores how far along it is in _hit_fraction.
func _find_hit(from: Vector3, to: Vector3) -> ArrowSurface:
	_hit_fraction = ArrowSurface.NO_HIT
	var hit: ArrowSurface = null
	for surface in ArrowSurface.active:
		var fraction := surface.cast(from, to)
		if fraction < _hit_fraction:
			_hit_fraction = fraction
			hit = surface
	return hit


func _finish_landing(arrow: Arrow) -> void:
	if not is_instance_valid(arrow.hit_surface) or not arrow.hit_surface.is_inside_tree():
		_miss(arrow)
		return
	arrow.lodge()
	arrow.hit_surface.struck.emit(arrow.hit_local_point)
	arrow_landed.emit(arrow)


func _miss(arrow: Arrow) -> void:
	arrow.reset()
	arrow_missed.emit(arrow)


func _take_arrow() -> Arrow:
	# A lodged arrow is freed along with the surface it is stuck in.
	if not is_instance_valid(_pool[_next]):
		_pool[_next] = _create_arrow()
	var arrow := _pool[_next]
	_next = (_next + 1) % _pool.size()
	_moving.erase(arrow)
	_moving.append(arrow)
	if arrow.get_parent() != self:
		arrow.reparent(self)
	return arrow


func _create_arrow() -> Arrow:
	var arrow: Arrow = arrow_scene.instantiate()
	if arrow.trail != null:
		arrow.trail.clock = clock
	add_child(arrow)
	arrow.reset()
	return arrow
