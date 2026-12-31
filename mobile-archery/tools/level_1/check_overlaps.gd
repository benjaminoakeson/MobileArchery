extends SceneTree
## Finds rocks, wood and plants that stand inside each other, on a path, in the water or in the air.
## Needs a renderer: without one, planted things have no positions. "2/6" checks the third of six parts.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const KINDS: Array[String] = ["Rocks", "Wood", "Trees", "Undergrowth"]
const WATERS: Array[String] = ["River", "UpperRiver", "Gorge", "HighStream"]
const CELL := 4.0
## These may stand on the path, have air below them, or be in the water.
const ON_PATH_ALLOWED: Array[String] = ["ootbridge", "Cliffs", "CliffFence", "Wall", "Rocks/Cave/", "CaveRock", "Torch", "Gate", "Crane"]
const IN_AIR_ALLOWED: Array[String] = ["ootbridge", "Rocks/Cave/", "CaveRock", "Fence", "Arch", "Props", "MillWheel"]
const IN_WATER_ALLOWED: Array[String] = ["ootbridge", "RopeBridge", "Rowboat", "MillWheel"]
## Everything with the same one of these in its path belongs together, so its wood may touch its stone.
const BUILDINGS: Array[String] = ["Mill", "Shrine", "Basin"]
const IN_AIR_FROM := 0.06


class Item:
	var kind: String
	var path: String
	var name: String
	var mesh: Mesh
	var hull: HullMesh
	var place: Transform3D
	var to_local: Transform3D
	var radius: float
	var box: AABB


var _ground: HeightfieldMesh
var _dirt: int = -1
var _waters: Array[HeightfieldMesh] = []
var _items: Array[Item] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


func _initialize() -> void:
	var level := (load(LEVEL) as PackedScene).instantiate()
	root.add_child(level)
	await process_frame
	await process_frame
	_ground = (level.get_node("Ground") as MeshInstance3D).mesh
	var material := _ground.material as ShaderMaterial
	for i in 4:
		if (material.get_shader_parameter("albedo_%d" % (i + 1)) as Texture2D).resource_path.contains("Dirt"):
			_dirt = i
	for water in WATERS:
		_waters.append((level.get_node(water) as MeshInstance3D).mesh)
	for kind in KINDS:
		var top := level.get_node(kind)
		for node: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
			if node.mesh is ArrayMesh:
				_add(kind, str(level.get_path_to(node)), node.mesh, node.global_transform)
		for node: MultiMeshInstance3D in top.find_children("*", "MultiMeshInstance3D", true, false):
			var path := str(level.get_path_to(node.get_parent()))
			for i in node.multimesh.instance_count:
				var place := node.global_transform * node.multimesh.get_instance_transform(i)
				_add(kind, path, node.multimesh.mesh, place)
	var args := OS.get_cmdline_user_args()
	var part := args[0].split_floats("/") if args.size() > 0 else PackedFloat64Array([0, 1])
	for i in range(int(part[0]), _items.size(), int(part[1])):
		_check(i)
	print("DONE")
	quit()


func _add(kind: String, path: String, mesh: Mesh, place: Transform3D) -> void:
	var item := Item.new()
	item.kind = kind
	item.path = path
	item.name = mesh.resource_name if mesh.resource_name != "" else mesh.resource_path.get_file()
	item.mesh = mesh
	item.hull = mesh as HullMesh
	item.place = place
	item.to_local = place.affine_inverse()
	var size := place.basis.get_scale().x
	var box := mesh.get_aabb()
	item.radius = (0.25 if kind == "Undergrowth" else 0.3) * size
	if item.hull != null:
		item.radius = maxf(box.size.x, box.size.z) * 0.5 * size
	item.box = place * box
	_items.append(item)
	if item.hull == null:
		return
	for x in range(floori(item.box.position.x / CELL), floori(item.box.end.x / CELL) + 1):
		for z in range(floori(item.box.position.z / CELL), floori(item.box.end.z / CELL) + 1):
			var ids: PackedInt32Array = _cells.get(Vector2i(x, z), PackedInt32Array())
			ids.append(_items.size() - 1)
			_cells[Vector2i(x, z)] = ids


## The first rock or piece of wood that the point is in, or closer to than the margin.
func _find_around(point: Vector3, kind: String, except: int, margin: float = 0.0) -> Item:
	var cell := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	for id: int in _cells.get(cell, PackedInt32Array()):
		var item := _items[id]
		if id == except or item.kind != kind or not item.box.grow(0.5).has_point(point):
			continue
		var local := item.to_local * point
		var start := 0
		for end in item.hull.block_ends:
			var outside := -INF
			for i in range(start, end):
				var side := item.hull.sides[i]
				outside = maxf(outside, side.x * local.x + side.y * local.y + side.z * local.z - side.w)
				if outside > margin:
					break
			if outside <= margin:
				return item
			start = end
	return null


func _check(id: int) -> void:
	var item := _items[id]
	var at := item.place.origin
	var ground_height := _ground.get_height(at.x, at.z)
	var base := at.y if is_nan(ground_height) else ground_height
	match item.kind:
		"Wood":
			_check_wood(id)
		"Trees":
			_check_plant(id, base, [0.15, 0.6, 1.2], item.radius)
		"Undergrowth":
			_check_plant(id, base, [0.08], 0.0)
	if not _is_any_in(ON_PATH_ALLOWED, item.path):
		_check_path(id)
	if (item.kind == "Trees" or item.kind == "Wood") and not _is_any_in(IN_WATER_ALLOWED, item.path):
		for water in _waters:
			var level := water.get_height(at.x, at.z)
			if not is_nan(level) and level > base + 0.05:
				_note("in the water", id, "%.2f m deep" % (level - base))
	if item.hull != null and not _is_any_in(IN_AIR_ALLOWED, item.path):
		_check_air(id)


func _check_wood(id: int) -> void:
	var points: PackedVector3Array = _items[id].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var seen := 0
	var hidden := 0
	var rock: Item = null
	for i in range(0, points.size(), 3):
		var point := _items[id].place * points[i]
		var height := _ground.get_height(point.x, point.z)
		if is_nan(height) or point.y < height:
			continue
		seen += 1
		var around := _find_around(point, "Rocks", id)
		if around != null and not _is_same_building(around.path, _items[id].path):
			hidden += 1
			rock = around
	if rock != null:
		_note("inside a rock", id, "%d%% in %s" % [roundi(100.0 * hidden / seen), rock.path])


func _check_plant(id: int, base: float, heights: Array[float], margin: float) -> void:
	var at := _items[id].place.origin
	for height in heights:
		for kind: String in ["Rocks", "Wood"]:
			var around := _find_around(Vector3(at.x, base + height, at.z), kind, id, margin)
			if around != null:
				_note("inside a rock" if kind == "Rocks" else "inside wood", id, "in " + around.path)
				return


## How much of its footprint lies on dirt: the middle and two rings around it.
func _check_path(id: int) -> void:
	var on := 0
	for i in 17:
		var out := Vector3.ZERO if i == 16 else Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var point := _items[id].place.origin + out * _items[id].radius * (0.9 if i < 8 else 0.45)
		if _ground.get_texture_index(point.x, point.z) == _dirt:
			on += 1
	if on > 0 and (_items[id].kind != "Wood" or _touches_path(id)):
		_note("on a path", id, "%d%% of it" % roundi(100.0 * on / 17.0))


## The circle above is larger than most things, so this looks at their real points near the ground.
func _touches_path(id: int) -> bool:
	if _items[id].mesh == null:
		return true
	for point: Vector3 in _items[id].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		point = _items[id].place * point
		if (
			absf(point.y - _ground.get_height(point.x, point.z)) < 1.0
			and _ground.get_texture_index(point.x, point.z) == _dirt
		):
			return true
	return false


## Compares the underside, seen from below, with the ground.
func _check_air(id: int) -> void:
	var item := _items[id]
	var worst := 0.0
	for i in 12:
		for part: float in [0.55, 0.8]:
			var point := item.place.origin + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * item.radius * part
			var height := _ground.get_height(point.x, point.z)
			if is_nan(height):
				continue
			var from := Vector3(point.x, height - 12.0, point.z)
			var to := Vector3(point.x, height + 6.0, point.z)
			var hit := item.hull.cast(item.to_local * from, item.to_local * to)
			if hit == INF:
				continue
			var gap := lerpf(from.y, to.y, hit) - height
			if gap > worst and _find_around(Vector3(point.x, height + gap * 0.5, point.z), "Rocks", id) == null:
				worst = gap
	if worst > IN_AIR_FROM:
		_note("in the air", id, "%.2f m" % worst)


func _is_same_building(one: String, other: String) -> bool:
	for building in BUILDINGS:
		if one.contains(building) and other.contains(building):
			return true
	return false


func _is_any_in(parts: Array[String], path: String) -> bool:
	return parts.any(func(part: String) -> bool: return path.contains(part))


func _note(what: String, id: int, more: String) -> void:
	var item := _items[id]
	var at := item.place.origin
	print("FOUND %s: %s (%s) at %.1f, %.1f, %.1f, %s" % [what, item.path, item.name, at.x, at.y, at.z, more])
