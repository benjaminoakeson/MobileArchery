class_name BowStatsPanel
extends Control
## Shows how a bow shoots, as bars to compare bows by.

@export var title_label: Label
@export var power_bar: ProgressBar
@export var draw_bar: ProgressBar
@export var curve_bar: ProgressBar

@export_group("Full Bars")
## What fills up a bar. Keep these just above the highest of all bows.
@export_range(1.0, 150.0, 0.5, "or_greater", "suffix:m/s") var full_speed: float = 75.0
@export_range(0.1, 0.8, 0.005) var full_draw_screen_fraction: float = 0.36
@export_range(0.1, 10.0, 0.05, "or_greater", "suffix:m") var full_curve: float = 3.5


func _ready() -> void:
	if title_label == null or power_bar == null or draw_bar == null or curve_bar == null:
		push_error("%s is missing parts." % get_path())
		return
	power_bar.max_value = full_speed
	draw_bar.max_value = full_draw_screen_fraction
	curve_bar.max_value = full_curve


func show_bow(bow: BowItem) -> void:
	visible = bow != null and bow.stats != null
	if not visible:
		return
	title_label.text = bow.title
	power_bar.value = bow.stats.max_speed
	draw_bar.value = bow.stats.full_draw_screen_fraction
	curve_bar.value = bow.stats.max_curve
