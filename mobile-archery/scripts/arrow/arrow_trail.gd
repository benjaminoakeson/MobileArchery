class_name ArrowTrail
extends MeshInstance3D
## The air an arrow leaves behind: a clean streak on a straight shot, wisps that wind up and
## drift apart when the arrow spins. When a hit stops the arrow, the air keeps going and rolls along
## the shaft to the surface. Visual only.
## Everything is worked out from the arrow's ShotRecording and a moment in its flight, so the trail
## slows down and pauses with the game and looks the same again in a replay.

## Points of the path sent to the shader. Must match PATH_POINTS there.
const PATH_POINTS := 32
## The shader moves the vertices, so the mesh's own bounds mean nothing.
const BOUNDS := AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)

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

var _material: ShaderMaterial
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
	custom_aabb = BOUNDS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_path.resize(PATH_POINTS)
	var shared := material_override as ShaderMaterial
	if shared == null:
		push_error("%s needs a ShaderMaterial as its material override." % get_path())
		return
	# Every trail has its own path, so it can't share its material.
	_material = shared.duplicate()
	material_override = _material


func _process(delta: float) -> void:
	_time += delta if clock == null else clock.scale_delta(delta)
	_update_shape()


## Starts a new trail for a shot. The recording may still be growing.
func begin(recording: ShotRecording, spin: float, speed: float) -> void:
	clear()
	if _material == null:
		return
	_recording = recording
	if clock != null:
		_step_delta = clock.get_step_delta()
	var swirl := clampf(absf(spin) / (full_swirl_spin * TAU), 0.0, 1.0)
	# From the shot itself, so every shot looks different but its replay looks the same.
	var shot_hash := hash(recording.get_point(0.0) + recording.get_direction(0.0) * speed)
	_material.set_shader_parameter(&"seed", (shot_hash % 1000) / 1000.0)
	# A straight shot has no direction to follow, so either way will do.
	var direction := signf(spin) if not is_zero_approx(spin) else (1.0 if shot_hash % 2 == 0 else -1.0)
	_material.set_shader_parameter(&"spin_direction", direction)
	_material.set_shader_parameter(&"swirl", swirl)
	_material.set_shader_parameter(&"air_spin", -spin * air_spin)
	_material.set_shader_parameter(&"arrow_speed", speed)
	_material.set_shader_parameter(&"lifetime", lifetime)
	_material.set_shader_parameter(&"woosh", 0.0)


## Tells the trail what stopped the arrow: the hit point, and the way the surface faces there.
func set_impact(point: Vector3, normal: Vector3, velocity: Vector3) -> void:
	if _material == null or _recording == null:
		return
	var last := _recording.get_last_step()
	var direction := _recording.get_direction(last)
	var front := _recording.get_point(last) - direction * tail_offset
	# The root keeps the woosh of slow hits visible.
	var woosh := sqrt(clampf(velocity.length() / full_woosh_speed, 0.0, 1.0))
	_material.set_shader_parameter(&"woosh", woosh)
	_material.set_shader_parameter(&"impact_distance", maxf((point - front).dot(direction), 0.0))
	_material.set_shader_parameter(&"impact_normal", normal if normal.dot(direction) < 0.0 else -normal)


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


func _update_shape() -> void:
	if _recording == null:
		return
	var tail_time := maxf(_time - lifetime, 0.0)
	var span := _head_time - tail_time
	if span <= 0.0:
		clear()
		return
	for i in PATH_POINTS:
		var step := (_head_time - span * i / (PATH_POINTS - 1)) / _step_delta
		var point := _recording.get_point(step) - _recording.get_direction(step) * tail_offset
		_path[i] = Vector4(point.x, point.y, point.z, _recording.get_roll(step))
	_material.set_shader_parameter(&"path", _path)
	_material.set_shader_parameter(&"head_time", _head_time)
	_material.set_shader_parameter(&"span", span)
	_material.set_shader_parameter(&"now", _time)
	show()
