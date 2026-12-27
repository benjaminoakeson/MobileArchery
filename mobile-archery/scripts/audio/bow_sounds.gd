class_name BowSounds
extends Node
## The sounds of drawing and shooting the bow.

@export var engage: AudioStreamPlayer
@export var creak: DrawCreak
@export var max_draw: AudioStreamPlayer
@export var launch: AudioStreamPlayer
## After reaching max power, the draw has to drop below this before the max sound can play again.
@export_range(0.5, 0.99, 0.01) var max_draw_reset: float = 0.95

var _was_max_reached: bool = false


func _ready() -> void:
	if engage == null or creak == null or max_draw == null or launch == null:
		push_error("%s is missing sounds." % get_path())


func begin_draw() -> void:
	_was_max_reached = false
	if engage != null:
		engage.play()
	if creak != null:
		creak.begin()


func update_draw(strength: float) -> void:
	if creak != null:
		creak.set_strength(strength)
	if strength >= 1.0 and not _was_max_reached:
		_was_max_reached = true
		if max_draw != null:
			max_draw.play()
	elif strength < max_draw_reset:
		_was_max_reached = false


## Silences the draw, whether it was shot or cancelled.
func end_draw() -> void:
	if creak != null:
		creak.end()
	if max_draw != null:
		max_draw.stop()


func play_launch() -> void:
	if launch != null:
		launch.play()
