@tool
class_name SolidMap
extends RefCounted
## Finds out whether a spot is inside or close to a rock, log or other thing with a HullMesh. Used to
## keep plants out of them.

## Solids are looked up by the square they reach into, in meters.
const CELL_SIZE := 4.0

var _meshes: Array[HullMesh] = []
var _to_solids: Array[Transform3D] = []
var _scales: PackedFloat32Array = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


## Adds everything solid below a node, also what a TreePatch planted. Leaves out what is below except.
func add_all(node: Node3D, except: Node = null) -> void:
	for found: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not _is_left_out(found, except):
			_add(found.mesh as HullMesh, found.global_transform)
	for group: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
		if group.multimesh == null or not group.multimesh.mesh is HullMesh or _is_left_out(group, except):
			continue
		for i in group.multimesh.instance_count:
			_add(group.multimesh.mesh as HullMesh, group.global_transform * group.multimesh.get_instance_transform(i))


## The point is in world space.
func is_near(point: Vector3, distance: float) -> bool:
	# Solids are listed in the squares they reach into, so those around the point count too.
	var reach := Vector3(distance, 0.0, distance)
	var first := _get_cell(point - reach)
	var last := _get_cell(point + reach)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			for index in _cells[cell]:
				if _meshes[index].is_near(_to_solids[index] * point, distance / _scales[index]):
					return true
	return false


func _is_left_out(node: Node, except: Node) -> bool:
	return node.is_queued_for_deletion() or (except != null and except.is_ancestor_of(node))


func _add(mesh: HullMesh, solid: Transform3D) -> void:
	if mesh == null:
		return
	var index := _meshes.size()
	_meshes.append(mesh)
	_to_solids.append(solid.affine_inverse())
	var stretch := solid.basis.get_scale().abs()
	_scales.append(maxf(minf(stretch.x, minf(stretch.y, stretch.z)), 0.001))
	var bounds := solid * mesh.get_aabb()
	var first := _get_cell(bounds.position)
	var last := _get_cell(bounds.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			var members: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			members.append(index)
			_cells[cell] = members


func _get_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))
