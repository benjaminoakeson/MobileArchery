@tool
class_name TreePatch
extends Node3D
## Plants many trees over an area, drawn in as few draw calls as possible. Purely visual. Also for
## bushes, grass, stones and anything else with a single mesh.
##
## The area is centered on this node, with the ground at its height unless Ground is set. It is split
## into tiles, so that trees off screen are skipped and far ones use less detail. The same settings
## always give the same trees.

## Tree models to plant, such as those in models/trees. Add one more than once to see it more often.
@export var trees: Array[PackedScene] = []:
	set(value):
		trees = value
		_queue_rebuild()

@export_range(0, 2000, 1, "or_greater") var count: int = 100:
	set(value):
		count = maxi(value, 0)
		_queue_rebuild()

## Changes the layout.
@export var layout_seed: int = 1:
	set(value):
		layout_seed = value
		_queue_rebuild()

@export_group("Area")
@export var size: Vector2 = Vector2(40.0, 40.0):
	set(value):
		size = value.max(Vector2.ZERO)
		_queue_rebuild()

## Area in the middle to keep free, such as the shooting lane.
@export var clearing: Vector2 = Vector2.ZERO:
	set(value):
		clearing = value.max(Vector2.ZERO)
		_queue_rebuild()

## Plants along this path instead of over the area, such as for grass next to a trail.
@export var path: Path3D:
	set(value):
		path = value
		_queue_rebuild()

## How far from the path things grow, to both sides.
@export_range(0.5, 60.0, 0.5, "or_greater", "suffix:m") var path_reach: float = 10.0:
	set(value):
		path_reach = maxf(value, 0.0)
		_queue_rebuild()

## Least distance between two trunks. If the area gets full, fewer trees are planted.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var spacing: float = 2.5:
	set(value):
		spacing = maxf(value, 0.0)
		_queue_rebuild()

@export_group("Ground")
## Uneven ground to plant on, with a HeightfieldMesh. Nothing is planted on holes or outside of it.
## Leave empty for flat ground.
@export var ground: MeshInstance3D:
	set(value):
		ground = value
		_queue_rebuild()

## How deep trees stand in the ground, so that no gap shows below a trunk on a slope.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:m") var sink: float = 0.0:
	set(value):
		sink = maxf(value, 0.0)
		_queue_rebuild()

## How wide the foot of a tree or rock is at scale 1. On a slope it's sunk until its whole foot is in
## the ground, so that nothing hangs in the air on the lower side.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:m") var foot_size: float = 0.0:
	set(value):
		foot_size = maxf(value, 0.0)
		_queue_rebuild()

## Leans everything along with the ground, for things that lie on it.
@export var follow_slope: bool = false:
	set(value):
		follow_slope = value
		_queue_rebuild()

@export_group("Placement")
## Only grows where the ground shows one of these textures the most, such as GrassTexture.png. That
## keeps trails and riverbeds free. Leave empty to grow everywhere. Needs a ground.
@export var grows_on: Array[Texture2D] = []:
	set(value):
		grows_on = value
		_queue_rebuild()

## Never grows close to these textures, such as DirtTexture.png for a trail. Grows On only looks at the
## middle of a tree, and something wide could still stand in the way.
@export var keep_off: Array[Texture2D] = []:
	set(value):
		keep_off = value
		_queue_rebuild()

@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:m") var keep_off_space: float = 1.5:
	set(value):
		keep_off_space = maxf(value, 0.0)
		_queue_rebuild()

## Nothing grows inside the rocks and logs below these nodes. Another TreePatch only counts if it comes
## earlier in the scene. After moving a rock, reload the scene to see its plants move.
@export var avoid: Array[Node3D] = []:
	set(value):
		avoid = value
		_queue_rebuild()

## Free space around those rocks and logs.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:m") var avoid_space: float = 0.5:
	set(value):
		avoid_space = maxf(value, 0.0)
		_queue_rebuild()

## Nothing grows on steeper ground than this.
@export_range(0.0, 90.0, 0.5, "suffix:°") var max_slope: float = 90.0:
	set(value):
		max_slope = value
		_queue_rebuild()

## Only grows in this water, where it is min_depth to max_depth deep. Leave empty to ignore water.
@export var water: MeshInstance3D:
	set(value):
		water = value
		_queue_rebuild()

@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:m") var min_depth: float = 0.0:
	set(value):
		min_depth = value
		_queue_rebuild()

@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:m") var max_depth: float = 0.5:
	set(value):
		max_depth = value
		_queue_rebuild()

## At 0 it is spread evenly. Higher values leave more open space between groups.
@export_range(0.0, 1.0, 0.01) var patchiness: float = 0.0:
	set(value):
		patchiness = value
		_queue_rebuild()

@export_range(1.0, 100.0, 0.5, "or_greater", "suffix:m") var patch_size: float = 14.0:
	set(value):
		patch_size = maxf(value, 0.1)
		_queue_rebuild()

@export_subgroup("Shooting Lanes")
## Keeps the way from the player to the target free at all of these spots.
@export var spots: ShootingSpots:
	set(value):
		if spots != null and spots.lanes_changed.is_connected(_queue_rebuild):
			spots.lanes_changed.disconnect(_queue_rebuild)
		spots = value
		if spots != null:
			spots.lanes_changed.connect(_queue_rebuild)
		_queue_rebuild()

## Free space to each side of a lane.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var lane_space: float = 4.0:
	set(value):
		lane_space = maxf(value, 0.0)
		_queue_rebuild()

## Free space behind the player, for the cameras. Behind the target it is half of this.
@export_range(0.0, 30.0, 0.1, "or_greater", "suffix:m") var room_behind: float = 6.0:
	set(value):
		room_behind = maxf(value, 0.0)
		_queue_rebuild()

@export_group("Trees")
@export_range(0.1, 3.0, 0.01, "or_greater") var min_scale: float = 0.8:
	set(value):
		min_scale = maxf(value, 0.01)
		_queue_rebuild()

@export_range(0.1, 3.0, 0.01, "or_greater") var max_scale: float = 1.2:
	set(value):
		max_scale = maxf(value, 0.01)
		_queue_rebuild()

@export var cast_shadows: bool = false:
	set(value):
		cast_shadows = value
		_queue_rebuild()

@export_group("Performance")
## Trees in one tile are drawn, hidden and switched in detail together. Smaller tiles save
## triangles but cost draw calls.
@export_range(5.0, 100.0, 1.0, "or_greater", "suffix:m") var tile_size: float = 30.0:
	set(value):
		tile_size = maxf(value, 1.0)
		_queue_rebuild()

## Tiles further away than this are hidden, for small things that can't be seen from there. 0 shows
## them at any distance.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:m") var view_distance: float = 0.0:
	set(value):
		view_distance = maxf(value, 0.0)
		_queue_rebuild()

const TRIES_PER_TREE := 40
## Distance over which the slope of the ground is measured, in meters.
const SLOPE_REACH := 0.75
## Heights above the ground at which rocks are looked for, in meters.
const AVOID_HEIGHTS: Array[float] = [0.2, 1.2]

var _tiles: Array[MultiMeshInstance3D] = []
var _rebuild_queued: bool = false
## The mesh of the ground, watched for a new bake.
var _ground_mesh: HeightfieldMesh
## From this node's space to that of the ground and back.
var _to_ground: Transform3D
var _from_ground: Transform3D
## The start and end of each lane to keep free.
var _lanes: PackedVector2Array = []
## The rocks and logs to avoid, only while spots are picked.
var _solids: SolidMap
## Which textures of the ground to keep off, counted from 0.
var _kept_off: PackedByteArray = []


func _ready() -> void:
	# Trees on uneven ground have to change when the patch is moved in the editor.
	set_notify_transform(Engine.is_editor_hint())
	_rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and ground != null:
		_queue_rebuild()


func _queue_rebuild() -> void:
	if _rebuild_queued or not is_node_ready():
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for tile in _tiles:
		tile.queue_free()
	_tiles.clear()
	_watch_ground()
	if _ground_mesh != null:
		_to_ground = ground.global_transform.affine_inverse() * global_transform
		_from_ground = _to_ground.affine_inverse()
	var meshes := _get_meshes()
	if meshes.is_empty():
		return

	# Every combination of tile and tree becomes one draw call.
	var groups: Dictionary[Vector3i, Array] = {}
	var random := RandomNumberGenerator.new()
	var picked := _pick_spots()
	for number in picked:
		var spot := picked[number]
		# From its own seed, so a tree stays the same when others around it come or go.
		random.seed = hash(Vector2i(layout_seed, number))
		var kind := random.randi_range(0, meshes.size() - 1)
		var tree_scale := random.randf_range(min_scale, max_scale)
		var tree_basis := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * tree_scale)
		if follow_slope and _ground_mesh != null:
			tree_basis = Basis(Quaternion(Vector3.UP, _get_normal(spot))) * tree_basis
		var key := Vector3i(floori(spot.x / tile_size), floori(spot.y / tile_size), kind)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(tree_basis, Vector3(spot.x, _get_lowest(spot, foot_size * tree_scale * 0.5) - sink, spot.y)))
	for key in groups:
		_add_tile(meshes[key.z], groups[key])


func _watch_ground() -> void:
	var mesh := ground.mesh as HeightfieldMesh if is_instance_valid(ground) else null
	if is_instance_valid(ground) and mesh == null:
		push_warning("%s: the ground has no HeightfieldMesh, so trees are planted flat." % name)
	if mesh == _ground_mesh:
		return
	if _ground_mesh != null:
		_ground_mesh.changed.disconnect(_queue_rebuild)
	_ground_mesh = mesh
	if _ground_mesh != null:
		_ground_mesh.changed.connect(_queue_rebuild)


## Height of the ground at a spot, relative to this node, or NAN where there is none. Neither the
## patch nor the ground may be tilted.
func _get_height(spot: Vector2) -> float:
	if _ground_mesh == null:
		return 0.0
	var point := _to_ground * Vector3(spot.x, 0.0, spot.y)
	point.y = _ground_mesh.get_height(point.x, point.z)
	return NAN if is_nan(point.y) else (_from_ground * point).y


## The lowest height of the ground at a spot and on a circle around it. Leaves out holes in the ground.
func _get_lowest(spot: Vector2, radius: float) -> float:
	var lowest := _get_height(spot)
	if radius <= 0.0:
		return lowest
	for i in 8:
		var height := _get_height(spot + Vector2.from_angle(TAU * i / 8.0) * radius)
		if not is_nan(height):
			lowest = minf(lowest, height)
	return lowest


## The way the ground faces at a spot, relative to this node.
func _get_normal(spot: Vector2) -> Vector3:
	var slope := Vector2.ZERO
	for axis in 2:
		var step := Vector2.ZERO
		step[axis] = SLOPE_REACH
		slope[axis] = (_get_height(spot + step) - _get_height(spot - step)) / (SLOPE_REACH * 2.0)
	# Next to a hole there is no slope to measure.
	return Vector3(-slope.x, 1.0, -slope.y).normalized() if slope.is_finite() else Vector3.UP


func _add_tile(mesh: Mesh, transforms: Array) -> void:
	# Around its own trees, since the detail level depends on how far away the tile is.
	var center := Vector3.ZERO
	for tree_transform: Transform3D in transforms:
		center += tree_transform.origin / transforms.size()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		var tree_transform: Transform3D = transforms[i]
		tree_transform.origin -= center
		multimesh.set_instance_transform(i, tree_transform)
	var tile := MultiMeshInstance3D.new()
	tile.multimesh = multimesh
	tile.position = center
	tile.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	tile.visibility_range_end = view_distance
	add_child(tile, false, Node.INTERNAL_MODE_BACK)
	_tiles.append(tile)


## Random spots that keep their distance from each other and fit the placement settings, by the number
## of the try that found them.
func _pick_spots() -> Dictionary[int, Vector2]:
	var picked: Dictionary[int, Vector2] = {}
	var random := RandomNumberGenerator.new()
	random.seed = layout_seed
	var textures := _find_textures(grows_on)
	if textures.is_empty() and not grows_on.is_empty():
		return picked
	var density := FastNoiseLite.new()
	density.seed = layout_seed
	density.frequency = 1.0 / patch_size
	_kept_off = _find_textures(keep_off)
	_solids = SolidMap.new() if not avoid.is_empty() else null
	for node in avoid:
		if is_instance_valid(node) and node.is_inside_tree():
			_solids.add_all(node, self)
	_lanes = spots.get_lanes(room_behind) if spots != null else PackedVector2Array()
	var line := _get_line()
	var cell_size := maxf(spacing, 0.01)
	# Only neighbouring cells can hold a spot that is too close.
	var cells: Dictionary[Vector2i, PackedVector2Array] = {}
	for i in count * TRIES_PER_TREE:
		if picked.size() == count:
			break
		var spot := Vector2(random.randf() - 0.5, random.randf() - 0.5)
		if line.is_empty():
			spot *= size
		else:
			var along := (spot.x + 0.5) * (line.size() - 1)
			var from := line[floori(along)]
			var way := line[ceili(along)] - from
			spot = from + way * (along - floorf(along)) + way.orthogonal().normalized() * spot.y * 2.0 * path_reach
		if absf(spot.x) < clearing.x * 0.5 and absf(spot.y) < clearing.y * 0.5:
			continue
		if patchiness > 0.0 and density.get_noise_2dv(spot) * 0.5 + 0.5 < patchiness:
			continue
		var cell := Vector2i((spot / cell_size).floor())
		if (spacing > 0.0 and _is_crowded(spot, cell, cells)) or not _can_grow(spot, textures):
			continue
		picked[i] = spot
		var neighbours: PackedVector2Array = cells.get(cell, PackedVector2Array())
		neighbours.append(spot)
		cells[cell] = neighbours
	_solids = null
	return picked


func _can_grow(spot: Vector2, textures: PackedByteArray) -> bool:
	if not textures.is_empty():
		var place := _to_ground * Vector3(spot.x, 0.0, spot.y)
		if not textures.has(_ground_mesh.get_texture_index(place.x, place.z)):
			return false
	var height := _get_height(spot)
	if is_nan(height):
		return false
	var point := global_transform * Vector3(spot.x, height, spot.y)
	if water != null:
		var depth := _get_depth(point)
		if is_nan(depth) or depth < min_depth or depth > max_depth:
			return false
	var flat_point := Vector2(point.x, point.z)
	for i in range(0, _lanes.size(), 2):
		var nearest := Geometry2D.get_closest_point_to_segment(flat_point, _lanes[i], _lanes[i + 1])
		if flat_point.distance_to(nearest) < lane_space:
			return false
	if max_slope < 90.0 and _get_normal(spot).y < cos(deg_to_rad(max_slope)):
		return false
	if not _kept_off.is_empty() and _is_close_to_texture(spot):
		return false
	if _solids != null:
		for above in AVOID_HEIGHTS:
			if _solids.is_near(point + Vector3.UP * above, avoid_space):
				return false
	return true


## Whether the ground shows one of the textures to keep off, somewhere around a spot.
func _is_close_to_texture(spot: Vector2) -> bool:
	for ring: float in [0.5, 1.0]:
		for i in 8:
			var beside := spot + Vector2.from_angle(TAU * i / 8.0) * keep_off_space * ring
			var place := _to_ground * Vector3(beside.x, 0.0, beside.y)
			if _kept_off.has(_ground_mesh.get_texture_index(place.x, place.z)):
				return true
	return false


## Points along the path about 1 m apart, seen from above, in this node's space.
func _get_line() -> PackedVector2Array:
	var line := PackedVector2Array()
	if path == null or path.curve == null or path.curve.point_count < 2:
		return line
	var to_patch := global_transform.affine_inverse() * path.global_transform
	var length := path.curve.get_baked_length()
	var steps := maxi(ceili(length), 1)
	for i in steps + 1:
		var point := to_patch * path.curve.sample_baked(length * i / steps)
		line.append(Vector2(point.x, point.z))
	return line


## How deep the water is above a point in world space, or NAN if there is none.
func _get_depth(point: Vector3) -> float:
	var mesh := water.mesh as HeightfieldMesh
	if mesh == null:
		return NAN
	var place := water.global_transform.affine_inverse() * point
	return mesh.get_height(place.x, place.z) - place.y


## Which textures of the ground's material are in the list, counted from 0.
func _find_textures(list: Array[Texture2D]) -> PackedByteArray:
	var found := PackedByteArray()
	if list.is_empty() or _ground_mesh == null:
		return found
	var material := _ground_mesh.material as ShaderMaterial
	for i in 4 if material != null else 0:
		if material.get_shader_parameter("albedo_%d" % (i + 1)) in list:
			found.append(i)
	if found.is_empty():
		push_warning("%s: the ground has none of the textures to grow on or to keep off." % name)
	return found


func _is_crowded(spot: Vector2, cell: Vector2i, cells: Dictionary[Vector2i, PackedVector2Array]) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			var others: PackedVector2Array = cells.get(cell + Vector2i(x, y), PackedVector2Array())
			for other in others:
				if spot.distance_squared_to(other) < spacing * spacing:
					return true
	return false


func _get_meshes() -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for scene in trees:
		if scene == null:
			continue
		var root := scene.instantiate()
		var tree := root as MeshInstance3D
		if tree != null and tree.mesh != null:
			meshes.append(tree.mesh)
		else:
			push_warning("%s: %s is not a tree model." % [name, scene.resource_path])
		root.free()
	return meshes
