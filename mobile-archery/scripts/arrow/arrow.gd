class_name Arrow
extends Node3D
## One simulated arrow. Its origin is the tip and it points along -Z.

enum State { IDLE, FLYING, LANDING, LODGED }

## Holds the visible parts, so the arrow can spin without turning its own axes.
@export var model: Node3D
## The air trail behind the arrow. Leave empty for none.
@export var trail: ArrowTrail
## Distance from the tip to the back end.
@export_range(0.1, 2.0, 0.01, "suffix:m") var length: float = 0.71

## What it is made of. Without one it keeps the look it has.
var look: ArrowLook:
	set(value):
		if value == null or look == value:
			return
		look = value
		if model != null:
			look.apply_to(model)
var state := State.IDLE
var previous_point: Vector3
var current_point: Vector3
var velocity: Vector3
var curve_acceleration: Vector3
var spin: float
var glance_loss: float = 1.0
var steps_flown: int = 0
var recording := ShotRecording.new()
## How often it glanced off something.
var bounces: int = 0
## How far the curve moved it sideways up to the hit, compared to a straight shot. A glance ends the curve.
var bend: float = 0.0

## What ended the flight. Glances don't count.
var hit_surface: ArrowSurface
var hit_local_point: Vector3
var hit_data: SurfaceData
var hit_outcome: SurfaceData.Outcome
## Where the arrow touched the surface, in world space at that moment.
var hit_point: Vector3
## The way the surface faces there, and how fast the arrow was.
var hit_normal: Vector3
var hit_velocity: Vector3
## Straight distance from where the arrow was shot to the hit.
var hit_distance: float = 0.0

var _flight_time: float = 0.0
var _previous_direction: Vector3
var _current_direction: Vector3
var _previous_roll: float
var _current_roll: float
## After a glance: where it was, and which way the arrow pointed there. The tail still has to come
## around this corner while _is_turning.
var _corner: Vector3
var _corner_direction: Vector3
var _is_turning: bool = false


func _ready() -> void:
	if model == null:
		push_error("%s has no model, it will not spin." % get_path())


func launch(shot: ShotData) -> void:
	state = State.FLYING
	steps_flown = 0
	bounces = 0
	bend = 0.0
	hit_surface = null
	_flight_time = 0.0
	_is_turning = false
	velocity = shot.velocity
	curve_acceleration = shot.curve_acceleration
	spin = shot.spin
	glance_loss = shot.glance_loss
	previous_point = shot.origin
	current_point = shot.origin
	_previous_roll = 0.0
	_current_roll = 0.0
	_current_direction = velocity.normalized()
	_previous_direction = _current_direction
	recording.clear()
	recording.add(current_point, _current_direction, _current_roll)
	if trail != null:
		trail.begin(recording, spin, velocity.length())
	update_visual(1.0)
	_set_model_visible(true)


## Where an arrow is one step later. Flight and prediction share this, so they always agree.
static func get_next_point(
	point: Vector3, from_velocity: Vector3, acceleration: Vector3, step_delta: float
) -> Vector3:
	return point + from_velocity * step_delta + acceleration * (0.5 * step_delta * step_delta)


func advance(step_delta: float, gravity: Vector3) -> void:
	previous_point = current_point
	_previous_direction = _current_direction
	_previous_roll = _current_roll
	var acceleration := gravity + curve_acceleration
	current_point = get_next_point(current_point, velocity, acceleration, step_delta)
	velocity += acceleration * step_delta
	_current_roll += spin * step_delta
	_current_direction = _get_direction()
	steps_flown += 1
	_flight_time += step_delta
	recording.add(current_point, _current_direction, _current_roll)


## Bounces off a hard surface. The current step ends there, and the arrow flies on from the next one,
## without its spin and curve.
func glance(hit: ArrowHit) -> void:
	_measure_bend(hit)
	bounces += 1
	_corner = hit.turning_point
	_corner_direction = _current_direction
	_is_turning = true
	current_point = hit.turning_point
	velocity = hit.get_glance_velocity(glance_loss)
	curve_acceleration = Vector3.ZERO
	spin = 0.0
	recording.correct_last(current_point)
	recording.add_glance(hit.data)
	if trail != null:
		trail.add_corner(steps_flown, velocity.length())


## Ends the flight at a hit. The arrow travels to its lodged position during the current step.
func land(hit: ArrowHit) -> void:
	state = State.LANDING
	_measure_bend(hit)
	hit_surface = hit.surface
	hit_local_point = hit.local_point
	hit_data = hit.data
	hit_outcome = hit.outcome
	hit_normal = hit.normal
	hit_velocity = hit.velocity
	var depth := hit_data.get_lodge_depth(velocity.length())
	hit_point = hit_surface.global_transform * hit_local_point
	hit_distance = recording.get_point(0.0).distance_to(hit_point)
	current_point = hit_point + _current_direction * depth
	recording.correct_last(current_point)
	if trail != null:
		trail.set_impact(hit_point, hit_normal, velocity)


## Whether it is still on its way.
func is_moving() -> bool:
	return state == State.FLYING or state == State.LANDING


## The back end, in world space.
func get_tail() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, length)


## Whether the arrow hit a target, instead of the ground or something else.
func is_on_target() -> bool:
	return is_instance_valid(hit_surface) and hit_surface.target != null


## Fixes the arrow to what it hit, so it follows a moving surface.
func lodge() -> void:
	state = State.LODGED
	update_visual(1.0)
	if trail != null:
		trail.dissipate()
	reparent(hit_surface)


func reset() -> void:
	state = State.IDLE
	hit_surface = null
	# Only the model, so the trail of a miss can still fade.
	_set_model_visible(false)
	if trail != null:
		trail.dissipate()


## Draws the arrow between its last two simulated steps.
func update_visual(fraction: float) -> void:
	show_pose(
		previous_point.lerp(current_point, fraction),
		_previous_direction.lerp(_current_direction, fraction),
		lerpf(_previous_roll, _current_roll, fraction)
	)
	if trail != null:
		trail.show_at(steps_flown - 1 + fraction)


## Shows the trail as it was at a recorded step. It starts to fade at the last one.
func show_recorded_trail(step: float) -> void:
	if trail == null:
		return
	trail.show_at(step)
	if step >= recording.get_last_step():
		trail.dissipate()


func clear_trail() -> void:
	if trail != null:
		trail.clear()


## Places the visible arrow without touching its simulated state.
func show_pose(point: Vector3, direction: Vector3, roll: float) -> void:
	if direction.is_zero_approx():
		return
	var up := Vector3.UP if absf(direction.normalized().y) < 0.99 else Vector3.BACK
	global_transform = Transform3D(Basis.looking_at(direction, up), point)
	if model != null:
		model.rotation.z = roll


## Which way it points: along its flight, except right after a glance. Then the tail is still on the way
## to the corner, and the arrow swings around it instead of cutting through the surface.
func _get_direction() -> Vector3:
	if _is_turning:
		var tail_left := length - _corner.distance_to(current_point)
		if tail_left > 0.0:
			return (_corner - _corner_direction * tail_left).direction_to(current_point)
		_is_turning = false
	return velocity.normalized()


## Only the first hit counts, because there is no curve after it.
func _measure_bend(hit: ArrowHit) -> void:
	if bounces == 0:
		var time := _flight_time - hit.time_left
		bend = 0.5 * curve_acceleration.length() * time * time


func _set_model_visible(is_shown: bool) -> void:
	if model != null:
		model.visible = is_shown
