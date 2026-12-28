class_name WalletDisplay
extends Control
## The player's bag of currency with how much is in it. Counts up as pieces drop in.

@export var count_label: Label
## Where pieces drop in.
@export var opening: Control

@export_group("Sounds")
@export var coin_sounds: RisingSoundPlayer
@export var gem_sound: AudioStreamPlayer
## A piece worth at least this much counts as a gem.
@export_range(1, 1000, 1, "or_greater") var gem_value: int = 10

@export_group("Look")
## How big the bag gets for a moment when something drops in.
@export_range(1.0, 2.0, 0.01) var punch_scale: float = 1.12
@export_range(1.0, 2.0, 0.01) var gem_punch_scale: float = 1.3
@export_range(0.05, 2.0, 0.05, "suffix:s") var punch_time: float = 0.3

var _shown: int = 0
## What it shows once everything has dropped in.
var _final: int = 0
## Size of the count as long as it fits.
var _font_size: int = 1
var _tween: Tween


func _ready() -> void:
	if count_label == null or opening == null or coin_sounds == null or gem_sound == null:
		push_error("%s is missing parts." % get_path())
		return
	offset_transform_enabled = true
	# Swells up from the ground it stands on.
	offset_transform_pivot_ratio = Vector2(0.5, 1.0)
	_font_size = count_label.get_theme_font_size(&"font_size")
	resized.connect(_fit_count)


## Shows an amount that will grow to the final one as pieces drop in.
func show_amount(amount: int, final_amount: int) -> void:
	_final = final_amount
	_set_shown(amount)


## A piece has dropped in.
func add(value: int) -> void:
	if _shown >= _final:
		return
	_set_shown(mini(_shown + value, _final))
	var is_gem := value >= gem_value
	if is_gem:
		gem_sound.play()
	else:
		coin_sounds.play_next()
	if _tween != null:
		_tween.kill()
	offset_transform_scale = Vector2.ONE * (gem_punch_scale if is_gem else punch_scale)
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"offset_transform_scale", Vector2.ONE, punch_time)


## Shows the final amount without waiting for the remaining pieces.
func finish() -> void:
	_set_shown(_final)


func _set_shown(amount: int) -> void:
	_shown = amount
	count_label.text = str(amount)
	_fit_count()


## Shrinks long numbers to stay on the bag.
func _fit_count() -> void:
	var font := count_label.get_theme_font(&"font")
	var outline := count_label.get_theme_constant(&"outline_size")
	var width := (
		font.get_string_size(count_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x + outline
	)
	# Not the size of the label itself, which grows with its text.
	var space := size.x * (count_label.anchor_right - count_label.anchor_left)
	var fitted := floori(_font_size * minf(1.0, space / width))
	count_label.add_theme_font_size_override(&"font_size", maxi(fitted, 1))
