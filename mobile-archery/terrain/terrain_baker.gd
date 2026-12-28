@tool
class_name TerrainBaker
extends Node
## Turns ground sculpted with Terrain3D into a plain mesh for a level. Only for the editor: nothing
## in the terrain folder is part of the exported game. See documentation/terrain.md.

## The ground material has this many textures. The ones painted the most are used.
const TEXTURE_COUNT := 4
const GROUND_SHADER := preload("res://shaders/ground.gdshader")
## Terrain3D halves the scale of its textures in its own shader.
const TERRAIN_UV_SCALE := 0.5

@export var terrain: Terrain3D
## Where the ground is saved. Baking again updates it in every level that uses it.
@export_custom(PROPERTY_HINT_SAVE_FILE, "*.res") var output_path: String = ""
## The part to bake, as X and Z in meters. The player stands at 0, 0 and looks toward -Z.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var area: Rect2 = Rect2(-120.0, -250.0, 240.0, 260.0)
## Distance between two points of the ground. Doubling it leaves a quarter of the triangles.
@export_range(0.5, 8.0, 0.5, "suffix:m") var spacing: float = 2.0
## The ground is drawn in tiles of this many squares along each side, so only those in view cost
## anything. Use a multiple of 4, which lets tiles far away get simpler.
@export_range(8, 128, 4) var tile_squares: int = 48
@export_tool_button("Bake", "Bake") var bake_button: Callable = bake


func _ready() -> void:
	if Engine.is_editor_hint() and ResourceLoader.exists(output_path):
		_hide_baked_ground(load(output_path) as Mesh)


func bake() -> Error:
	var problem := _get_problem()
	if not problem.is_empty():
		push_error("%s: %s" % [name, problem])
		return ERR_UNCONFIGURED
	var is_new := not ResourceLoader.exists(output_path)
	# Changes the loaded resource instead of replacing it, so that open levels show the new ground.
	var mesh := HeightfieldMesh.new() if is_new else load(output_path) as HeightfieldMesh
	if mesh == null:
		push_error("%s: %s is something else, so it was not overwritten." % [name, output_path])
		return ERR_ALREADY_EXISTS

	var size := Vector2i((area.size / spacing).floor()) + Vector2i.ONE
	var heights := PackedFloat32Array()
	# At each point: the base texture, the one painted over it, and how much that one covers.
	var paints := PackedVector3Array()
	# In X: how dark the painted color is, such as inside a cave.
	var shades := PackedVector2Array()
	heights.resize(size.x * size.y)
	paints.resize(size.x * size.y)
	shades.resize(size.x * size.y)
	var hole_count := 0
	for z in size.y:
		for x in size.x:
			var index := z * size.x + x
			var point := Vector3(area.position.x + x * spacing, 0.0, area.position.y + z * spacing)
			# Terrain3D still gives a height inside a hole.
			var is_hole := terrain.data.get_control_hole(point)
			heights[index] = NAN if is_hole else terrain.data.get_height(point)
			if is_nan(heights[index]):
				hole_count += 1
			else:
				paints[index] = terrain.data.get_texture_id(point)
				shades[index].x = 1.0 - terrain.data.get_color(point).get_luminance()
	if hole_count == heights.size():
		push_error("%s: there is no terrain inside the area, so nothing was baked." % name)
		return ERR_DOES_NOT_EXIST
	var textures := _pick_textures(heights, paints)
	var colors := PackedColorArray()
	colors.resize(heights.size())
	for index in heights.size():
		colors[index] = _get_shares(paints[index], textures)

	mesh.build(area.position, spacing, size, heights, colors, _create_material(textures), shades, tile_squares)
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var error := ResourceSaver.save(mesh, output_path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("%s: could not save %s: %s" % [name, output_path, error_string(error)])
		return error
	if is_new:
		mesh.take_over_path(output_path)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(output_path)
		_hide_baked_ground(mesh)
	print("%s: baked %d triangles in %d tiles to %s. %d of %d points are holes or outside the terrain." % [
		name, mesh.get_triangle_count(), mesh.tiles.size(), output_path, hole_count, heights.size()
	])
	return OK


func _get_problem() -> String:
	if terrain == null or terrain.data == null:
		return "choose a Terrain3D node first."
	if not output_path.begins_with("res://") or output_path.get_extension() != "res":
		return "choose an output path that ends in .res first."
	if area.size.x < spacing or area.size.y < spacing:
		return "the area is too small."
	return ""


## The textures to use, from the most to the least painted.
func _pick_textures(heights: PackedFloat32Array, paints: PackedVector3Array) -> Array[int]:
	var amounts: Dictionary[int, float] = {}
	for index in heights.size():
		var paint := paints[index]
		if is_nan(heights[index]) or is_nan(paint.x):
			continue
		amounts[int(paint.x)] = amounts.get(int(paint.x), 0.0) + 1.0 - paint.z
		amounts[int(paint.y)] = amounts.get(int(paint.y), 0.0) + paint.z
	var textures: Array[int] = []
	for id: int in amounts:
		if amounts[id] > 0.0:
			textures.append(id)
	textures.sort_custom(func(a: int, b: int) -> bool: return amounts[a] > amounts[b])
	if textures.size() > TEXTURE_COUNT:
		push_warning("%s: ground can have %d textures, so the least painted ones became the main one: %s" % [
			name, TEXTURE_COUNT, ", ".join(textures.slice(TEXTURE_COUNT).map(_get_texture_name))
		])
		textures.resize(TEXTURE_COUNT)
	return textures


func _get_texture_name(id: int) -> String:
	var has_texture := terrain.assets != null and id < terrain.assets.get_texture_count()
	return terrain.assets.get_texture_asset(id).name if has_texture else str(id)


## How much of each picked texture a point shows. The sum is always 1.
func _get_shares(paint: Vector3, textures: Array[int]) -> Color:
	var shares := Color(0.0, 0.0, 0.0, 0.0)
	if is_nan(paint.x):
		shares[0] = 1.0
		return shares
	shares[maxi(textures.find(int(paint.x)), 0)] += 1.0 - paint.z
	shares[maxi(textures.find(int(paint.y)), 0)] += paint.z
	return shares


func _create_material(textures: Array[int]) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	var count := terrain.assets.get_texture_count() if terrain.assets != null else 0
	if count == 0:
		push_warning("%s: the terrain has no textures, so the ground will be white." % name)
	for i in textures.size():
		if textures[i] >= count:
			continue
		var texture := terrain.assets.get_texture_asset(textures[i])
		var number := i + 1
		material.set_shader_parameter("albedo_%d" % number, texture.albedo_texture)
		material.set_shader_parameter("normal_%d" % number, texture.normal_texture)
		material.set_shader_parameter("color_%d" % number, texture.albedo_color)
		material.set_shader_parameter("scale_%d" % number, texture.uv_scale * TERRAIN_UV_SCALE)
	return material


## A level placed next to the terrain, to see it while sculpting, shows the last bake in the same spot.
func _hide_baked_ground(mesh: Mesh) -> void:
	if owner == null or mesh == null:
		return
	for ground: MeshInstance3D in owner.find_children("*", "MeshInstance3D", true, false):
		if ground.mesh == mesh:
			ground.visible = false
