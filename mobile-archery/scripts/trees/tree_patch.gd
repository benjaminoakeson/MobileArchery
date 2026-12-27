@tool
class_name TreePatch
extends Node3D
## Plants many trees over an area, drawn in as few draw calls as possible. Purely visual.
##
## The area is centered on this node, with the ground at its height. It is split into tiles, so
## that trees off screen are skipped and far ones use less detail. The same settings always give
## the same trees.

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

## Least distance between two trunks. If the area gets full, fewer trees are planted.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var spacing: float = 2.5:
	set(value):
		spacing = maxf(value, 0.0)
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

const TRIES_PER_TREE := 12

var _tiles: Array[MultiMeshInstance3D] = []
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
	for tile in _tiles:
		tile.queue_free()
	_tiles.clear()
	var meshes := _get_meshes()
	if meshes.is_empty():
		return

	# Every combination of tile and tree becomes one draw call.
	var groups: Dictionary[Vector3i, Array] = {}
	var random := RandomNumberGenerator.new()
	random.seed = layout_seed
	for spot in _pick_spots(random):
		var kind := random.randi_range(0, meshes.size() - 1)
		var tree_scale := random.randf_range(min_scale, max_scale)
		var tree_basis := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * tree_scale)
		var key := Vector3i(floori(spot.x / tile_size), floori(spot.y / tile_size), kind)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(tree_basis, Vector3(spot.x, 0.0, spot.y)))
	for key in groups:
		_add_tile(meshes[key.z], groups[key])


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
	add_child(tile, false, Node.INTERNAL_MODE_BACK)
	_tiles.append(tile)


## Random spots that keep their distance from each other and from the clearing.
func _pick_spots(random: RandomNumberGenerator) -> PackedVector2Array:
	var spots := PackedVector2Array()
	var cell_size := maxf(spacing, 0.01)
	# Only neighbouring cells can hold a spot that is too close.
	var cells: Dictionary[Vector2i, PackedVector2Array] = {}
	for i in count * TRIES_PER_TREE:
		if spots.size() == count:
			break
		var spot := Vector2(random.randf() - 0.5, random.randf() - 0.5) * size
		if absf(spot.x) < clearing.x * 0.5 and absf(spot.y) < clearing.y * 0.5:
			continue
		var cell := Vector2i((spot / cell_size).floor())
		if _is_crowded(spot, cell, cells):
			continue
		spots.append(spot)
		var neighbours: PackedVector2Array = cells.get(cell, PackedVector2Array())
		neighbours.append(spot)
		cells[cell] = neighbours
	return spots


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
