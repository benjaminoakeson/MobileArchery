class_name QuickMenu
extends MenuScreen
## Options during a round, fanned out around whatever opened them. The button leaves the round. Tapping
## anywhere else closes it.

## Closed without choosing anything.
signal dismissed

@export var fan: RadialFan
## Lies behind the options and covers the whole screen, so that nothing behind it can be tapped.
@export var backdrop: BaseButton


func _ready() -> void:
	super()
	if fan == null or backdrop == null:
		push_error("%s is missing parts." % get_path())
		return
	backdrop.pressed.connect(_on_backdrop_pressed)


## Opens around a point on the screen.
func open_at(point: Vector2) -> void:
	open()
	fan.spread(point)


func close() -> void:
	super()
	fan.gather()


func _on_backdrop_pressed() -> void:
	if _is_open:
		close()
		dismissed.emit()
