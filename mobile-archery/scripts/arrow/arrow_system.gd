class_name ArrowSystem
extends Node3D
## Launches arrows, simulates their flight on the simulation clock and resolves hits.
## How a flight ends depends on what is hit, see SurfaceData.
## Arrows are pooled; the oldest one is reused when all are taken.

signal arrow_fired(arrow: Arrow)
signal arrow_landed(arrow: Arrow)
signal arrow_missed(arrow: Arrow)
## An arrow fell into water. It is a miss as well, so arrow_missed follows right after.
signal arrow_sank(arrow: Arrow)
## An arrow broke on something hard, or dropped down because it was too slow to bounce off it. It is a
## miss as well, so arrow_missed follows right after.
signal arrow_broke(arrow: Arrow)
## An arrow bounced off something hard, made of this. It flies on.
signal arrow_glanced(arrow: Arrow, data: SurfaceData)
## All arrows were taken out of the level.
signal cleared

@export var clock: SimulationClock
@export var arrow_scene: PackedScene
@export_range(1, 64) var pool_size: int = 12
@export var gravity: Vector3 = Vector3(0.0, -9.8, 0.0)
## Arrows that leave this box are gone, which counts as a miss. Make it as large as the level. Without
## a size, arrows are only gone after max_flight_time.
@export var bounds: AABB = AABB()
## An arrow that is still flying after this long is a miss, wherever it is.
@export_range(0.5, 60.0, 0.1, "suffix:s") var max_flight_time: float = 20.0
## Predictions stop after this much flight time. They run every frame while aiming, so keep it short.
@export_range(0.1, 20.0, 0.1, "suffix:s") var max_predicted_time: float = 2.0

## What all arrows are made of. Leave empty for the look of the arrow scene.
var arrow_look: ArrowLook:
	set(value):
		arrow_look = value
		for arrow in _pool:
			if is_instance_valid(arrow):
				arrow.look = arrow_look

var _pool: Array[Arrow] = []
var _next: int = 0
## Flying and landing arrows, oldest first.
var _moving: Array[Arrow] = []
## Reused for every step.
var _hit := ArrowHit.new()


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
	cleared.emit()


## Works out where a shot would go without firing it, using the same steps and hit tests as a real
## arrow, glances included. Surfaces are taken as they are now, so a moving one can still move out of
## the way.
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
	while steps * step_delta < max_predicted_time:
		var next := Arrow.get_next_point(point, velocity, acceleration, step_delta)
		velocity += acceleration * step_delta
		steps += 1
		if _hit.find(point, next, velocity, acceleration, step_delta):
			if _hit.outcome != SurfaceData.Outcome.GLANCE:
				path.points.append(_hit.point)
				path.hit_surface = _hit.surface
				return
			next = _hit.turning_point
			velocity = _hit.get_glance_velocity(shot.glance_loss)
			acceleration = gravity
		path.points.append(next)
		if _is_outside(next):
			return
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
			var acceleration := gravity + arrow.curve_acceleration
			arrow.advance(step_delta, gravity)
			_resolve_hit(arrow, acceleration, step_delta)
			if arrow.state == Arrow.State.FLYING and _is_gone(arrow, step_delta):
				_miss(arrow)
		if arrow.is_moving():
			index += 1
		else:
			_moving.remove_at(index)
	if _moving.is_empty():
		set_process(false)


func _resolve_hit(arrow: Arrow, acceleration: Vector3, step_delta: float) -> void:
	if not _hit.find(
		arrow.previous_point, arrow.current_point, arrow.velocity, acceleration, step_delta
	):
		return
	if _hit.outcome == SurfaceData.Outcome.GLANCE:
		arrow.glance(_hit)
		arrow_glanced.emit(arrow, _hit.data)
	else:
		arrow.land(_hit)


func _is_gone(arrow: Arrow, step_delta: float) -> bool:
	return arrow.steps_flown * step_delta >= max_flight_time or _is_outside(arrow.current_point)


func _is_outside(point: Vector3) -> bool:
	return bounds.has_volume() and not bounds.has_point(point)


func _finish_landing(arrow: Arrow) -> void:
	if not is_instance_valid(arrow.hit_surface) or not arrow.hit_surface.is_inside_tree():
		_miss(arrow)
		return
	match arrow.hit_outcome:
		SurfaceData.Outcome.SINK:
			arrow.update_visual(1.0)
			arrow.hit_surface.struck.emit(arrow.hit_local_point)
			arrow_sank.emit(arrow)
			_miss(arrow)
			return
		SurfaceData.Outcome.BREAK, SurfaceData.Outcome.DROP:
			arrow.update_visual(1.0)
			arrow_broke.emit(arrow)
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
	arrow.look = arrow_look
	add_child(arrow)
	arrow.reset()
	return arrow
