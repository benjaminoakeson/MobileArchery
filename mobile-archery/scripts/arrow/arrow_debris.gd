class_name ArrowDebris
extends Node3D
## Shows what is left of an arrow that hit something hard and didn't glance off: its halves tumble to
## the ground, or the whole arrow if it was too slow to break. Visual only, and slows and pauses with
## the game. Pieces are pooled, and the oldest ones are reused.


## The pieces of one arrow.
class Remains:
	var halves: Array[ArrowPiece] = []
	var whole: ArrowPiece
	var time_left: float = 0.0


@export var clock: SimulationClock
@export var arrow_system: ArrowSystem
## The pieces of a broken arrow, with an ArrowPiece as their root.
@export var half_scenes: Array[PackedScene] = []
## An arrow that dropped without breaking.
@export var whole_scene: PackedScene
## How many arrows can lie around at once.
@export_range(1, 20) var max_arrows: int = 3

@export_group("Throw")
## Speed off the surface.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var off_speed: float = 0.9
## Extra speed upward, which keeps the pieces in view until the camera gets there.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var up_speed: float = 2.4
## How much of the arrow's speed along the surface is left.
@export_range(0.0, 1.0, 0.01) var slide: float = 0.03
## Speed in a random direction, so that the pieces come apart.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var spread_speed: float = 0.6
@export_range(0.0, 10.0, 0.1, "suffix:turns/s") var spin_speed: float = 1.6

## Pieces never move more times faster than this, however fast the game runs, or they go through the ground.
@export_range(1.0, 10.0, 0.1, "suffix:x") var max_speed: float = 2.0

@export_group("Rest")
## Pieces stop for good after this long.
@export_range(0.5, 20.0, 0.5, "suffix:s") var settle_time: float = 5.0

var _remains: Array[Remains] = []
var _next: int = 0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(false)
	if clock == null or arrow_system == null or half_scenes.is_empty() or whole_scene == null:
		push_error("%s is missing parts." % get_path())
		return
	for i in max_arrows:
		var remains := _create_remains()
		if remains == null:
			return
		_remains.append(remains)
	arrow_system.arrow_broke.connect(_on_arrow_broke)
	arrow_system.cleared.connect(clear)
	clock.speed_changed.connect(_on_clock_changed)
	clock.paused_changed.connect(_on_clock_changed)


func _process(delta: float) -> void:
	var time := clock.scale_delta(delta)
	var is_busy := false
	for remains in _remains:
		if remains.time_left <= 0.0:
			continue
		remains.time_left -= time
		if remains.time_left > 0.0:
			is_busy = true
			continue
		for piece in _get_pieces(remains):
			piece.settle()
	if not is_busy:
		set_process(false)


func clear() -> void:
	for remains in _remains:
		_put_away(remains)
	set_process(false)


func _on_arrow_broke(arrow: Arrow) -> void:
	var remains := _remains[_next]
	_next = (_next + 1) % _remains.size()
	_put_away(remains)
	remains.time_left = settle_time
	for piece in _get_pieces(remains):
		piece.look = arrow.look
	# From the hit itself, so the same shot always looks the same.
	_random.seed = hash(arrow.hit_point)
	var velocity := arrow.hit_normal * off_speed + arrow.hit_velocity.slide(arrow.hit_normal) * slide
	var from := arrow.global_transform.orthonormalized()
	if arrow.hit_outcome == SurfaceData.Outcome.BREAK:
		velocity += Vector3.UP * up_speed
		for half in remains.halves:
			half.throw(from, velocity + _get_random_direction() * spread_speed, _get_spin(from), _get_speed())
	else:
		remains.whole.throw(from, velocity, Vector3.ZERO, _get_speed())
	set_process(true)


## End over end, around a random axis across the shaft.
func _get_spin(arrow_frame: Transform3D) -> Vector3:
	var across := arrow_frame.basis.x.rotated(arrow_frame.basis.z, _random.randf() * TAU)
	return across * spin_speed * TAU * _random.randf_range(0.6, 1.4)


func _get_random_direction() -> Vector3:
	var direction := Vector3(_random.randfn(), _random.randfn(), _random.randfn())
	return Vector3.UP if direction.is_zero_approx() else direction.normalized()


func _create_remains() -> Remains:
	var remains := Remains.new()
	for scene in half_scenes:
		var half := _create_piece(scene)
		if half == null:
			return null
		remains.halves.append(half)
	remains.whole = _create_piece(whole_scene)
	if remains.whole == null:
		return null
	return remains


func _create_piece(scene: PackedScene) -> ArrowPiece:
	var node := scene.instantiate()
	var piece := node as ArrowPiece
	if piece == null:
		push_error("%s needs scenes with an ArrowPiece as their root." % get_path())
		node.free()
		return null
	add_child(piece)
	return piece


func _put_away(remains: Remains) -> void:
	remains.time_left = 0.0
	for piece in _get_pieces(remains):
		piece.put_away()


func _get_pieces(remains: Remains) -> Array[ArrowPiece]:
	return remains.halves + [remains.whole]


func _get_speed() -> float:
	return 0.0 if clock.paused else minf(clock.get_speed(), max_speed)


func _on_clock_changed(_value: Variant) -> void:
	for remains in _remains:
		for piece in _get_pieces(remains):
			piece.match_speed(_get_speed())
