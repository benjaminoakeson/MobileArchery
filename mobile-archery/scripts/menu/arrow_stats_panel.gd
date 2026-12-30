class_name ArrowStatsPanel
extends Control
## Shows what the weight of a kind of arrows does, as bars to compare them by.

@export var title_label: Label
@export var weight_label: Label
@export var speed_bar: ProgressBar
@export var bounce_bar: ProgressBar
## With %d for the weight in grams.
@export var weight_text: String = "%d g"
## The bounce bar shows how much speed is left after the steepest glance off this.
@export var bounce_surface: SurfaceData

@export_group("Full Bars")
## What fills up a bar. Keep these just above the highest of all arrows.
@export_range(1.0, 3.0, 0.01, "suffix:x") var full_speed_factor: float = 1.2
@export_range(0.1, 1.0, 0.01) var full_speed_kept: float = 0.75


func _ready() -> void:
	if (
		title_label == null or weight_label == null or speed_bar == null or bounce_bar == null
		or bounce_surface == null
	):
		push_error("%s is missing parts." % get_path())
		return
	speed_bar.max_value = full_speed_factor
	bounce_bar.max_value = full_speed_kept


func show_arrows(arrows: ArrowItem) -> void:
	visible = arrows != null and arrows.stats != null
	if not visible:
		return
	title_label.text = arrows.title
	weight_label.text = weight_text % roundi(arrows.stats.weight)
	speed_bar.value = arrows.stats.get_speed_factor()
	bounce_bar.value = bounce_surface.get_glance_speed_kept(1.0, arrows.stats.get_glance_loss())
