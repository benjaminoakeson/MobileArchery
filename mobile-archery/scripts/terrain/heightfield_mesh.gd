@tool
class_name HeightfieldMesh
extends ArrayMesh
## Uneven ground or water: a grid of heights and the triangles drawn from it. Made by a TerrainBaker or
## a WaterBaker. HeightfieldSurface tests arrows against the same grid, so what is seen is what is hit.
##
## Each square of the grid is split from its corner at +X to its corner at +Z. A height of NAN is a
## hole, and leaves out the squares around it.

## X and Z of the first point.
@export_storage var corner: Vector2
## Distance between two points.
@export_storage var spacing: float = 1.0
## Number of points along X and Z.
@export_storage var size: Vector2i
## Row by row: all points along X for the first Z, then for the next.
@export_storage var heights: PackedFloat32Array
## Height of the highest point.
@export_storage var top: float = -INF
## Which color channel is the strongest at each point. For ground, that is the texture it shows the
## most, counted from 0.
@export_storage var channels: PackedByteArray
@export_storage var material: Material
## Large ground is drawn in tiles, so only those in view cost anything. A HeightfieldTiles node shows
## them. This mesh has nothing to draw itself then.
@export_storage var tiles: Array[ArrayMesh] = []

## How many textures the material of the ground can show.
const TEXTURE_COUNT := 4
## The simpler versions of a tile use every second and every fourth point.
const LOD_STEPS: Array[int] = [2, 4]
## A simpler version is used once it is off by this many pixels on average. Up close the tiles are
## always exact, or they would no longer match what arrows hit.
const LOD_PIXELS := 2.5
## The sides of a tile go down this far, in meters, to close gaps next to a simpler one.
const SKIRT_DEPTH := 2.5


## Replaces the ground. Colors and UVs are for the material, with one of each per point. The UVs may be
## left out. With tile_squares, it is split into tiles of that many squares along each side.
func build(
	new_corner: Vector2, new_spacing: float, new_size: Vector2i, new_heights: PackedFloat32Array,
	colors: PackedColorArray, new_material: Material, uvs: PackedVector2Array = [], tile_squares: int = 0
) -> void:
	clear_surfaces()
	tiles.clear()
	material = new_material
	corner = new_corner
	spacing = new_spacing
	size = new_size
	heights = new_heights
	channels = _get_channels(colors)
	top = -INF
	for height in heights:
		if not is_nan(height):
			top = maxf(top, height)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _get_vertices()
	arrays[Mesh.ARRAY_NORMAL] = _get_normals()
	arrays[Mesh.ARRAY_COLOR] = colors
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if tile_squares > 0:
		_build_tiles(arrays, tile_squares)
		emit_changed()
		return
	arrays[Mesh.ARRAY_INDEX] = _get_indices()
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		emit_changed()
		return
	# Without detail levels, since a simplified mesh would no longer match what arrows hit.
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface_set_material(0, material)
	emit_changed()


## Whether the square starting at this point has ground.
func has_square(x: int, z: int) -> bool:
	if x < 0 or z < 0 or x >= size.x - 1 or z >= size.y - 1:
		return false
	var first := z * size.x + x
	# NAN if any of them is.
	return not is_nan(heights[first] + heights[first + 1] + heights[first + size.x] + heights[first + size.x + 1])


## The texture the point nearest to here shows the most, counted from 0.
func get_texture_index(x: float, z: float) -> int:
	var column := clampi(roundi((x - corner.x) / spacing), 0, size.x - 1)
	var row := clampi(roundi((z - corner.y) / spacing), 0, size.y - 1)
	var index := row * size.x + column
	return channels[index] if index < channels.size() else 0


## Height of the triangle at this point, in local space, or NAN over a hole or outside the ground.
func get_height(x: float, z: float) -> float:
	var grid_x := (x - corner.x) / spacing
	var grid_z := (z - corner.y) / spacing
	var column := floori(grid_x)
	var row := floori(grid_z)
	if not has_square(column, row):
		return NAN
	var first := row * size.x + column
	var right := heights[first + 1]
	var below := heights[first + size.x]
	var part_x := grid_x - column
	var part_z := grid_z - row
	if part_x + part_z < 1.0:
		var near := heights[first]
		return near + (right - near) * part_x + (below - near) * part_z
	var far := heights[first + size.x + 1]
	return far + (below - far) * (1.0 - part_x) + (right - far) * (1.0 - part_z)


func get_triangle_count() -> int:
	var count := 0
	for mesh: ArrayMesh in tiles if not tiles.is_empty() else [self]:
		for surface in mesh.get_surface_count():
			count += floori(mesh.surface_get_array_index_len(surface) / 3.0)
	return count


func _build_tiles(arrays: Array, tile_squares: int) -> void:
	for z in range(0, size.y - 1, tile_squares):
		for x in range(0, size.x - 1, tile_squares):
			var squares := (size - Vector2i.ONE - Vector2i(x, z)).min(Vector2i.ONE * tile_squares)
			var tile := _build_tile(arrays, Rect2i(Vector2i(x, z), squares))
			if tile != null:
				tiles.append(tile)


func _build_tile(arrays: Array, squares: Rect2i) -> ArrayMesh:
	var points := squares.size + Vector2i.ONE
	var picked := PackedInt32Array()
	for z in points.y:
		for x in points.x:
			picked.append((squares.position.y + z) * size.x + squares.position.x + x)
	# The points along the sides once more, but lower.
	var border := _get_border(points)
	var skirt_start := picked.size()
	for index in border:
		picked.append(picked[index])

	var tile_arrays: Array = []
	tile_arrays.resize(Mesh.ARRAY_MAX)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		if arrays[kind] != null:
			tile_arrays[kind] = _pick(arrays[kind], picked)
	var vertices: PackedVector3Array = tile_arrays[Mesh.ARRAY_VERTEX]
	for index in range(skirt_start, vertices.size()):
		vertices[index].y -= SKIRT_DEPTH
	tile_arrays[Mesh.ARRAY_VERTEX] = vertices

	var indices := PackedInt32Array()
	var is_whole := true
	for z in squares.size.y:
		for x in squares.size.x:
			if has_square(squares.position.x + x, squares.position.y + z):
				_add_square(indices, z * points.x + x, 1, points.x)
			else:
				is_whole = false
	if indices.is_empty():
		return null
	var lods := {}
	if is_whole:
		_add_skirt(indices, border, skirt_start, 1)
		for step in LOD_STEPS:
			if squares.size.x % step == 0 and squares.size.y % step == 0:
				var simple := PackedInt32Array()
				for z in range(0, squares.size.y, step):
					for x in range(0, squares.size.x, step):
						_add_square(simple, z * points.x + x, step, points.x)
				_add_skirt(simple, border, skirt_start, step)
				lods[maxf(_get_error(squares, step), 0.01) / LOD_PIXELS] = simple
	tile_arrays[Mesh.ARRAY_INDEX] = indices
	var tile := ArrayMesh.new()
	tile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tile_arrays, [], lods)
	tile.surface_set_material(0, material)
	return tile


func _pick(values: Variant, picked: PackedInt32Array) -> Variant:
	var result: Variant = values.duplicate()
	result.resize(picked.size())
	for i in picked.size():
		result[i] = values[picked[i]]
	return result


func _add_square(indices: PackedInt32Array, first: int, step: int, row: int) -> void:
	var right := first + step
	var below := first + step * row
	indices.append_array([first, right, below, right, below + step, below])


## The points around a tile, clockwise from above, ending on the first one again.
func _get_border(points: Vector2i) -> PackedInt32Array:
	var border := PackedInt32Array()
	for x in points.x - 1:
		border.append(x)
	for z in points.y - 1:
		border.append(z * points.x + points.x - 1)
	for x in range(points.x - 1, 0, -1):
		border.append((points.y - 1) * points.x + x)
	for z in range(points.y - 1, -1, -1):
		border.append(z * points.x)
	return border


func _add_skirt(indices: PackedInt32Array, border: PackedInt32Array, skirt_start: int, step: int) -> void:
	for i in range(0, border.size() - 1, step):
		var low := skirt_start + i
		indices.append_array([border[i], low, border[i + step], border[i + step], low, low + step])


## How far a simpler version of a tile is off, in meters: the usual (root mean square) difference.
func _get_error(squares: Rect2i, step: int) -> float:
	var sum := 0.0
	for z in squares.size.y + 1:
		for x in squares.size.x + 1:
			var left := mini(floori(float(x) / step), squares.size.x / step - 1) * step
			var above := mini(floori(float(z) / step), squares.size.y / step - 1) * step
			var first := (squares.position.y + above) * size.x + squares.position.x + left
			var part_x := float(x - left) / step
			var part_z := float(z - above) / step
			var near := heights[first]
			var right := heights[first + step]
			var below := heights[first + step * size.x]
			var far := heights[first + step * size.x + step]
			var height := near + (right - near) * part_x + (below - near) * part_z
			if part_x + part_z >= 1.0:
				height = far + (below - far) * (1.0 - part_x) + (right - far) * (1.0 - part_z)
			var here := heights[(squares.position.y + z) * size.x + squares.position.x + x]
			sum += (here - height) * (here - height)
	return sqrt(sum / ((squares.size.x + 1) * (squares.size.y + 1)))


func _get_channels(colors: PackedColorArray) -> PackedByteArray:
	var strongest := PackedByteArray()
	strongest.resize(colors.size())
	for index in colors.size():
		var color := colors[index]
		for channel in range(1, 4):
			if color[channel] > color[strongest[index]]:
				strongest[index] = channel
	return strongest


func _get_vertices() -> PackedVector3Array:
	var vertices := PackedVector3Array()
	vertices.resize(heights.size())
	for z in size.y:
		for x in size.x:
			var index := z * size.x + x
			var height := heights[index]
			vertices[index] = Vector3(
				corner.x + x * spacing, 0.0 if is_nan(height) else height, corner.y + z * spacing
			)
	return vertices


## Smooth, from the slope between the points on both sides.
func _get_normals() -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(heights.size())
	for z in size.y:
		for x in size.x:
			normals[z * size.x + x] = Vector3(
				-_get_slope(x, z, Vector2i(1, 0)), 1.0, -_get_slope(x, z, Vector2i(0, 1))
			).normalized()
	return normals


func _get_slope(x: int, z: int, direction: Vector2i) -> float:
	var here := heights[z * size.x + x]
	if is_nan(here):
		return 0.0
	var rise := 0.0
	var steps := 0
	for side: int in [-1, 1]:
		var point := Vector2i(x, z) + direction * side
		if point.x < 0 or point.y < 0 or point.x >= size.x or point.y >= size.y:
			continue
		var height := heights[point.y * size.x + point.x]
		if not is_nan(height):
			rise += (height - here) * side
			steps += 1
	return rise / (steps * spacing) if steps > 0 else 0.0


func _get_indices() -> PackedInt32Array:
	var indices := PackedInt32Array()
	for z in size.y - 1:
		for x in size.x - 1:
			if not has_square(x, z):
				continue
			var first := z * size.x + x
			var below := first + size.x
			indices.append_array([first, first + 1, below, first + 1, below + 1, below])
	return indices
