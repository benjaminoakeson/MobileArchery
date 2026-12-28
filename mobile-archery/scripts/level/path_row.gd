@tool
class_name PathRow
extends Node3D
## Repeats a model along a path, such as the pieces of a fence next to a trail. Each piece reaches from
## one point of the row to the next, along its +X side. Drawn in a single draw call.

@export var model: PackedScene:
	set(value):
		model = value
		_queue_rebuild()

@export var path: Path3D:
	set(value):
		path = value
		_queue_rebuild()

## The part of the path to use, in meters from its start. An end of 0 goes all the way.
@export_range(0.0, 1000.0, 0.5, "or_greater", "suffix:m") var from: float = 0.0:
	set(value):
		from = maxf(value, 0.0)
		_queue_rebuild()

@export_range(0.0, 1000.0, 0.5, "or_greater", "suffix:m") var to: float = 0.0:
	set(value):
		to = maxf(value, 0.0)
		_queue_rebuild()

## How far to the side of the path. Positive is to the right, looking along it.
@export_range(-20.0, 20.0, 0.05, "or_less", "or_greater", "suffix:m") var offset: float = 0.0:
	set(value):
		offset = value
		_queue_rebuild()

## Length of one piece.
@export_range(0.1, 50.0, 0.05, "or_greater", "suffix:m") var piece_length: float = 3.0:
	set(value):
		piece_length = maxf(value, 0.1)
		_queue_rebuild()

## Pieces stand on this ground. Leave empty to use the height of the path.
@export var ground: MeshInstance3D:
	set(value):
		ground = value
		_queue_rebuild()

var _row: MultiMeshInstance3D
var _rebuild_queued: bool = false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if _rebuild_queued or not is_node_ready():
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if _row != null:
		_row.queue_free()
		_row = null
	if model == null or path == null or path.curve == null or path.curve.point_count < 2:
		return
	var root := model.instantiate()
	var mesh := (root as MeshInstance3D).mesh if root is MeshInstance3D else null
	root.free()
	if mesh == null:
		push_warning("%s: %s is not a single mesh." % [name, model.resource_path])
		return
	var points := _get_points()
	if points.size() < 2:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = points.size() - 1
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		# Stays upright, with its length stretched a little to end at the next piece.
		var flat := Vector3(way.x, 0.0, way.z)
		var side := flat.normalized().cross(Vector3.UP)
		multimesh.set_instance_transform(i, Transform3D(way / piece_length, Vector3.UP, side, points[i]))
	_row = MultiMeshInstance3D.new()
	_row.multimesh = multimesh
	_row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_row, false, Node.INTERNAL_MODE_BACK)


## The ends of the pieces, in this node's space.
func _get_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	var to_row := global_transform.affine_inverse()
	var mesh := ground.mesh as HeightfieldMesh if is_instance_valid(ground) else null
	var length := path.curve.get_baked_length()
	var end := minf(to, length) if to > 0.0 else length
	var along := from
	while along <= end:
		var here := path.curve.sample_baked(along)
		var way := path.curve.sample_baked(minf(along + 0.5, length)) - path.curve.sample_baked(maxf(along - 0.5, 0.0))
		way.y = 0.0
		var point := path.global_transform * (here + way.normalized().cross(Vector3.UP) * offset)
		if mesh != null:
			var place := ground.global_transform.affine_inverse() * point
			var height := mesh.get_height(place.x, place.z)
			if not is_nan(height):
				point = ground.global_transform * Vector3(place.x, height, place.z)
		# On the inside of a bend pieces would bunch up, so only a whole piece further along counts.
		if points.is_empty() or points[-1].distance_to(to_row * point) >= piece_length * 0.97:
			points.append(to_row * point)
		along += 0.1
	return points
