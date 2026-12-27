class_name CurrencyItem
extends RigidBody3D
## A piece of currency that can be thrown and bumps into the ground, targets and other pieces.
## Visual only: physics never affects arrows or the score. Outside of a throw it is taken out of
## the physics world, and it falls asleep once it lies still.

@export var model: Node3D
## The visible mesh, for changing its material.
@export var mesh: MeshInstance3D
## A simple shape around the model. Never the model itself, to keep collisions cheap.
@export var collider: CollisionShape3D
## How fast it tumbles compared to other pieces.
@export_range(0.0, 5.0, 0.05) var spin_scale: float = 1.0

## Which of its spray's currencies it is.
var kind: int = 0

var _delay: float = 0.0
var _velocity: Vector3
var _spin: Vector3
var _fall_scale: float = 1.0
## Game speed that the current movement is matched to.
var _speed: float = 1.0
## Time since it was thrown, and how long it has been lying still.
var _thrown_time: float = 0.0
var _still_time: float = 0.0
var _has_landed: bool = false


func _ready() -> void:
	if model == null or mesh == null or collider == null:
		push_error("%s is missing parts." % get_path())
	put_away()


func set_material(material: Material) -> void:
	if mesh != null:
		mesh.material_override = material


## 1 is the size of the model. Bodies can't be scaled themselves, so this scales their parts.
func set_size(size: float) -> void:
	collider.scale = Vector3.ONE * size
	set_model_size(size)


## Changes only how big it looks, for shrinking away.
func set_model_size(size: float) -> void:
	model.scale = Vector3.ONE * maxf(size, 0.001)


## Gets ready to be thrown from a point after a delay, tumbling end over end. Spin is in radians per
## second around its axis, and the turn is how far around that axis it starts.
func throw(
	from: Vector3, velocity: Vector3, spin: Vector3, turn: float, fall_scale: float, delay: float
) -> void:
	_velocity = velocity
	_spin = spin * spin_scale
	_fall_scale = fall_scale
	_delay = maxf(delay, 0.001)
	_thrown_time = 0.0
	_still_time = 0.0
	_has_landed = false
	var axis := Vector3.RIGHT if spin.is_zero_approx() else spin.normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.99 else Vector3.BACK).normalized()
	var start := Basis(axis, side.cross(axis), side)
	global_transform = Transform3D(start.rotated(axis, turn), from)


## Counts down to the throw. Returns whether it is still waiting.
func wait(time: float, speed: float) -> bool:
	if _delay <= 0.0:
		return false
	_delay -= time
	if _delay > 0.0:
		return true
	process_mode = PROCESS_MODE_INHERIT
	freeze = false
	_speed = 1.0
	linear_velocity = _velocity
	angular_velocity = _spin
	gravity_scale = _fall_scale
	match_speed(speed)
	reset_physics_interpolation()
	show()
	return false


## Checks whether it has come to rest after a throw. It counts as still below a speed, and as landed
## once it stays still for the rest time or the longest time is over. Returns true only once.
func check_landed(time: float, still_speed: float, rest_time: float, longest_time: float) -> bool:
	if _has_landed or freeze:
		return false
	_thrown_time += time
	var is_still := sleeping or linear_velocity.length() < still_speed * _speed
	_still_time = _still_time + time if is_still else 0.0
	_has_landed = _still_time >= rest_time or _thrown_time >= longest_time
	return _has_landed


func has_landed() -> bool:
	return _has_landed


## Takes it out of the physics world but keeps it visible, to be moved by something else.
func pick_up() -> void:
	process_mode = PROCESS_MODE_DISABLED
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


## Slows down, speeds up or stops the movement along with the game. The physics engine itself always
## runs at normal speed.
func match_speed(speed: float) -> void:
	if _delay > 0.0 or process_mode == PROCESS_MODE_DISABLED:
		return
	# While stopped, _speed is still the speed from before, so it may match without moving again.
	if not freeze and is_equal_approx(speed, _speed):
		return
	if not freeze:
		_velocity = linear_velocity / _speed
		_spin = angular_velocity / _speed
	freeze = speed <= 0.0
	if freeze:
		return
	_speed = speed
	gravity_scale = _fall_scale * speed * speed
	linear_velocity = _velocity * speed
	angular_velocity = _spin * speed


## Hides it and takes it out of the physics world.
func put_away() -> void:
	_delay = 0.0
	hide()
	process_mode = PROCESS_MODE_DISABLED
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_INHERIT
