class_name ShotCamera
extends Camera3D
## Takes over the view when an arrow is fired: chases it for as long as it flies, zooms in where it ends,
## shows the replay if there is one, then glides back to the camera that was active before. A tap hurries the
## flight or the view of where it ended along: the game only runs faster until that part is over. A tap during
## the replay leaves out the rest of it and cuts straight to what comes next.
## Runs on game time, so it slows and pauses with it.

signal view_changed(is_active: bool)
## A flight is taking long enough to tell the player that a tap hurries it along.
signal skip_offered(is_offered: bool)

enum Phase { IDLE, CHASE, CLOSE_UP, LINGER, REPLAY, RETURN }

@export var clock: SimulationClock
@export var arrow_system: ArrowSystem
## Played after the close-up of a hit on a target. Leave empty for no replay.
@export var replay: ShotReplay

## Camera positions are relative to the arrow tip: x right, y up, z back along the shaft.
@export_group("Chase")
@export var chase_offset: Vector3 = Vector3(0.6, 0.35, 1.6)
## Widest view while chasing. A view that is already zoomed in further stays that way.
@export_range(10.0, 120.0, 0.5, "suffix:°") var chase_fov: float = 65.0

@export_group("Skipping")
## How many times faster the flight or the view of where it ended runs after a tap.
@export_range(1.0, 20.0, 0.5, "suffix:x") var skip_speed: float = 6.0
## Time to speed up after a tap, and to slow down again once the part is over. In real time.
@export_range(0.0, 1.0, 0.01, "suffix:s") var skip_ease_time: float = 0.15
## Tapping always works, but short flights are over before a hint could be read.
@export_range(0.0, 10.0, 0.1, "suffix:s") var skip_hint_delay: float = 1.0

@export_group("Close-up")
@export var close_up_offset: Vector3 = Vector3(0.75, 0.4, 1.45)
@export_range(10.0, 120.0, 0.5, "suffix:°") var close_up_fov: float = 45.0
## Time spent on the arrow after it lands, including the zoom.
@export_range(0.0, 10.0, 0.1, "suffix:s") var close_up_time: float = 1.6
## Time spent on the splash after an arrow falls into water.
@export_range(0.0, 10.0, 0.1, "suffix:s") var splash_time: float = 0.8
## Time spent on the pieces after an arrow breaks.
@export_range(0.0, 10.0, 0.1, "suffix:s") var break_time: float = 1.4

@export_group("Movement")
## Higher values follow the arrow more tightly.
@export_range(0.5, 30.0, 0.1) var move_sharpness: float = 6.0
@export_range(0.5, 30.0, 0.1) var turn_sharpness: float = 12.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var return_time: float = 0.5
## The view never goes through these, such as the ground and rocks. It moves closer to the arrow
## instead. Leave out thin things like trunks, or it would jump every time one passes by.
@export var solids: Array[ArrowSurface] = []
## How far the view stays away from them.
@export_range(0.0, 2.0, 0.05, "suffix:m") var solid_distance: float = 0.3

## Whether it goes back to the camera that was active before. Otherwise it stays where the shot ended, for
## another camera to take over.
var returns_view: bool = true

var _phase := Phase.IDLE
var _arrow: Arrow
var _view_camera: Camera3D
var _phase_time: float = 0.0
## How long to stay where an arrow broke or sank, and from where.
var _linger_time: float = 0.0
var _linger_offset: Vector3
var _linger_fov: float
var _is_skip_offered: bool = false
## The player has hurried this phase along.
var _is_skipping: bool = false
var _start_fov: float
var _return_from: Transform3D
var _return_from_fov: float


func _ready() -> void:
	# Move after the arrows have been drawn for this frame.
	process_priority = 100
	set_process(false)
	set_process_unhandled_input(false)
	if clock == null or arrow_system == null:
		push_error("%s needs a clock and an arrow system." % get_path())
		return
	arrow_system.arrow_fired.connect(_on_arrow_fired)
	arrow_system.arrow_landed.connect(_on_arrow_landed)
	arrow_system.arrow_missed.connect(_on_arrow_missed)
	arrow_system.arrow_sank.connect(_on_arrow_sank)
	arrow_system.arrow_broke.connect(_on_arrow_broke)
	if replay != null:
		replay.finished.connect(_on_replay_finished)


func _process(delta: float) -> void:
	var time := clock.scale_delta(delta)
	if time <= 0.0:
		return
	_ease_boost(delta)
	_phase_time += time
	var needs_arrow := _phase == Phase.CHASE or _phase == Phase.CLOSE_UP or _phase == Phase.LINGER
	if needs_arrow and not is_instance_valid(_arrow):
		_start_return()
	match _phase:
		Phase.CHASE:
			_track_arrow(chase_offset, minf(chase_fov, _start_fov), time)
			if not _is_skip_offered and _phase_time >= skip_hint_delay:
				_offer_skip(true)
		Phase.CLOSE_UP:
			_track_arrow(close_up_offset, close_up_fov, time)
			if _phase_time >= close_up_time and not _play_replay():
				_start_return()
		Phase.LINGER:
			# A sunk or broken arrow is hidden, but stays where it was.
			_track_arrow(_linger_offset, _linger_fov, time)
			if _phase_time >= _linger_time:
				_start_return()
		Phase.RETURN:
			_glide_back()


## Only listens while there is something to skip.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not clock.paused:
		get_viewport().set_input_as_handled()
		if _phase == Phase.REPLAY:
			# The shot is over and scored by now, so nothing depends on the rest of it.
			stop()
		else:
			_is_skipping = true


## Whether it is showing a shot, from its release until the view is given back.
func is_active() -> bool:
	return _phase != Phase.IDLE


## Breaks off showing a shot and gives the view back at once.
func stop() -> void:
	if _phase == Phase.REPLAY:
		# Gives the view back once the replay says it is finished.
		replay.stop()
	elif is_active():
		_give_view_back()


func _on_arrow_fired(arrow: Arrow) -> void:
	_arrow = arrow
	if _phase == Phase.IDLE:
		_view_camera = get_viewport().get_camera_3d()
		if _view_camera == null:
			return
		global_transform = _view_camera.global_transform.orthonormalized()
		fov = _view_camera.fov
		_start_fov = fov
		keep_aspect = _view_camera.keep_aspect
		make_current()
		set_process(true)
		view_changed.emit(true)
	_set_phase(Phase.CHASE)


func _on_arrow_landed(arrow: Arrow) -> void:
	if _phase == Phase.CHASE and arrow == _arrow:
		_set_phase(Phase.CLOSE_UP)


func _on_arrow_missed(arrow: Arrow) -> void:
	if _phase == Phase.CHASE and arrow == _arrow:
		_start_return()


func _on_arrow_sank(arrow: Arrow) -> void:
	if arrow == _arrow:
		_linger(splash_time, close_up_offset, close_up_fov)


## From further away than a close-up, to see where the pieces go.
func _on_arrow_broke(arrow: Arrow) -> void:
	if arrow == _arrow:
		_linger(break_time, chase_offset, chase_fov)


func _linger(time: float, offset: Vector3, view_fov: float) -> void:
	if _phase == Phase.CHASE:
		_linger_time = time
		_linger_offset = offset
		_linger_fov = view_fov
		_set_phase(Phase.LINGER)


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	_is_skipping = false
	if phase == Phase.REPLAY or phase == Phase.IDLE:
		# The view cuts to these, so there is no movement to slow down smoothly.
		clock.boost = 1.0
	set_process_unhandled_input(phase != Phase.RETURN and phase != Phase.IDLE)
	if _is_skip_offered:
		_offer_skip(false)


## Speeds the game up while a phase is hurried along, and back down after it.
func _ease_boost(delta: float) -> void:
	var goal := skip_speed if _is_skipping else 1.0
	clock.boost = move_toward(
		clock.boost, goal, (skip_speed - 1.0) * delta / maxf(skip_ease_time, 0.001)
	)


func _offer_skip(is_offered: bool) -> void:
	_is_skip_offered = is_offered
	skip_offered.emit(is_offered)


func _track_arrow(offset: Vector3, view_fov: float, time: float) -> void:
	var arrow_frame := _arrow.global_transform.orthonormalized()
	var move_weight := 1.0 - exp(-move_sharpness * time)
	global_position = global_position.lerp(arrow_frame * offset, move_weight)
	fov = lerpf(fov, view_fov, move_weight)
	_stay_clear()
	var direction := global_position.direction_to(_arrow.global_position)
	if direction.is_zero_approx() or absf(direction.y) > 0.99:
		return
	global_basis = global_basis.orthonormalized().slerp(
		Basis.looking_at(direction), 1.0 - exp(-turn_sharpness * time)
	)


## Moves in front of the first solid between the arrow and the view. The way starts at the arrow's tail,
## which is never inside of one.
func _stay_clear() -> void:
	var tail := _arrow.get_tail()
	var nearest := ArrowSurface.NO_HIT
	var normal := Vector3.ZERO
	for solid in solids:
		if not is_instance_valid(solid):
			continue
		var hit := solid.cast(tail, global_position)
		if hit < nearest:
			nearest = hit
			normal = solid.get_normal(solid.get_local_point(tail, global_position, hit))
	if nearest <= 1.0:
		global_position = tail.lerp(global_position, nearest) + normal * solid_distance


## Returns false if there is nothing to replay.
func _play_replay() -> bool:
	if replay == null or not replay.play(_arrow):
		return false
	_set_phase(Phase.REPLAY)
	return true


func _on_replay_finished(was_stopped: bool) -> void:
	if _phase != Phase.REPLAY:
		return
	if was_stopped:
		_give_view_back()
		return
	global_transform = replay.global_transform
	fov = replay.fov
	make_current()
	_start_return()


func _start_return() -> void:
	if not returns_view:
		_give_view_back()
		return
	_arrow = null
	_return_from = global_transform
	_return_from_fov = fov
	_set_phase(Phase.RETURN)


func _glide_back() -> void:
	if not is_instance_valid(_view_camera):
		_finish()
		return
	var weight := smoothstep(0.0, 1.0, _phase_time / return_time)
	global_transform = _return_from.interpolate_with(
		_view_camera.global_transform.orthonormalized(), weight
	)
	fov = lerpf(_return_from_fov, _view_camera.fov, weight)
	if weight >= 1.0:
		_give_view_back()


func _give_view_back() -> void:
	if not returns_view:
		# After a replay that was stopped it is still at the close-up, while the replay may look at the player.
		make_current()
	elif is_instance_valid(_view_camera):
		_view_camera.make_current()
	_arrow = null
	_finish()


func _finish() -> void:
	_view_camera = null
	_set_phase(Phase.IDLE)
	set_process(false)
	view_changed.emit(false)
