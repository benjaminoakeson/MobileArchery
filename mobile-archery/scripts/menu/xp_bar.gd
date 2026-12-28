class_name XpBar
extends ProgressBar
## Shows how far the player is within a level.

@export var label: Label

@export_group("Texts")
## With %d for the XP earned in this level, and for what the level takes.
@export var xp_text: String = "%d / %d XP"
@export var max_level_text: String = "Max level"


func _ready() -> void:
	if label == null:
		push_error("%s needs a label." % get_path())


## A cost of 0 means that there is no next level.
func show_xp(level_xp: float, cost: int) -> void:
	var has_next := cost > 0
	max_value = cost if has_next else 1
	value = level_xp if has_next else 1.0
	label.text = xp_text % [roundi(level_xp), cost] if has_next else max_level_text


## Where the bar is filled up to at some XP, on the screen.
func get_point(level_xp: float, cost: int) -> Vector2:
	var part := clampf(level_xp / cost, 0.0, 1.0) if cost > 0 else 1.0
	return get_global_transform_with_canvas() * (size * Vector2(part, 0.5))
