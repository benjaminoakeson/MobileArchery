class_name PreviewCamera
extends Camera3D
## Shows a level from behind the player. Dragging a finger looks around within limits.
## Glides in from whatever view was active, and flies to the player's camera when play starts.
## Its position and direction in the scene are the resting view.

## The view has reached the camera it was handed over to, which is now active.
signal handed_over

enum Mode { OFF, GLIDE_IN, LOOK, FLY_OUT }

const NO_FINGER := -1

@export_group("Look")
## How far the view turns to either side.
@export_range(0.0, 180.0, 0.5, "radians_as_degrees") var max_yaw: float = deg_to_rad(35.0)
@export_range(0.0, 80.0, 0.5, "radians_as_degrees") var max_up: float = deg_to_rad(15.0)
@export_range(0.0, 80.0, 0.5, "radians_as_degrees") var max_down: float = deg_to_rad(15.0)
## At 1 the level moves along with the finger.
@export_range(0.1, 5.0, 0.05) var sensitivity: float = 1.0
## Higher values follow the finger more tightly.
@export_range(0.5, 40.0, 0.5) var look_sharpness: float = 14.0

@export_group("Movement")
## Time to fly to the player's camera.
@export_range(0.05, 5.0, 0.05, "suffix:s") var fly_time: float = 1.2
## Time to glide back to the preview.
@export_range(0.05, 5.0, 0.05, "suffix:s") var glide_time: float = 1.2

var _mode := Mode.OFF
var _finger: int = NO_FINGER
## Turn away from the resting view: x yaw, y pitch.
var _look: Vector2 = Vector2.ZERO
var _look_goal: Vector2 = Vector2.ZERO
var _rest_position: Vector3
var _rest_rotation: Vector3
var _rest_fov: float
var _goal_camera: Camera3D
var _start: Transform3D
var _start_fov: float
var _time: float = 0.0


func _ready() -> void:
	_rest_position = position
	_rest_rotation = rotation
	_rest_fov = fov
	# Move after the camera it flies to has moved for this frame.
	process_priority = 100
	_set_mode(Mode.OFF)


func _notification(what: int) -> void:
	# The release event can be lost when the app goes to the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finger = NO_FINGER


func _process(delta: float) -> void:
	_look = _look.lerp(_look_goal, 1.0 - exp(-look_sharpness * delta))
	_time += delta
	match _mode:
		Mode.GLIDE_IN:
			var weight := smoothstep(0.0, glide_time, _time)
			_blend_to(_get_look_view(), _rest_fov, weight)
			if weight >= 1.0:
				_set_mode(Mode.LOOK)
		Mode.LOOK:
			global_transform = _get_look_view()
		Mode.FLY_OUT:
			if not is_instance_valid(_goal_camera):
				_finish_hand_over()
				return
			var weight := smoothstep(0.0, fly_time, _time)
			_blend_to(_goal_camera.global_transform.orthonormalized(), _goal_camera.fov, weight)
			if weight >= 1.0:
				_goal_camera.make_current()
				_finish_hand_over()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == NO_FINGER:
			_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = NO_FINGER
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(event.relative)


## Takes over the view, gliding in from the camera that is active now unless it should cut.
func show_view(is_cut: bool = false) -> void:
	var from := get_viewport().get_camera_3d()
	_look = Vector2.ZERO
	_look_goal = Vector2.ZERO
	if is_cut or from == null:
		global_transform = _get_look_view()
		fov = _rest_fov
		_set_mode(Mode.LOOK)
	else:
		_start_move(from)
		_set_mode(Mode.GLIDE_IN)
	make_current()


## Flies to another camera and makes it the active one.
func hand_over(camera: Camera3D) -> void:
	if camera == null:
		push_error("%s has no camera to hand over to." % get_path())
		return
	_goal_camera = camera
	_start_move(self)
	_set_mode(Mode.FLY_OUT)


func _start_move(from: Camera3D) -> void:
	_start = from.global_transform.orthonormalized()
	_start_fov = from.fov
	keep_aspect = from.keep_aspect
	_time = 0.0


func _blend_to(view: Transform3D, view_fov: float, weight: float) -> void:
	global_transform = _start.interpolate_with(view, weight)
	fov = lerpf(_start_fov, view_fov, weight)


func _finish_hand_over() -> void:
	_goal_camera = null
	_set_mode(Mode.OFF)
	handed_over.emit()


func _set_mode(mode: Mode) -> void:
	_mode = mode
	set_process(mode != Mode.OFF)
	var can_look := mode == Mode.GLIDE_IN or mode == Mode.LOOK
	set_process_unhandled_input(can_look)
	if not can_look:
		_finger = NO_FINGER


func _drag(pixels: Vector2) -> void:
	# The camera's field of view covers either the width or the height of the screen.
	var screen := get_viewport().get_visible_rect().size
	var covered := screen.x if keep_aspect == KEEP_WIDTH else screen.y
	var turn := pixels * (deg_to_rad(_rest_fov) / maxf(covered, 1.0) * sensitivity)
	_look_goal.x = clampf(_look_goal.x + turn.x, -max_yaw, max_yaw)
	_look_goal.y = clampf(_look_goal.y + turn.y, -max_down, max_up)


func _get_look_view() -> Transform3D:
	var turned := Vector3(_rest_rotation.x + _look.y, _rest_rotation.y + _look.x, _rest_rotation.z)
	var view := Transform3D(Basis.from_euler(turned), _rest_position)
	var parent := get_parent_node_3d()
	return view if parent == null else parent.global_transform * view
