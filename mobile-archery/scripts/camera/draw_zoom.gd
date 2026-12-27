class_name DrawZoom
extends Node
## Zooms a camera in as the bow is drawn, and eases it back out afterwards.

@export var camera: Camera3D
## Field of view at full draw. The camera's own setting is used when not drawing.
@export_range(10.0, 120.0, 0.5, "suffix:°") var full_draw_fov: float = 40.0
## Higher values follow the draw more tightly.
@export_range(0.5, 30.0, 0.1) var sharpness: float = 10.0

## Draw strength from 0 to 1.
var strength: float = 0.0:
	set(value):
		strength = clampf(value, 0.0, 1.0)
		set_process(camera != null)

var _rest_fov: float


func _ready() -> void:
	set_process(false)
	if camera == null:
		push_error("%s needs a camera." % get_path())
		return
	_rest_fov = camera.fov


func _process(delta: float) -> void:
	var goal := lerpf(_rest_fov, full_draw_fov, strength)
	camera.fov = lerpf(camera.fov, goal, 1.0 - exp(-sharpness * delta))
	if absf(camera.fov - goal) < 0.01:
		camera.fov = goal
		set_process(false)
