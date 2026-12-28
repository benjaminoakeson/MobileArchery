class_name ResultsCamera
extends Camera3D
## Swings back and forth in front of a target, always facing it, to show how the round went.
## Glides in from whatever view was active, or cuts if that is far away or something is in between.

@export var target: Target

@export_group("Swing")
## How far it swings to either side of the target's front. At 90 the target is seen edge on.
@export_range(0.0, 90.0, 0.5, "radians_as_degrees") var max_angle: float = deg_to_rad(75.0)
## Time from one side to the other and back.
@export_range(1.0, 60.0, 0.5, "suffix:s") var swing_time: float = 24.0

@export_group("View")
@export_range(0.5, 20.0, 0.05, "or_greater", "suffix:m") var distance: float = 2.7
## Height above the target's center.
@export_range(-5.0, 5.0, 0.05, "suffix:m") var height: float = 0.35
## Looks this far above the target's center, which moves the target down on the screen.
@export_range(-5.0, 5.0, 0.05, "suffix:m") var look_height: float = 0.1
## Time to glide in from the previous view.
@export_range(0.05, 5.0, 0.05, "suffix:s") var glide_time: float = 1.6
## Cuts instead of gliding from further away than this, such as after an arrow that left the level.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:m") var max_glide_distance: float = 20.0

var _start: Transform3D
var _start_fov: float
var _own_fov: float
var _time: float = 0.0


func _ready() -> void:
	_own_fov = fov
	set_process(false)
	if target == null:
		push_error("%s needs a target." % get_path())


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		stop()
		return
	_time += delta
	# The swing starts in the middle and is already under way while gliding in, so it never halts.
	var angle := sin(_time / swing_time * TAU) * max_angle
	var weight := smoothstep(0.0, glide_time, _time)
	global_transform = _start.interpolate_with(_get_view(angle), weight)
	fov = lerpf(_start_fov, _own_fov, weight)


## Takes over the view.
func show_view() -> void:
	if not is_instance_valid(target):
		return
	_time = 0.0
	var from := get_viewport().get_camera_3d()
	if from == null or not _can_glide_from(from.global_position):
		_start = _get_view(0.0)
		_start_fov = _own_fov
	else:
		_start = from.global_transform.orthonormalized()
		_start_fov = from.fov
		keep_aspect = from.keep_aspect
	global_transform = _start
	fov = _start_fov
	make_current()
	set_process(true)


## Stays where it is, for another camera to take over.
func stop() -> void:
	set_process(false)


## Whether a point is close enough, and nothing is in between, including the target itself.
func _can_glide_from(from: Vector3) -> bool:
	var goal := _get_view(0.0).origin
	if from.distance_to(goal) > max_glide_distance:
		return false
	if (from - target.global_position).dot(goal - target.global_position) <= 0.0:
		return false
	for surface in ArrowSurface.active:
		if surface.cast(from, goal) <= 1.0:
			return false
	return true


func _get_view(angle: float) -> Transform3D:
	var center := target.global_position
	var front := target.get_front()
	front.y = 0.0
	front = Vector3.BACK if front.is_zero_approx() else front.normalized()
	var point := center + front.rotated(Vector3.UP, angle) * distance + Vector3.UP * height
	return Transform3D(Basis.IDENTITY, point).looking_at(center + Vector3.UP * look_height)
