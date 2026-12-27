class_name ShotPreview
extends Control
## Shows where the current draw would send the arrow: a faint line along its path, and a dot
## where it lands. The dot is hollow when the arrow wouldn't hit a target.

@export_group("Aim Dot")
@export var show_aim_dot: bool = true
@export var aim_dot_color: Color = Color.WHITE
@export_range(1.0, 30.0, 0.5, "suffix:px") var aim_dot_radius: float = 5.0
## Outline of the hollow dot.
@export_range(0.5, 10.0, 0.5, "suffix:px") var miss_dot_width: float = 2.0

@export_group("Path")
@export var show_path_line: bool = true
@export var path_color: Color = Color(1.0, 1.0, 1.0, 0.35)
@export_range(1.0, 20.0, 0.5, "suffix:px") var path_width: float = 4.0
## Points closer together than this on screen are skipped, so the far end of the line stays clean.
@export_range(1.0, 50.0, 0.5, "suffix:px") var path_point_spacing: float = 6.0

var _line: PackedVector2Array = []
var _dot: Vector2
var _is_dot_visible: bool = false
var _is_on_target: bool = false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


## Draws a predicted shot as seen by the camera. If it hits nothing there is no landing point, so
## the dot goes where the arrow passes miss_distance in front of the camera.
func show_shot(path: ShotPath, camera: Camera3D, miss_distance: float) -> void:
	if path.points.is_empty():
		hide()
		return
	_is_on_target = path.is_on_target()
	var dot_point := path.get_end()
	if not path.is_hit():
		var forward := -camera.global_basis.z.normalized()
		dot_point = path.get_plane_crossing(
			Plane(forward, camera.global_position + forward * miss_distance)
		)
	_is_dot_visible = not camera.is_position_behind(dot_point)
	if _is_dot_visible:
		_dot = camera.unproject_position(dot_point)
	if show_path_line:
		_project_line(path.points, camera)
	show()
	queue_redraw()


func _draw() -> void:
	if show_path_line and _line.size() >= 2:
		draw_polyline(_line, path_color, path_width, true)
	if show_aim_dot and _is_dot_visible:
		if _is_on_target:
			draw_circle(_dot, aim_dot_radius, aim_dot_color, true, -1.0, true)
		else:
			draw_circle(_dot, aim_dot_radius, aim_dot_color, false, miss_dot_width, true)


func _project_line(points: PackedVector3Array, camera: Camera3D) -> void:
	_line.clear()
	var last := points.size() - 1
	for i in points.size():
		if camera.is_position_behind(points[i]):
			continue
		var screen_point := camera.unproject_position(points[i])
		if _line.is_empty() or _line[-1].distance_to(screen_point) >= path_point_spacing:
			_line.append(screen_point)
		elif i == last and _line.size() >= 2:
			# Always end exactly on the last point.
			_line[-1] = screen_point
