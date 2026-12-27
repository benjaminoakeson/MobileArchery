@tool
class_name TrailMesh
extends PrimitiveMesh
## Flat ribbons for arrow_trail.gdshader, which places every vertex itself. UV.x runs from the
## arrow (0) to the end of the trail (1), UV.y across the ribbon, and UV2.x is the ribbon's number.

## Vertices across a ribbon. The middle one keeps the bright center line smooth in bends.
const COLUMNS := 3

## The first ribbon is the core streak, the others are the wisps around it.
@export_range(1, 24, 1) var ribbons: int = 13:
	set(value):
		ribbons = maxi(value, 1)
		request_update()

## More segments keep tight swirls round.
@export_range(8, 512, 1) var segments: int = 200:
	set(value):
		segments = maxi(value, 1)
		request_update()


func _create_mesh_array() -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ribbon_numbers := PackedVector2Array()
	var indices := PackedInt32Array()
	for ribbon in ribbons:
		for i in segments + 1:
			var along := float(i) / segments
			var start := vertices.size()
			for column in COLUMNS:
				var across := float(column) / (COLUMNS - 1)
				vertices.append(Vector3(across - 0.5, ribbon, along))
				normals.append(Vector3.UP)
				uvs.append(Vector2(along, across))
				ribbon_numbers.append(Vector2(ribbon, 0.0))
			if i == segments:
				continue
			for corner in range(start, start + COLUMNS - 1):
				var next := corner + COLUMNS
				indices.append_array([corner, corner + 1, next, next, corner + 1, next + 1])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = ribbon_numbers
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
