class_name ShotCamera
extends Camera3D
## Takes over the view when an arrow is fired: chases it, zooms in where it lands, shows the
## replay if there is one, then glides back to the camera that was active before. Runs on game time, so it slows and pauses with it.

signal view_changed(is_active: bool)

enum Phase { IDLE, CHASE, CLOSE_UP, REPLAY, RETURN }

@export var clock: SimulationClock
@export var arrow_system: ArrowSystem
## Played after the close-up of a hit on a target. Leave empty for no replay.
@export var replay: ShotReplay

## Camera positions are relative to the arrow tip: x right, y up, z back along the shaft.
@export_group("Chase")
@export var chase_offset: Vector3 = Vector3(0.6, 0.35, 1.6)
## Widest view while chasing. A view that is already zoomed in further stays that way.
@export_range(10.0, 120.0, 0.5, "suffix:°") var chase_fov: float = 65.0

@export_group("Close-up")
@export var close_up_offset: Vector3 = Vector3(0.75, 0.4, 1.45)
@export_range(10.0, 120.0, 0.5, "suffix:°") var close_up_fov: float = 45.0
## Time spent on the arrow after it lands, including the zoom.
@export_range(0.0, 10.0, 0.1, "suffix:s") var close_up_time: float = 1.6

@export_group("Movement")
## Higher values follow the arrow more tightly.
@export_range(0.5, 30.0, 0.1) var move_sharpness: float = 6.0
@export_range(0.5, 30.0, 0.1) var turn_sharpness: float = 12.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var return_time: float = 0.5

var _phase := Phase.IDLE
var _arrow: Arrow
var _view_camera: Camera3D
var _phase_time: float = 0.0
var _start_fov: float
var _return_from: Transform3D
var _return_from_fov: float


func _ready() -> void:
	# Move after the arrows have been drawn for this frame.
	process_priority = 100
	set_process(false)
	if clock == null or arrow_system == null:
		push_error("%s needs a clock and an arrow system." % get_path())
		return
	arrow_system.arrow_fired.connect(_on_arrow_fired)
	arrow_system.arrow_landed.connect(_on_arrow_landed)
	arrow_system.arrow_missed.connect(_on_arrow_missed)
	if replay != null:
		replay.finished.connect(_on_replay_finished)


func _process(delta: float) -> void:
	var time := clock.scale_delta(delta)
	if time <= 0.0:
		return
	_phase_time += time
	if (_phase == Phase.CHASE or _phase == Phase.CLOSE_UP) and not is_instance_valid(_arrow):
		_start_return()
	match _phase:
		Phase.CHASE:
			_track_arrow(chase_offset, minf(chase_fov, _start_fov), time)
		Phase.CLOSE_UP:
			_track_arrow(close_up_offset, close_up_fov, time)
			if _phase_time >= close_up_time:
				_start_replay()
		Phase.RETURN:
			_glide_back()


## Whether it is showing a shot, from its release until the view is given back.
func is_active() -> bool:
	return _phase != Phase.IDLE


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


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


func _track_arrow(offset: Vector3, view_fov: float, time: float) -> void:
	var arrow_frame := _arrow.global_transform.orthonormalized()
	var move_weight := 1.0 - exp(-move_sharpness * time)
	global_position = global_position.lerp(arrow_frame * offset, move_weight)
	fov = lerpf(fov, view_fov, move_weight)

	var direction := global_position.direction_to(arrow_frame.origin)
	if direction.is_zero_approx() or absf(direction.y) > 0.99:
		return
	var turn_weight := 1.0 - exp(-turn_sharpness * time)
	global_basis = global_basis.orthonormalized().slerp(Basis.looking_at(direction), turn_weight)


func _start_replay() -> void:
	if replay != null and replay.play(_arrow):
		_set_phase(Phase.REPLAY)
	else:
		_start_return()


func _on_replay_finished(was_skipped: bool) -> void:
	if _phase != Phase.REPLAY:
		return
	if was_skipped:
		# Cut straight back, so the player can shoot again at once.
		_give_view_back()
		return
	global_transform = replay.global_transform
	fov = replay.fov
	make_current()
	_start_return()


func _start_return() -> void:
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
	if is_instance_valid(_view_camera):
		_view_camera.make_current()
	_arrow = null
	_finish()


func _finish() -> void:
	_view_camera = null
	_set_phase(Phase.IDLE)
	set_process(false)
	view_changed.emit(false)
