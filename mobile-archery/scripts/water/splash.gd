class_name Splash
extends Node3D
## Shows and plays an arrow falling into water. One is enough for all the water in a level. Runs on
## game time, so it slows and pauses with the arrows.

@export var clock: SimulationClock
@export var drops: CPUParticles3D
## A flat mesh with a material that takes the age of the ripples, from 0 to 1.
@export var ripples: MeshInstance3D
@export var sound: AudioStreamPlayer
@export_range(0.1, 5.0, 0.05, "suffix:s") var ripple_time: float = 1.5
## Lifts the ripples off the water, so that they don't flicker.
@export_range(0.0, 0.2, 0.005, "suffix:m") var ripple_height: float = 0.03

var _age: float = 0.0


func _ready() -> void:
	set_process(false)
	hide()
	if clock == null or drops == null or ripples == null:
		push_error("%s needs a clock, drops and ripples." % get_path())
		return
	clock.speed_changed.connect(_on_clock_changed)
	clock.paused_changed.connect(_on_clock_changed)
	_on_clock_changed(null)


func _process(delta: float) -> void:
	_age += clock.scale_delta(delta) / ripple_time
	if _age >= 1.0:
		hide()
		set_process(false)
		return
	_show_age()


## Splashes where an arrow touched the water.
func play(arrow: Arrow) -> void:
	if clock == null or drops == null or ripples == null:
		return
	global_position = arrow.hit_point + Vector3.UP * ripple_height
	_age = 0.0
	_show_age()
	show()
	drops.restart()
	if sound != null:
		sound.play()
	set_process(true)


func _show_age() -> void:
	ripples.set_instance_shader_parameter(&"age", _age)


func _on_clock_changed(_value: Variant) -> void:
	drops.speed_scale = 0.0 if clock.paused else clock.get_speed()
