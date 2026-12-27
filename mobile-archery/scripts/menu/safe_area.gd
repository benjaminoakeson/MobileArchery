class_name SafeArea
extends MarginContainer
## Keeps its content clear of notches, rounded corners and system bars.

## Space kept to the edges of the safe area.
@export_range(0, 200, 1, "suffix:px") var padding: int = 48


func _ready() -> void:
	get_viewport().size_changed.connect(_update_margins)
	_update_margins()


func _notification(what: int) -> void:
	# The safe area can change while the app is in the background.
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_update_margins()


func _update_margins() -> void:
	var before := Vector2.ZERO
	var after := Vector2.ZERO
	# On desktop the safe area belongs to the whole monitor, not to the window.
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		if window.x > 0.0 and window.y > 0.0:
			var safe := Rect2(DisplayServer.get_display_safe_area())
			var ui_scale := get_viewport_rect().size / window
			before = (safe.position * ui_scale).maxf(0.0)
			after = ((window - safe.end) * ui_scale).maxf(0.0)
	add_theme_constant_override(&"margin_left", padding + ceili(before.x))
	add_theme_constant_override(&"margin_top", padding + ceili(before.y))
	add_theme_constant_override(&"margin_right", padding + ceili(after.x))
	add_theme_constant_override(&"margin_bottom", padding + ceili(after.y))
