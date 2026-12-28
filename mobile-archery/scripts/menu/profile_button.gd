class_name ProfileButton
extends MarginContainer
## A button with the player's level, rank and XP on it. Grows with its content.

signal pressed

## Lies behind the content, which has to let touches through.
@export var button: Button
@export var level_label: Label
@export var rank_label: Label
@export var xp_bar: XpBar
## With %d for the level.
@export var level_text: String = "Level %d"


func _ready() -> void:
	if button == null or level_label == null or rank_label == null or xp_bar == null:
		push_error("%s is missing parts." % get_path())
		return
	button.pressed.connect(pressed.emit)


func show_progress(progress: LevelProgress) -> void:
	level_label.text = level_text % progress.level
	rank_label.text = progress.rank
	xp_bar.show_xp(progress.to_xp, progress.cost)
