class_name LightRays
extends Control
## Rays of light that slowly turn around the middle of this control.

@export_range(3, 40) var rays: int = 14
@export var color: Color = Color(1.0, 0.8, 0.22, 0.5)
@export_range(0.0, 3000.0, 1.0, "or_greater", "suffix:px") var length: float = 1100.0
@export_range(-1.0, 1.0, 0.01, "suffix:turns/s") var turn_speed: float = 0.05

var _corners: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _colors: PackedColorArray


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	# Fades out toward the ends.
	_colors = [color, Color(color, 0.0), Color(color, 0.0)]
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(delta: float) -> void:
	offset_transform_rotation = fposmod(offset_transform_rotation + turn_speed * TAU * delta, TAU)


func _draw() -> void:
	var middle := size * 0.5
	var width := TAU / rays * 0.5
	_corners[0] = middle
	for i in rays:
		_corners[1] = middle + Vector2.UP.rotated(i * width * 2.0) * length
		_corners[2] = middle + Vector2.UP.rotated((i * 2.0 + 1.0) * width) * length
		draw_polygon(_corners, _colors)


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
