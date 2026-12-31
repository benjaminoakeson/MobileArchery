class_name HullSurface
extends ArrowSurface
## Exact hit shape for many rocks, logs or other things with a HullMesh at once.

## Everything below this node with a HullMesh can be hit, also when a TreePatch planted it.
@export var solids: Node3D
## Left out along with everything below them, because they have a surface of their own. Needed for things
## that move, since this surface only knows where its solids were at the start.
@export var except: Array[Node3D] = []
## Solids are looked up by the square they are in, so only those near the arrow are tested.
@export_range(1.0, 50.0, 0.5, "or_greater", "suffix:m") var cell_size: float = 6.0

var _meshes: Array[HullMesh] = []
## From this surface's space to that of each solid.
var _to_solids: Array[Transform3D] = []
var _bounds: Array[AABB] = []
## The solids that reach into each square.
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## Top of the highest solid.
var _top: float = -INF
## Which way the side at the last hit faces, in local space.
var _hit_normal: Vector3 = Vector3.UP


func _ready() -> void:
	super()
	if solids == null:
		push_error("%s has no solids, arrows will pass through them." % get_path())
		return
	# Deferred, since a parent places its solids after its children are ready.
	rebuild.call_deferred()


## Call this after adding, moving or removing solids.
func rebuild() -> void:
	_meshes.clear()
	_to_solids.clear()
	_bounds.clear()
	_cells.clear()
	_top = -INF
	if not is_inside_tree() or not is_instance_valid(solids):
		return
	var to_surface := global_transform.affine_inverse()
	for solid: MeshInstance3D in solids.find_children("*", "MeshInstance3D", true, false):
		if _is_left_out(solid):
			continue
		_add_solid(solid.mesh as HullMesh, to_surface * solid.global_transform)
	for group: MultiMeshInstance3D in solids.find_children("*", "MultiMeshInstance3D", true, false):
		if group.multimesh == null or _is_left_out(group):
			continue
		for i in group.multimesh.instance_count:
			_add_solid(
				group.multimesh.mesh as HullMesh,
				to_surface * group.global_transform * group.multimesh.get_instance_transform(i)
			)
	physics_shapes_changed.emit()


func get_solid_count() -> int:
	return _meshes.size()


## The way the side at the last hit faces, in world space.
func get_normal(_local_point: Vector3) -> Vector3:
	return (global_basis * _hit_normal).normalized()


## The triangles that are drawn. Solids with the same mesh share one shape.
func add_physics_shapes(body: SurfaceBody) -> void:
	var shapes: Dictionary[HullMesh, Shape3D] = {}
	for i in _meshes.size():
		var mesh := _meshes[i]
		if not shapes.has(mesh):
			shapes[mesh] = mesh.create_trimesh_shape()
		body.add_shape(shapes[mesh], _to_solids[i].affine_inverse())


func _is_left_out(node: Node) -> bool:
	for other in except:
		if is_instance_valid(other) and (other == node or other.is_ancestor_of(node)):
			return true
	return false


func _add_solid(mesh: HullMesh, solid: Transform3D) -> void:
	if mesh == null:
		return
	var index := _meshes.size()
	var bounds := solid * mesh.get_aabb()
	_meshes.append(mesh)
	_to_solids.append(solid.affine_inverse())
	_bounds.append(bounds)
	_top = maxf(_top, bounds.end.y)
	var first := _get_cell(bounds.position)
	var last := _get_cell(bounds.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			var members: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			members.append(index)
			_cells[cell] = members


func _get_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / cell_size), floori(point.z / cell_size))


func _cast_local(from: Vector3, to: Vector3) -> float:
	if minf(from.y, to.y) > _top:
		return NO_HIT
	var path_bounds := AABB(from, Vector3.ZERO).expand(to)
	var first := _get_cell(path_bounds.position)
	var last := _get_cell(path_bounds.end)
	var nearest := NO_HIT
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			for index in _cells[cell]:
				if not _bounds[index].intersects(path_bounds):
					continue
				var to_solid := _to_solids[index]
				var fraction := _meshes[index].cast(to_solid * from, to_solid * to)
				if fraction < nearest:
					nearest = fraction
					# Sides turn along with a solid, but the other way around when it is stretched.
					_hit_normal = (_meshes[index].hit_normal * to_solid.basis).normalized()
	return nearest
