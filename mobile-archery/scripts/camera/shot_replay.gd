class_name ShotReplay
extends Camera3D
## Replays a shot from beside the target: looks back at the player for the release, follows the
## arrow in and slows down as it gets close. Runs on game time.
## Only poses the arrow that was shot, so it can't change the simulation or the score.

signal playing_changed(is_playing: bool)
## The replayed arrow leaves the bow.
signal arrow_released
## The replayed arrow reaches the hit.
signal arrow_landed(arrow: Arrow)
## The replayed arrow bounces off something hard, made of this.
signal arrow_glanced(arrow: Arrow, data: SurfaceData)
signal finished(was_stopped: bool)

@export var clock: SimulationClock

@export_group("View")
## Camera position from the target's center, facing it: x right, y up, z out in front.
@export var offset: Vector3 = Vector3(-1.35, 0.3, 2.1)
## Field of view while looking back at the player. It widens to the camera's own setting on approach.
@export_range(10.0, 120.0, 0.5, "suffix:°") var player_fov: float = 28.0
## The view starts widening when the arrow is this far from the hit.
@export_range(0.5, 50.0, 0.1, "or_greater", "suffix:m") var widen_distance: float = 7.0
## The view starts turning from the arrow to the target when the arrow is this far from the hit.
@export_range(0.1, 20.0, 0.1, "or_greater", "suffix:m") var target_look_distance: float = 2.5
## How far the view still leans toward the arrow at the hit.
@export_range(0.0, 1.0, 0.01) var look_toward_arrow: float = 0.35

@export_group("Playback")
## Pause on the player before the arrow leaves.
@export_range(0.0, 3.0, 0.05, "suffix:s") var release_pause: float = 0.35
## How fast the arrow is shown after release.
@export_range(0.5, 50.0, 0.1, "or_greater", "suffix:m/s") var release_speed: float = 8.0
## Long shots are shown faster than release_speed, to reach the slowdown within this time.
@export_range(0.1, 5.0, 0.1, "suffix:s") var max_approach_time: float = 1.2
## The arrow starts slowing down this far from the hit.
@export_range(0.5, 50.0, 0.1, "or_greater", "suffix:m") var slow_distance: float = 6.0
## How fast the arrow is shown as it hits.
@export_range(0.05, 10.0, 0.05, "suffix:m/s") var impact_speed: float = 0.9
## Pause on the hit before the replay ends.
@export_range(0.0, 5.0, 0.1, "suffix:s") var hold_time: float = 0.9

var _arrow: Arrow
var _lodged_transform: Transform3D
var _target_fov: float
## How far along the recorded flight the replay is.
var _distance: float = 0.0
var _pause_left: float = 0.0
## The next glance it gets to, counted from 0.
var _next_glance: int = 0


func _ready() -> void:
	# Move after the arrows have been drawn for this frame.
	process_priority = 100
	_target_fov = fov
	set_process(false)
	if clock == null:
		push_error("%s needs a clock." % get_path())


func _process(delta: float) -> void:
	if not _is_arrow_valid():
		_end(false)
		return
	var time := clock.scale_delta(delta)
	var length := _arrow.recording.get_length()
	if _pause_left > 0.0:
		_pause_left -= time
		if _pause_left <= 0.0:
			if _distance >= length:
				_end(false)
			else:
				arrow_released.emit()
		return
	_distance = minf(_distance + _get_shown_speed(length) * time, length)
	_show_moment()
	while (
		_next_glance < _arrow.recording.get_glance_count()
		and _arrow.recording.get_glance_distance(_next_glance) <= _distance
	):
		arrow_glanced.emit(_arrow, _arrow.recording.get_glance_data(_next_glance))
		_next_glance += 1
	if _distance >= length:
		_pause_left = maxf(hold_time, 0.001)
		arrow_landed.emit(_arrow)


## Starts replaying an arrow lodged in a target. Returns false if there is nothing to replay.
func play(arrow: Arrow) -> bool:
	_arrow = arrow
	if clock == null or not _is_arrow_valid() or not _arrow.is_on_target():
		_arrow = null
		return false
	_lodged_transform = arrow.transform
	_distance = 0.0
	_next_glance = 0
	_pause_left = maxf(release_pause, 0.001)
	_place_camera()
	_show_moment()
	make_current()
	set_process(true)
	playing_changed.emit(true)
	return true


## Breaks off the replay.
func stop() -> void:
	if is_processing():
		_end(true)


## How slowed down the replay is: 1 at the release, lower as the arrow nears the hit.
func get_time_scale() -> float:
	if not is_processing() or not _is_arrow_valid():
		return 1.0
	var length := _arrow.recording.get_length()
	return minf(_get_shown_speed(length) / _get_approach_speed(length), 1.0)


func _is_arrow_valid() -> bool:
	return (
		is_instance_valid(_arrow)
		and _arrow.state == Arrow.State.LODGED
		and is_instance_valid(_arrow.hit_surface)
	)


func _place_camera() -> void:
	var front := _arrow.hit_surface.get_front()
	if front.dot(_arrow.global_basis.z) < 0.0:
		# Hit from behind, so watch from that side.
		front = -front
	front.y = 0.0
	front = Vector3.BACK if front.is_zero_approx() else front.normalized()
	var right := Vector3.UP.cross(front)
	global_position = (
		_arrow.hit_surface.global_position
		+ right * offset.x + Vector3.UP * offset.y + front * offset.z
	)


## Fast after the release, easing down to impact_speed at the hit.
func _get_shown_speed(length: float) -> float:
	var weight := smoothstep(0.0, slow_distance, length - _distance)
	return lerpf(impact_speed, _get_approach_speed(length), weight)


func _get_approach_speed(length: float) -> float:
	return maxf(release_speed, (length - slow_distance) / max_approach_time)


func _show_moment() -> void:
	_arrow.recording.apply(_arrow, _distance)
	_arrow.show_recorded_trail(_arrow.recording.get_step_at(_distance))
	var distance_left := _arrow.recording.get_length() - _distance
	var lean := lerpf(look_toward_arrow, 1.0, smoothstep(0.0, target_look_distance, distance_left))
	var focus := _arrow.hit_surface.global_position.lerp(_arrow.global_position, lean)
	var direction := global_position.direction_to(focus)
	if absf(direction.y) < 0.99 and not direction.is_zero_approx():
		global_basis = Basis.looking_at(direction)
	var player_weight := smoothstep(target_look_distance, maxf(widen_distance, target_look_distance + 0.1), distance_left)
	fov = lerpf(_target_fov, player_fov, player_weight)


func _end(was_stopped: bool) -> void:
	if _is_arrow_valid():
		_arrow.recording.apply(_arrow, _arrow.recording.get_length())
		_arrow.transform = _lodged_transform
		if was_stopped:
			_arrow.clear_trail()
	_arrow = null
	set_process(false)
	playing_changed.emit(false)
	finished.emit(was_stopped)
