class_name BowModel
extends Node3D
## The visible bow: flexes its limbs, pulls the string and carries the arrow on it.
## Visual only, it never affects a shot. The origin is where the arrow passes the grip,
## the arrow points along -Z and the string is pulled toward +Z.

enum Motion { NONE, SNAP, EASE }

## How far the string is pulled at full draw.
@export_range(0.05, 1.0, 0.01, "suffix:m") var draw_length: float = 0.5

@export_group("Release")
## Time the string takes to spring back after a shot.
@export_range(0.005, 0.5, 0.005, "suffix:s") var snap_time: float = 0.03
## How far the string swings after a full draw shot, as a fraction of the draw length.
@export_range(0.0, 0.3, 0.01) var vibration: float = 0.06
@export_range(1.0, 60.0, 0.5, "suffix:Hz") var vibration_frequency: float = 18.0
## Time the string keeps vibrating.
@export_range(0.05, 2.0, 0.05, "suffix:s") var vibration_time: float = 0.35
## Time the string takes to go back when a draw is cancelled.
@export_range(0.01, 1.0, 0.01, "suffix:s") var cancel_time: float = 0.15

@export_group("Parts")
@export var upper_limb: BowLimb
@export var lower_limb: BowLimb
## Cylinders of height 1, stretched from the cams to the nock.
@export var upper_string: Node3D
@export var lower_string: Node3D
## The point of the string that is pulled. Carries the arrow.
@export var nock: Node3D
@export var nocked_arrow: Arrow

@export_group("Cables")
## Like the strings, stretched from the cams to the cable slide. Leave all three empty for a bow without cams.
@export var upper_cable: Node3D
@export var lower_cable: Node3D
## Holds the cables out of the arrow's way.
@export var cable_slide: Node3D

## Game time for the release. Real time is used without it.
var clock: SimulationClock

var _has_cables: bool = false
var _draw: float = 0.0
var _rest_z: float = 0.0
var _motion := Motion.NONE
var _motion_start: float = 0.0
var _motion_time: float = 0.0


func _ready() -> void:
	set_process(false)
	if (
		upper_limb == null or lower_limb == null or upper_string == null
		or lower_string == null or nock == null or nocked_arrow == null
		or not upper_limb.is_valid() or not lower_limb.is_valid()
	):
		push_error("%s is missing parts." % get_path())
		return
	_has_cables = upper_cable != null and lower_cable != null and cable_slide != null
	_rest_z = upper_limb.get_rest_string_z()
	set_draw(0.0)


func _process(delta: float) -> void:
	_motion_time += delta if clock == null else clock.scale_delta(delta)
	match _motion:
		Motion.SNAP:
			_process_snap()
		Motion.EASE:
			var weight := smoothstep(0.0, cancel_time, _motion_time)
			_pose(lerpf(_motion_start, 0.0, weight))
			if weight >= 1.0:
				set_draw(0.0)


## Holds the string at a draw strength from 0 to 1.
func set_draw(strength: float) -> void:
	_motion = Motion.NONE
	set_process(false)
	_pose(clampf(strength, 0.0, 1.0))


## Lets the string go for a shot.
func release() -> void:
	_start_motion(Motion.SNAP)


## Eases the string back without shooting.
func relax() -> void:
	_start_motion(Motion.EASE)


func set_arrow_nocked(is_nocked: bool) -> void:
	nocked_arrow.visible = is_nocked


func set_arrow_look(look: ArrowLook) -> void:
	nocked_arrow.look = look


func _start_motion(motion: Motion) -> void:
	_motion = motion
	_motion_start = _draw
	_motion_time = 0.0
	set_process(true)


func _process_snap() -> void:
	if _motion_time < snap_time:
		_pose(_motion_start * (1.0 - _motion_time / snap_time))
		return
	var time := _motion_time - snap_time
	if time >= vibration_time:
		set_draw(0.0)
		return
	var fade := 1.0 - time / vibration_time
	var swing := sin(time * vibration_frequency * TAU) * fade * fade
	_pose(-_motion_start * vibration * swing)


func _pose(amount: float) -> void:
	_draw = amount
	# The limbs only ever bend back, while the string can also swing forward.
	upper_limb.bend(maxf(amount, 0.0))
	lower_limb.bend(maxf(amount, 0.0))
	nock.position = Vector3(0.0, 0.0, _rest_z + amount * draw_length)
	_stretch(upper_string, nock.position, upper_limb.get_string_point(nock.position))
	_stretch(lower_string, nock.position, lower_limb.get_string_point(nock.position))
	if not _has_cables:
		return
	_stretch(upper_cable, cable_slide.position, upper_limb.get_cable_point())
	_stretch(lower_cable, cable_slide.position, lower_limb.get_cable_point())


func _stretch(strand: Node3D, from: Vector3, to: Vector3) -> void:
	var span := to - from
	var back := Vector3.RIGHT.cross(span).normalized()
	strand.transform = Transform3D(Basis(span.cross(back).normalized(), span, back), from + span * 0.5)
