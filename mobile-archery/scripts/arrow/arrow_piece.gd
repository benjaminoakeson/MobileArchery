class_name ArrowPiece
extends RigidBody3D
## A piece of a broken arrow that tumbles to the ground. Visual only: it bumps into scenery, but never
## affects arrows or the score. Its model keeps the arrow's origin, so it starts where the arrow was.

## What it is made of. Without one it keeps the look it has.
var look: ArrowLook:
	set(value):
		if value == null or look == value:
			return
		look = value
		look.apply_to(self)

## Movement at normal game speed, kept while the game is paused.
var _velocity: Vector3
var _spin: Vector3
## Game speed that the current movement is matched to.
var _speed: float = 1.0


func _ready() -> void:
	put_away()


## Lets it fly from where the arrow was. Spin is in radians per second.
func throw(from: Transform3D, velocity: Vector3, spin: Vector3, speed: float) -> void:
	process_mode = PROCESS_MODE_INHERIT
	freeze = false
	_speed = 1.0
	gravity_scale = 1.0
	global_transform = from
	linear_velocity = velocity
	angular_velocity = spin
	match_speed(speed)
	reset_physics_interpolation()
	show()


## Slows down, speeds up or stops the movement along with the game. The physics engine itself always
## runs at normal speed.
func match_speed(speed: float) -> void:
	if process_mode == PROCESS_MODE_DISABLED:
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
	gravity_scale = speed * speed
	linear_velocity = _velocity * speed
	angular_velocity = _spin * speed


## Leaves it lying where it is and takes it out of the physics world.
func settle() -> void:
	process_mode = PROCESS_MODE_DISABLED


func put_away() -> void:
	hide()
	process_mode = PROCESS_MODE_DISABLED
