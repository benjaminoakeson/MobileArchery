class_name Crosshair
extends Control
## Shows where the bow points while it is drawn, which is always the middle of the screen. It says nothing
## about drop or where a curve goes, so it is a hint and not the point of impact.
## Visual only. The style is only the look, so that every crosshair aims equally well.

@export var style: CrosshairStyle

@export_group("Size")
## Radius when the bow isn't drawn yet, and at full draw.
@export_range(10.0, 1000.0, 1.0, "suffix:px") var open_radius: float = 230.0
@export_range(10.0, 1000.0, 1.0, "suffix:px") var tight_radius: float = 105.0
## Higher values follow the draw more tightly.
@export_range(0.5, 60.0, 0.5) var sharpness: float = 16.0

@export_group("Breathing")
## How much the radius grows and shrinks all the time. Makes its edge useless for measuring.
@export_range(0.0, 0.5, 0.005) var breath_size: float = 0.07
@export_range(0.2, 20.0, 0.1, "suffix:s") var breath_time: float = 2.8

@export_group("Spin")
## How far it leans at full spin.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_tilt: float = deg_to_rad(34.0)
## How much thicker the side it spins to gets at full spin.
@export_range(0.0, 1.0, 0.05) var max_weight: float = 0.7

@export_group("Fading")
@export_range(0.01, 1.0, 0.01, "suffix:s") var fade_in_time: float = 0.15
@export_range(0.01, 1.0, 0.01, "suffix:s") var fade_out_time: float = 0.12

## Where the draw is, and what is shown of it.
var _strength: float = 0.0
var _curve: float = 0.0
var _shown_strength: float = 0.0
var _shown_curve: float = 0.0
var _is_drawing: bool = false
var _alpha: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	hide()
	if style == null:
		push_warning("%s has no style, using the default." % get_path())
		style = CrosshairStyle.new()


func _process(delta: float) -> void:
	_time += delta
	var follow := 1.0 - exp(-sharpness * delta)
	_shown_strength = lerpf(_shown_strength, _strength, follow)
	_shown_curve = lerpf(_shown_curve, _curve, follow)
	var fade_time := fade_in_time if _is_drawing else fade_out_time
	_alpha = move_toward(_alpha, 1.0 if _is_drawing else 0.0, delta / fade_time)
	if _alpha <= 0.0 and not _is_drawing:
		set_process(false)
		hide()
		return
	queue_redraw()


func _draw() -> void:
	style.draw(
		self, size * 0.5, get_radius(), _shown_curve * max_tilt, _shown_curve * max_weight, _alpha
	)


func begin_draw() -> void:
	_is_drawing = true
	_strength = 0.0
	_curve = 0.0
	if _alpha <= 0.0:
		_shown_strength = 0.0
		_shown_curve = 0.0
	set_process(true)
	show()


## Strength goes from 0 to 1, and curve from -1 (left) to 1 (right).
func update_draw(strength: float, curve: float) -> void:
	_strength = strength
	_curve = curve


func end_draw() -> void:
	_is_drawing = false


func get_radius() -> float:
	# Two waves that never line up, so there is no rhythm to wait for.
	var phase := _time / breath_time * TAU
	var breath := (sin(phase) + 0.6 * sin(phase * 1.618)) / 1.6
	return lerpf(open_radius, tight_radius, _shown_strength) * (1.0 + breath * breath_size)
