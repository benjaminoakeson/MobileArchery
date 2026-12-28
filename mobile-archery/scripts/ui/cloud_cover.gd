class_name CloudCover
extends ColorRect
## Clouds that close over the live view from both sides and open again, to hide a change of place.
## Needs a material with the cloud_cover shader.

## Nothing can be seen anymore. This is the time to change what is behind the clouds.
signal covered
## The clouds are gone.
signal opened

enum State { OPEN, CLOSING, COVERED, OPENING }

const AMOUNT := &"amount"

@export_range(0.05, 3.0, 0.05, "suffix:s") var close_time: float = 0.6
@export_range(0.05, 3.0, 0.05, "suffix:s") var open_time: float = 0.75
## Shortest time to stay closed.
@export_range(0.0, 3.0, 0.05, "suffix:s") var hold_time: float = 0.25
## Also stays closed until this many frames of the new view have been drawn. The first ones can take
## longer, which would make the clouds stutter.
@export_range(1, 30) var hold_frames: int = 4

var _state := State.OPEN
## From 0 for no clouds to 1 for nothing but clouds.
var _amount: float = 0.0
var _held_time: float = 0.0
var _held_frames: int = 0


func _ready() -> void:
	# Never blocks what is in front of the clouds or behind them.
	mouse_filter = MOUSE_FILTER_IGNORE
	if not material is ShaderMaterial:
		push_error("%s needs a material with the cloud_cover shader." % get_path())
	resized.connect(_update_size)
	_update_size()
	_set_state(State.OPEN)


func _process(delta: float) -> void:
	match _state:
		State.CLOSING:
			_set_amount(_amount + delta / close_time)
			if _amount >= 1.0:
				_set_state(State.COVERED)
				covered.emit()
		State.COVERED:
			_held_time += delta
			_held_frames += 1
			if _held_time >= hold_time and _held_frames > hold_frames:
				_set_state(State.OPENING)
		State.OPENING:
			_set_amount(_amount - delta / open_time)
			if _amount <= 0.0:
				_set_state(State.OPEN)
				opened.emit()


## Closes the clouds, says so with covered, and opens them again by itself.
func cover() -> void:
	if _state != State.CLOSING:
		_set_state(State.CLOSING)


## Whether the change behind the clouds is still to come.
func is_closing() -> bool:
	return _state == State.CLOSING


func _set_state(state: State) -> void:
	_state = state
	_held_time = 0.0
	_held_frames = 0
	visible = state != State.OPEN
	set_process(visible)


func _set_amount(amount: float) -> void:
	_amount = clampf(amount, 0.0, 1.0)
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(AMOUNT, smoothstep(0.0, 1.0, _amount))


func _update_size() -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(&"size", size)
