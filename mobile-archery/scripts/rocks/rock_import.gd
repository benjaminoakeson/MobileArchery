@tool
extends EditorScenePostImport
## Turns a model made of convex blocks into a HullMesh, which arrows can hit. Set as the import script
## of every model in models/rocks. The second UV map of the model holds the number of the block a point
## belongs to.

const MATERIAL_PATH := "res://materials/rocks/rock.tres"
## Triangles whose directions differ less than this are one side.
const SAME_DIRECTION := 0.999999
## How far a triangle may lie inside its block, in meters. Too little to see on an arrow.
const MAX_DENT := 0.01


func _post_import(scene: Node) -> Object:
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	if found.size() != 1:
		push_error("%s needs exactly one mesh." % get_source_file())
		return scene
	var arrays := (found[0] as MeshInstance3D).mesh.surface_get_arrays(0)
	var mesh := HullMesh.new()
	if not _read_blocks(arrays, mesh):
		return scene
	arrays[Mesh.ARRAY_TEX_UV2] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, load(_get_material_path()) as Material)

	var rock := MeshInstance3D.new()
	rock.name = get_source_file().get_file().get_basename().to_pascal_case()
	rock.mesh = mesh
	mesh.resource_name = rock.name
	return rock


func _get_material_path() -> String:
	return MATERIAL_PATH


func _read_blocks(arrays: Array, mesh: HullMesh) -> bool:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if arrays[Mesh.ARRAY_TEX_UV2] == null:
		push_error("%s has no second UV map with block numbers." % get_source_file())
		return false
	var numbers: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var normals_of: Dictionary[int, PackedVector3Array] = {}
	var points_of: Dictionary[int, PackedVector3Array] = {}
	for i in range(0, indices.size(), 3):
		var number := roundi(numbers[indices[i]].x)
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var points: PackedVector3Array = points_of.get(number, PackedVector3Array())
		points.append_array([a, b, c])
		points_of[number] = points
		var normal := (c - a).cross(b - a)
		# Too thin to have a direction. The sides around it close the gap.
		if normal.length() < 0.00002:
			continue
		normal = normal.normalized()
		var normals: PackedVector3Array = normals_of.get(number, PackedVector3Array())
		if not _has_direction(normals, normal):
			normals.append(normal)
			normals_of[number] = normals

	for number in normals_of:
		for normal in normals_of[number]:
			var distance := -INF
			for point in points_of[number]:
				distance = maxf(distance, normal.dot(point))
			mesh.sides.append(Vector4(normal.x, normal.y, normal.z, distance))
		mesh.block_ends.append(mesh.sides.size())
		mesh.block_balls.append(_get_ball(points_of[number]))
	return _check_blocks(vertices, indices, numbers, normals_of.keys(), mesh)


func _get_ball(points: PackedVector3Array) -> Vector4:
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var middle := bounds.get_center()
	var radius := 0.0
	for point in points:
		radius = maxf(radius, middle.distance_to(point))
	# A little more, so that rounding never skips a block that is only just touched.
	return Vector4(middle.x, middle.y, middle.z, radius + 0.01)


func _has_direction(normals: PackedVector3Array, normal: Vector3) -> bool:
	for other in normals:
		if other.dot(normal) > SAME_DIRECTION:
			return true
	return false


## Every triangle has to lie on one of the sides, or arrows would stop in the air in front of it.
func _check_blocks(
	vertices: PackedVector3Array, indices: PackedInt32Array, numbers: PackedVector2Array,
	order: Array, mesh: HullMesh
) -> bool:
	for i in range(0, indices.size(), 3):
		var block := order.find(roundi(numbers[indices[i]].x))
		if block < 0:
			continue
		var middle := (vertices[indices[i]] + vertices[indices[i + 1]] + vertices[indices[i + 2]]) / 3.0
		var gap := -INF
		for k in range(mesh.block_ends[block - 1] if block > 0 else 0, mesh.block_ends[block]):
			var side := mesh.sides[k]
			gap = maxf(gap, side.x * middle.x + side.y * middle.y + side.z * middle.z - side.w)
		if gap < -MAX_DENT:
			push_error("%s has a dent of %.3f m in block %d." % [get_source_file(), -gap, block])
			return false
	return true
