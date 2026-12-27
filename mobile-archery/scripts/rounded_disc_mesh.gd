@tool
class_name RoundedDiscMesh
extends PrimitiveMesh
## A disc with a rounded rim, facing +Y. Uses the same UV layout as CylinderMesh, with the front
## and back projected flat, so the distance from the center in UV always matches the real one.

const FRONT_UV_CENTER := Vector2(0.25, 0.75)
const BACK_UV_CENTER := Vector2(0.75, 0.75)
const CAP_UV_RADIUS := 0.25
const SIDE_UV_HEIGHT := 0.5

enum Part { FRONT, SIDE, BACK }

@export_range(0.01, 5.0, 0.01, "or_greater", "suffix:m") var radius: float = 0.61:
	set(value):
		radius = maxf(value, 0.001)
		request_update()

@export_range(0.01, 1.0, 0.005, "or_greater", "suffix:m") var thickness: float = 0.15:
	set(value):
		thickness = maxf(value, 0.001)
		request_update()

## Radius of the rounded rim. Limited to half the thickness; 0 gives a sharp edge.
@export_range(0.0, 0.5, 0.005, "or_greater", "suffix:m") var edge_radius: float = 0.05:
	set(value):
		edge_radius = maxf(value, 0.0)
		request_update()

@export_group("Detail")
@export_range(8, 128, 1) var radial_segments: int = 64:
	set(value):
		radial_segments = maxi(value, 3)
		request_update()

@export_range(1, 16, 1) var edge_segments: int = 5:
	set(value):
		edge_segments = maxi(value, 1)
		request_update()


func _create_mesh_array() -> Array:
	var half := thickness * 0.5
	var edge := minf(edge_radius, minf(half, radius))
	var flat_radius := radius - edge

	# Cross-section rows, from the center out: (distance from axis, height, normal out, normal up).
	var front: Array[Vector4] = [Vector4(0.0, half, 0.0, 1.0)]
	if flat_radius > 0.0:
		front.append(Vector4(flat_radius, half, 0.0, 1.0))
	if edge > 0.0:
		for i in range(1, edge_segments + 1):
			var angle := PI * 0.5 * i / edge_segments
			var out := sin(angle)
			var up := cos(angle)
			front.append(Vector4(flat_radius + edge * out, half - edge + edge * up, out, up))

	var back: Array[Vector4] = []
	for i in range(front.size() - 1, -1, -1):
		var row := front[i]
		back.append(Vector4(row.x, -row.y, row.z, -row.w))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	_add_strip(front, Part.FRONT, vertices, normals, uvs, indices)
	if edge < half:
		var side: Array[Vector4] = [
			Vector4(radius, half - edge, 1.0, 0.0),
			Vector4(radius, edge - half, 1.0, 0.0),
		]
		_add_strip(side, Part.SIDE, vertices, normals, uvs, indices)
	_add_strip(back, Part.BACK, vertices, normals, uvs, indices)

	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Sweeps rows around the axis and joins neighbouring rows with triangles.
func _add_strip(
	rows: Array[Vector4],
	part: Part,
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> void:
	var stride := radial_segments + 1
	for row_index in rows.size():
		var row := rows[row_index]
		var start := vertices.size()
		for i in stride:
			var turn := float(i) / radial_segments
			var direction := Vector2.from_angle(turn * TAU)
			vertices.append(Vector3(direction.x * row.x, row.y, direction.y * row.x))
			normals.append(Vector3(direction.x * row.z, row.w, direction.y * row.z))
			uvs.append(_get_uv(part, direction * row.x / radius, turn, row_index))
		if row_index == 0:
			continue
		for i in radial_segments:
			var current := start + i
			var previous := current - stride
			# A row at the axis is a single point, so one triangle of each pair would be empty.
			if rows[row_index - 1].x > 0.0:
				indices.append_array([previous, current, previous + 1])
			if row.x > 0.0:
				indices.append_array([previous + 1, current, current + 1])


func _get_uv(part: Part, offset: Vector2, turn: float, row_index: int) -> Vector2:
	match part:
		Part.FRONT:
			return FRONT_UV_CENTER + offset * CAP_UV_RADIUS
		Part.BACK:
			return BACK_UV_CENTER + Vector2(offset.x, -offset.y) * CAP_UV_RADIUS
		_:
			return Vector2(turn, SIDE_UV_HEIGHT * row_index)
