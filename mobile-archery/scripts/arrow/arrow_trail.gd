class_name ArrowTrail
extends Node3D
## The air an arrow leaves behind: a clean streak on a straight shot, wisps that wind up and
## drift apart when the arrow spins. When a hit stops the arrow, the air keeps going and rolls along
## the shaft to the surface. Visual only.
## Everything is worked out from the arrow's ShotRecording and a moment in its flight, so the trail
## slows down and pauses with the game and looks the same again in a replay.
## The shader draws smooth paths only, so every glance starts a new leg with a mesh of its own.

## Points of the path sent to the shader. Must match PATH_POINTS there.
const PATH_POINTS := 32
## The shader moves the vertices, so the mesh's own bounds mean nothing.
const BOUNDS := AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)


## The trail from one glance to the next.
class Leg:
	var view: MeshInstance3D
	var material: ShaderMaterial
	## Flight time at both ends. The last leg goes on for as long as the arrow flies.
	var from_time: float = 0.0
	var to_time: float = INF


## Drawn once for every leg.
@export var mesh: Mesh
@export var material: ShaderMaterial
## After more glances than this makes room for, the trail cuts corners.
@export_range(1, 32) var max_legs: int = 8
## How long the air keeps moving after the arrow has passed.
@export_range(0.05, 3.0, 0.05, "suffix:s") var lifetime: float = 1.1
## Distance from the arrow's tip to where the trail starts.
@export_range(0.0, 2.0, 0.01, "suffix:m") var tail_offset: float = 0.66

@export_group("Swirl")
## An arrow spinning this fast stirs up the air fully. Less spin gives a weaker swirl.
@export_range(0.1, 30.0, 0.1, "suffix:turns/s") var full_swirl_spin: float = 8.0
## How fast the air turns behind the arrow, compared to the arrow. It turns the other way, which
## winds the wisps up tighter as they age.
@export_range(0.0, 10.0, 0.1) var air_spin: float = 1.0

@export_group("Woosh")
## An arrow that hits this fast sends the air on at full strength. Slower hits give a weaker woosh.
@export_range(1.0, 150.0, 0.5, "or_greater", "suffix:m/s") var full_woosh_speed: float = 45.0

## Game time for the fade after the flight. Real time is used without it.
var clock: SimulationClock

## Made when they are first needed, then reused. Only the first _leg_count are part of this trail.
var _legs: Array[Leg] = []
var _leg_count: int = 0
var _recording: ShotRecording
var _step_delta: float = 1.0 / 120.0
## Flight time at the front of the trail, and flight time now. They part once the arrow has stopped.
var _head_time: float = 0.0
var _time: float = 0.0
## From the arrow backwards: position, and the arrow's roll there in w.
var _path: PackedVector4Array = []


func _ready() -> void:
	set_process(false)
	hide()
	# The shader works in world space, and the arrow gets reparented when it lodges.
	top_level = true
	_path.resize(PATH_POINTS)
	if mesh == null or material == null:
		push_error("%s needs a mesh and a material." % get_path())
		return
	_legs.append(_create_leg())


func _process(delta: float) -> void:
	_time += delta if clock == null else clock.scale_delta(delta)
	_update_shape()


## Starts a new trail for a shot. The recording may still be growing.
func begin(recording: ShotRecording, spin: float, speed: float) -> void:
	clear()
	_leg_count = 0
	if _legs.is_empty():
		return
	_recording = recording
	if clock != null:
		_step_delta = clock.get_step_delta()
	_add_leg(0.0, spin, speed)


## Tells the trail that the arrow glanced off something at a step, and how it flies on: at this speed,
## without spin.
func add_corner(step: int, speed: float) -> void:
	if _leg_count == 0 or _leg_count >= max_legs or speed <= 0.0:
		return
	# The trail starts at the tail, which gets to the corner a little later than the tip.
	var corner_time := step * _step_delta + tail_offset / speed
	_legs[_leg_count - 1].to_time = corner_time
	_add_leg(corner_time, 0.0, speed)


## Tells the trail what stopped the arrow: the hit point, and the way the surface faces there.
func set_impact(point: Vector3, normal: Vector3, velocity: Vector3) -> void:
	if _leg_count == 0:
		return
	var leg_material := _legs[_leg_count - 1].material
	var last := _recording.get_last_step()
	var direction := _recording.get_direction(last)
	var front := _recording.get_point(last) - direction * tail_offset
	# The root keeps the woosh of slow hits visible.
	var woosh := sqrt(clampf(velocity.length() / full_woosh_speed, 0.0, 1.0))
	leg_material.set_shader_parameter(&"woosh", woosh)
	leg_material.set_shader_parameter(&"impact_distance", maxf((point - front).dot(direction), 0.0))
	leg_material.set_shader_parameter(&"impact_normal", normal if normal.dot(direction) < 0.0 else -normal)


## Shows the trail as it was at a moment in the flight, counted in simulation steps.
func show_at(step: float) -> void:
	set_process(false)
	_head_time = maxf(step, 0.0) * _step_delta
	_time = _head_time
	_update_shape()


## Lets the trail fade where it is, once the arrow has stopped.
func dissipate() -> void:
	if visible:
		set_process(true)


func clear() -> void:
	set_process(false)
	hide()


func _create_leg() -> Leg:
	var leg := Leg.new()
	# Every leg has its own path, so it can't share its material.
	leg.material = material.duplicate()
	leg.view = MeshInstance3D.new()
	leg.view.mesh = mesh
	leg.view.material_override = leg.material
	leg.view.custom_aabb = BOUNDS
	leg.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leg.view)
	return leg


func _add_leg(from_time: float, spin: float, speed: float) -> void:
	if _leg_count == _legs.size():
		_legs.append(_create_leg())
	var leg := _legs[_leg_count]
	_leg_count += 1
	leg.from_time = from_time
	leg.to_time = INF
	leg.view.hide()
	var swirl := clampf(absf(spin) / (full_swirl_spin * TAU), 0.0, 1.0)
	# From the shot itself, so every shot looks different but its replay looks the same.
	var shot_hash := hash(_recording.get_point(0.0) + _recording.get_direction(0.0) * speed)
	leg.material.set_shader_parameter(&"seed", (shot_hash % 1000) / 1000.0)
	# A straight shot has no direction to follow, so either way will do.
	var direction := signf(spin) if not is_zero_approx(spin) else (1.0 if shot_hash % 2 == 0 else -1.0)
	leg.material.set_shader_parameter(&"spin_direction", direction)
	leg.material.set_shader_parameter(&"swirl", swirl)
	leg.material.set_shader_parameter(&"air_spin", -spin * air_spin)
	leg.material.set_shader_parameter(&"arrow_speed", speed)
	leg.material.set_shader_parameter(&"lifetime", lifetime)
	leg.material.set_shader_parameter(&"woosh", 0.0)


func _update_shape() -> void:
	var is_seen := false
	for i in _leg_count:
		if _update_leg(_legs[i]):
			is_seen = true
	if is_seen:
		show()
	else:
		clear()


## Returns whether any of the leg can be seen right now.
func _update_leg(leg: Leg) -> bool:
	var head_time := minf(_head_time, leg.to_time)
	var tail_time := maxf(_time - lifetime, leg.from_time)
	var span := head_time - tail_time
	leg.view.visible = span > 0.0
	if span <= 0.0:
		return false
	for i in PATH_POINTS:
		var step := (head_time - span * i / (PATH_POINTS - 1)) / _step_delta
		var point := _recording.get_point(step) - _recording.get_direction(step) * tail_offset
		_path[i] = Vector4(point.x, point.y, point.z, _recording.get_roll(step))
	leg.material.set_shader_parameter(&"path", _path)
	leg.material.set_shader_parameter(&"head_time", head_time)
	leg.material.set_shader_parameter(&"span", span)
	leg.material.set_shader_parameter(&"now", _time)
	return true
