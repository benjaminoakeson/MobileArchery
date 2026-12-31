class_name SteadyTurn
extends Node3D
## Keeps turning around its front axis (local Z), such as the wheel of a mill. How far it has turned only
## depends on the clock's steps, so arrows that hit an ArrowSurface below it get the same result every time.

@export var clock: SimulationClock
## Positive turns to the left as seen from its front.
@export_range(-360.0, 360.0, 0.5, "suffix:°/s") var speed: float = 16.0

var _start: Basis


func _enter_tree() -> void:
	if clock == null:
		return
	# Before anything is ready, so that in every step this turns before the ArrowSystem looks where it is.
	if not clock.stepped.is_connected(_on_clock_stepped):
		clock.stepped.connect(_on_clock_stepped)


func _ready() -> void:
	_start = basis
	if clock == null:
		push_error("%s needs a clock, it won't turn." % get_path())
		set_process(false)


func _exit_tree() -> void:
	if clock != null and clock.stepped.is_connected(_on_clock_stepped):
		clock.stepped.disconnect(_on_clock_stepped)


## Between the last two steps, like everything else that is drawn.
func _process(_delta: float) -> void:
	_turn_to(clock.step_count - 1.0 + clock.get_step_fraction())


func _on_clock_stepped(_step_delta: float) -> void:
	_turn_to(clock.step_count)


func _turn_to(steps: float) -> void:
	var angle := fposmod(steps * clock.get_step_delta() * speed, 360.0)
	basis = _start * Basis(Vector3.BACK, deg_to_rad(angle))
