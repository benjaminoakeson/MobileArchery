class_name HiddenFromAbove
extends Node
## Hides things that are under a roof while the camera is above it. The renderer can't tell that nobody
## sees them, and would draw them anyway. Only what is drawn changes: arrows still hit them.

@export var things: Array[Node3D] = []
## Height of the roof, in world space.
@export_range(-100.0, 200.0, 0.5, "or_less", "or_greater", "suffix:m") var roof_height: float = 0.0

var _is_above: bool = false


func _ready() -> void:
	if things.is_empty():
		push_warning("%s has nothing to hide." % get_path())
		set_process(false)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var is_above := camera.global_position.y > roof_height
	if is_above == _is_above:
		return
	_is_above = is_above
	for thing in things:
		if is_instance_valid(thing):
			thing.visible = not is_above
