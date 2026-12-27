class_name DrawOverlay
extends Control
## Shows the bow draw: a circle around the deadzone, and a line to the pull colored by strength.

## Line color from no draw (left) to full draw (right).
@export var strength_colors: Gradient
@export_range(1.0, 40.0, 0.5, "suffix:px") var line_width: float = 12.0

@export_group("Deadzone")
@export var deadzone_color: Color = Color.WHITE
@export_range(1.0, 20.0, 0.5, "suffix:px") var deadzone_width: float = 4.0

var _anchor: Vector2
var _handle: Vector2
var _deadzone_radius: float
var _strength: float


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if strength_colors == null:
		push_warning("%s has no strength colors, using white." % get_path())
		strength_colors = Gradient.new()
		strength_colors.colors = [Color.WHITE]
		strength_colors.offsets = [0.0]
	hide()


func begin_draw(anchor: Vector2, deadzone_radius: float) -> void:
	_anchor = anchor
	_handle = anchor
	_deadzone_radius = deadzone_radius
	_strength = 0.0
	show()
	queue_redraw()


func update_draw(handle: Vector2, strength: float, _curve: float) -> void:
	_handle = handle
	_strength = strength
	queue_redraw()


func end_draw() -> void:
	hide()


func _draw() -> void:
	draw_circle(_anchor, _deadzone_radius, deadzone_color, false, deadzone_width, true)
	if _anchor.distance_to(_handle) > _deadzone_radius:
		var start := _anchor + _anchor.direction_to(_handle) * _deadzone_radius
		var color := strength_colors.sample(_strength)
		draw_line(start, _handle, color, line_width, true)
		draw_circle(_handle, line_width * 0.5, color, true, -1.0, true)
