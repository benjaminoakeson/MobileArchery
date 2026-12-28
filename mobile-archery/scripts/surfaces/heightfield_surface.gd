class_name HeightfieldSurface
extends ArrowSurface
## Exact hit shape for uneven ground, tested against the triangles that are drawn. Place it as a
## child of the ground, without an offset. Arrows only hit it from above.

## An arrow this little below the ground still counts as above it, so rounding between two steps
## can't let one slip through. Far too small to see.
const TOLERANCE := 0.0001

## The ground that is drawn, with a HeightfieldMesh, so the visible and hittable shapes always match.
@export var ground: MeshInstance3D
## Parts of the ground that react differently, by the texture they show the most there, such as
## RockTexture.png. Everywhere else, Data counts.
@export var texture_data: Dictionary[Texture2D, SurfaceData] = {}

var _mesh: HeightfieldMesh
## The data for each texture of the ground's material, in order. Empty if they are all the same.
var _data_by_texture: Array[SurfaceData] = []

# The triangle picked by _pick_triangle(). Its height is base + slope_x * x + slope_z * z, with x and
# z from 0 to 1 inside its square.
var _base: float
var _slope_x: float
var _slope_z: float


func _enter_tree() -> void:
	super()
	# Not in _ready(), since a SurfaceBody below this node needs it and is ready first.
	_mesh = ground.mesh as HeightfieldMesh if ground != null else null


func _ready() -> void:
	super()
	if _mesh == null:
		push_error("%s needs a ground with a HeightfieldMesh, arrows will pass through it." % get_path())
		return
	_find_texture_data()


## The way the triangle at this point faces, in world space.
func get_normal(local_point: Vector3) -> Vector3:
	if _mesh == null:
		return super(local_point)
	var grid_x := (local_point.x - _mesh.corner.x) / _mesh.spacing
	var grid_z := (local_point.z - _mesh.corner.y) / _mesh.spacing
	# A hit on the outer edge belongs to the last square.
	var x := clampi(floori(grid_x), 0, _mesh.size.x - 2)
	var z := clampi(floori(grid_z), 0, _mesh.size.y - 2)
	if not _mesh.has_square(x, z):
		return super(local_point)
	_pick_triangle(x, z, grid_x - x + grid_z - z < 1.0)
	return (global_basis * Vector3(-_slope_x, _mesh.spacing, -_slope_z)).normalized()


func get_data(local_point: Vector3) -> SurfaceData:
	if _data_by_texture.is_empty():
		return data
	return _data_by_texture[_mesh.get_texture_index(local_point.x, local_point.z)]


## The same grid for the physics engine, which only knows points 1 m apart. See get_physics_transform().
func create_physics_shape() -> Shape3D:
	if _mesh == null:
		return null
	var map := _mesh.heights.duplicate()
	for i in map.size():
		map[i] /= _mesh.spacing
	var physics_shape := HeightMapShape3D.new()
	physics_shape.map_width = _mesh.size.x
	physics_shape.map_depth = _mesh.size.y
	physics_shape.map_data = map
	return physics_shape


func get_physics_transform() -> Transform3D:
	if _mesh == null:
		return Transform3D.IDENTITY
	var middle := _mesh.corner + Vector2(_mesh.size - Vector2i.ONE) * _mesh.spacing * 0.5
	return Transform3D(Basis.from_scale(Vector3.ONE * _mesh.spacing), Vector3(middle.x, 0.0, middle.y))


func _find_texture_data() -> void:
	_data_by_texture.clear()
	var material := _mesh.material as ShaderMaterial
	if texture_data.is_empty() or material == null:
		return
	for i in HeightfieldMesh.TEXTURE_COUNT:
		var texture := material.get_shader_parameter("albedo_%d" % (i + 1)) as Texture2D
		var own_data: SurfaceData = texture_data.get(texture)
		_data_by_texture.append(own_data if own_data != null else data)


## Follows the path from square to square, in order, so the first hit found is the earliest.
## Uses plain floats instead of vectors, which would round to half the precision.
func _cast_local(from: Vector3, to: Vector3) -> float:
	if _mesh == null or minf(from.y, to.y) > _mesh.top:
		return NO_HIT
	var start_x := (from.x - _mesh.corner.x) / _mesh.spacing
	var start_z := (from.z - _mesh.corner.y) / _mesh.spacing
	var path_x := (to.x - from.x) / _mesh.spacing
	var path_z := (to.z - from.z) / _mesh.spacing
	var x := floori(start_x)
	var z := floori(start_z)
	var enter := 0.0
	while true:
		# How far along the path the next square in each direction starts.
		var next_x := INF
		var next_z := INF
		if path_x != 0.0:
			next_x = (x + (1 if path_x > 0.0 else 0) - start_x) / path_x
		if path_z != 0.0:
			next_z = (z + (1 if path_z > 0.0 else 0) - start_z) / path_z
		var leave := maxf(enter, minf(1.0, minf(next_x, next_z)))
		if _mesh.has_square(x, z):
			var hit := _cast_square(
				x, z, from.y, to.y - from.y, start_x - x, start_z - z, path_x, path_z, enter, leave
			)
			if hit != NO_HIT:
				return hit
		if leave >= 1.0:
			break
		if next_x <= next_z:
			x += 1 if path_x > 0.0 else -1
		else:
			z += 1 if path_z > 0.0 else -1
		enter = leave
	return NO_HIT


## Tests the two triangles of a square, in the order the path crosses them. The start is relative to
## the square; enter and leave are where the path crosses its sides.
func _cast_square(
	x: int, z: int, start_y: float, path_y: float, start_x: float, start_z: float,
	path_x: float, path_z: float, enter: float, leave: float
) -> float:
	# The triangles meet where x + z is 1.
	var split := leave
	var path_sum := path_x + path_z
	if path_sum != 0.0:
		split = clampf((1.0 - start_x - start_z) / path_sum, enter, leave)
	var part_enter := enter
	for part_leave: float in [split, leave]:
		if part_leave > part_enter:
			var middle := (part_enter + part_leave) * 0.5
			_pick_triangle(x, z, start_x + start_z + path_sum * middle < 1.0)
			# The height above a flat triangle changes evenly along a straight path.
			var gap := start_y - _base - start_x * _slope_x - start_z * _slope_z
			var change := path_y - path_x * _slope_x - path_z * _slope_z
			if (
				change < 0.0
				and gap + change * part_enter >= -TOLERANCE
				and gap + change * part_leave < 0.0
			):
				return clampf(-gap / change, part_enter, part_leave)
			part_enter = part_leave
	return NO_HIT


func _pick_triangle(x: int, z: int, is_first: bool) -> void:
	var first := z * _mesh.size.x + x
	var right := _mesh.heights[first + 1]
	var below := _mesh.heights[first + _mesh.size.x]
	if is_first:
		_base = _mesh.heights[first]
		_slope_x = right - _base
		_slope_z = below - _base
	else:
		var far := _mesh.heights[first + _mesh.size.x + 1]
		_slope_x = far - below
		_slope_z = far - right
		_base = far - _slope_x - _slope_z
