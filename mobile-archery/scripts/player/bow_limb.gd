class_name BowLimb
extends Node
## One end of a bow: a limb that flexes. On a compound bow it carries a cam that turns as the string unwinds,
## on any other bow just the point where the string is tied.
## Positions are in the space of the bow model, with the string in its YZ plane.

@export var blades: MeshInstance3D
## A bow without cams has an empty node here, where the string leaves the limb.
@export var cam: Node3D
## Shape of the blades at full draw.
@export var drawn_shape: StringName = &"Drawn"
## How far the limb carries the cam from rest to full draw. Has to match the drawn shape.
@export var cam_travel: Vector3
## How far the cam turns from rest to full draw.
@export_range(-360.0, 360.0, 1.0, "radians_as_degrees") var cam_turn: float = 0.0
## Distance from the axle at which the string runs over the cam. 0 without a cam.
@export_range(0.0, 0.2, 0.001, "suffix:m") var string_radius: float = 0.056
## Where the cables leave the cam, from the axle.
@export var cable_offset: Vector3

var _shape: int = -1
var _rest_position: Vector3
var _rest_angle: float


func _ready() -> void:
	if not is_valid():
		return
	_shape = blades.find_blend_shape_by_name(drawn_shape)
	if _shape < 0:
		push_error("%s has no shape %s, the limb will not flex." % [get_path(), drawn_shape])
	_rest_position = cam.position
	_rest_angle = cam.rotation.x


func is_valid() -> bool:
	return blades != null and cam != null


## Flexes the limb: 0 is at rest, 1 is full draw.
func bend(amount: float) -> void:
	if _shape >= 0:
		blades.set_blend_shape_value(_shape, amount)
	cam.position = _rest_position + cam_travel * amount
	cam.rotation.x = _rest_angle + cam_turn * amount


## Where the string sits in front of the archer at rest, running straight from cam to cam.
func get_rest_string_z() -> float:
	return _rest_position.z + string_radius


## Where a string pulled to this point leaves the edge of the cam.
func get_string_point(nock: Vector3) -> Vector3:
	var to_nock := nock - cam.position
	to_nock.x = 0.0
	var distance := to_nock.length()
	if distance <= string_radius:
		return cam.position
	var direction := to_nock / distance
	var along := string_radius / distance
	var across := sqrt(1.0 - along * along) * signf(cam.position.y)
	# The string runs over the side facing the archer, on both the upper and the lower cam.
	var side := Vector3(0.0, direction.z, -direction.y)
	return cam.position + (direction * along + side * across) * string_radius


func get_cable_point() -> Vector3:
	return cam.position + cable_offset
