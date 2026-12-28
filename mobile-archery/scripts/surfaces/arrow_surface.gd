class_name ArrowSurface
extends Node3D
## Base for the math shapes arrows can hit. A shape only has to override _cast_local().
## Its front faces local +Y.

const NO_HIT := INF

## Emitted when an arrow has landed, with the hit point in this surface's local space.
@warning_ignore("unused_signal")
signal struck(local_point: Vector3)
## The physics shapes have to be added again, such as after something was planted.
@warning_ignore("unused_signal")
signal physics_shapes_changed

## Every surface currently in the tree, in the order they entered it.
static var active: Array[ArrowSurface] = []

@export var data: SurfaceData

## The target this surface belongs to, set by the target itself. Without one, a hit is a miss.
var target: Target

var _current_inverse: Transform3D
var _previous_inverse: Transform3D


func _enter_tree() -> void:
	active.append(self)
	_current_inverse = global_transform.affine_inverse()
	_previous_inverse = _current_inverse


func _exit_tree() -> void:
	active.erase(self)


func _ready() -> void:
	if data == null:
		push_warning("%s has no SurfaceData, using defaults." % get_path())
		data = SurfaceData.new()


## Called once per simulation step, so casts can account for the surface's own movement.
func advance() -> void:
	_previous_inverse = _current_inverse
	_current_inverse = global_transform.affine_inverse()


## Tests an arrow's path over one step (world space). Returns how far along the path the first
## contact is, from 0 to 1, or NO_HIT.
func cast(from: Vector3, to: Vector3) -> float:
	return _cast_local(_previous_inverse * from, _current_inverse * to)


## The local point at a fraction of the same path passed to cast().
func get_local_point(from: Vector3, to: Vector3, fraction: float) -> Vector3:
	return (_previous_inverse * from).lerp(_current_inverse * to, fraction)


## The direction the front faces, in world space.
func get_front() -> Vector3:
	return global_basis.y.normalized()


## The way the surface faces at a local point, in world space.
func get_normal(_local_point: Vector3) -> Vector3:
	return get_front()


## What the surface is made of at a local point.
func get_data(_local_point: Vector3) -> SurfaceData:
	return data


## Gives a body physics shapes that match this surface. A surface made of more than one shape overrides
## this. Arrows never use them.
func add_physics_shapes(body: SurfaceBody) -> void:
	var shape := create_physics_shape()
	if shape == null:
		push_error("%s has no physics shape for its body." % get_path())
		return
	body.add_shape(shape, get_physics_transform())


## A physics shape that matches this surface, or null if it isn't a single one.
func create_physics_shape() -> Shape3D:
	return null


## Where the shape from create_physics_shape() belongs, in this surface's local space.
func get_physics_transform() -> Transform3D:
	return Transform3D.IDENTITY


func _cast_local(_from: Vector3, _to: Vector3) -> float:
	return NO_HIT
