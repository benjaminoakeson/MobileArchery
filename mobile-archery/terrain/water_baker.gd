@tool
class_name WaterBaker
extends Node
## Fills the baked ground with water along a course, and saves it as a mesh for a level. Water appears
## wherever the ground is lower than the course, so the shore always fits. Only for the editor, like
## TerrainBaker. See documentation/level_building.md.

## Depths are stored in a color channel, from -DEPTH_RANGE to DEPTH_RANGE meters. The shader has to
## use the same range.
const DEPTH_RANGE := 2.0
const DRY := NAN

## Runs down the middle of the water, in the direction it flows. Its height is the water level. Above a
## waterfall it ends at the edge of the cliff, and the water never reaches further than that.
@export var course: Path3D
## The ground from a TerrainBaker. Bake that first.
@export var ground: HeightfieldMesh
## Where the water is saved. Baking again updates it in every level that uses it.
@export_custom(PROPERTY_HINT_SAVE_FILE, "*.res") var output_path: String = ""
@export var material: Material
## No water further from the course than this, so it stays out of other low places.
@export_range(1.0, 60.0, 0.5, "or_greater", "suffix:m") var max_reach: float = 16.0

@export_group("Churn")
## Water around this is white, such as below a waterfall. Leave empty for none.
@export var churn: Node3D
@export_range(0.5, 40.0, 0.5, "or_greater", "suffix:m") var churn_radius: float = 7.0

@export_tool_button("Bake", "Bake") var bake_button: Callable = bake


func bake() -> Error:
	var problem := _get_problem()
	if not problem.is_empty():
		push_error("%s: %s" % [name, problem])
		return ERR_UNCONFIGURED
	var is_new := not ResourceLoader.exists(output_path)
	# Changes the loaded resource instead of replacing it, so that open levels show the new water.
	var mesh := HeightfieldMesh.new() if is_new else load(output_path) as HeightfieldMesh
	if mesh == null:
		push_error("%s: %s is something else, so it was not overwritten." % [name, output_path])
		return ERR_ALREADY_EXISTS

	# Uses the points of the ground, so the depth is exact everywhere and not only at the points.
	var levels := PackedFloat32Array()
	var places := PackedVector2Array()
	var wet_area := _find_water(levels, places)
	if not wet_area.has_area():
		push_error("%s: the ground is nowhere lower than the course, so nothing was baked." % name)
		return ERR_DOES_NOT_EXIST
	_build(mesh, wet_area, levels, places)

	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var error := ResourceSaver.save(mesh, output_path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("%s: could not save %s: %s" % [name, output_path, error_string(error)])
		return error
	if is_new:
		mesh.take_over_path(output_path)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(output_path)
	print("%s: baked %d triangles to %s." % [
		name, mesh.get_triangle_count(), output_path
	])
	return OK


func _get_problem() -> String:
	if course == null or course.curve == null or course.curve.point_count < 2:
		return "choose a course with at least two points first."
	if ground == null or ground.heights.is_empty():
		return "choose a baked ground first."
	if not output_path.begins_with("res://") or output_path.get_extension() != "res":
		return "choose an output path that ends in .res first."
	return ""


## Finds the water level at each point of the ground, or DRY, and its place in the river: meters to the
## side of the course and along it. Returns the part of the grid that has water.
func _find_water(levels: PackedFloat32Array, places: PackedVector2Array) -> Rect2i:
	var size := ground.size
	levels.resize(size.x * size.y)
	levels.fill(DRY)
	places.resize(size.x * size.y)
	# The nearest place on the course is looked up from above, whatever the heights are.
	var flat := Curve3D.new()
	for i in course.curve.point_count:
		flat.add_point(
			_flatten(course.curve.get_point_position(i)),
			_flatten(course.curve.get_point_in(i)), _flatten(course.curve.get_point_out(i))
		)
	var length := flat.get_baked_length()
	var stretch := course.curve.get_baked_length() / length
	var wet := PackedByteArray()
	wet.resize(size.x * size.y)
	var beyond := PackedByteArray()
	beyond.resize(size.x * size.y)
	var course_levels := PackedFloat32Array()
	course_levels.resize(size.x * size.y)
	for z in size.y:
		for x in size.x:
			var index := z * size.x + x
			var point := _flatten(course.to_local(_get_point(x, z)))
			var along := flat.get_closest_offset(point)
			var middle := flat.sample_baked(along)
			var way := point - middle
			course_levels[index] = course.to_global(course.curve.sample_baked(along * stretch, true)).y
			var direction := flat.sample_baked(minf(along + 0.5, length)) - flat.sample_baked(maxf(along - 0.5, 0.0))
			places[index] = Vector2(way.length() * signf(direction.cross(way).y), along)
			# The water ends straight across the ends of the course.
			var is_past_end := along <= 0.0 or along >= length
			beyond[index] = int(along >= length)
			if way.length() <= max_reach and not is_past_end:
				wet[index] = int(ground.heights[index] < course_levels[index])

	# A square with one wet corner is drawn whole, so the water runs on below the shore.
	var area := Rect2i()
	for z in size.y - 1:
		for x in size.x - 1:
			var first := z * size.x + x
			if wet[first] + wet[first + 1] + wet[first + size.x] + wet[first + size.x + 1] == 0:
				continue
			# Would stick out over the edge of a waterfall.
			if beyond[first] + beyond[first + 1] + beyond[first + size.x] + beyond[first + size.x + 1] > 0:
				continue
			for index: int in [first, first + 1, first + size.x, first + size.x + 1]:
				levels[index] = course_levels[index]
			var square := Rect2i(x, z, 2, 2)
			area = area.merge(square) if area.has_area() else square
	return area


func _build(mesh: HeightfieldMesh, area: Rect2i, levels: PackedFloat32Array, places: PackedVector2Array) -> void:
	var heights := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var index := z * ground.size.x + x
			var level := levels[index]
			heights.append(level)
			uvs.append(places[index])
			if is_nan(level):
				colors.append(Color.BLACK)
				continue
			var depth := clampf((level - ground.heights[index]) / DEPTH_RANGE, -1.0, 1.0)
			colors.append(Color(depth * 0.5 + 0.5, _get_churn(_get_point(x, z)), 0.0))
	var corner := ground.corner + Vector2(area.position) * ground.spacing
	mesh.build(corner, ground.spacing, area.size, heights, colors, material, uvs)


func _get_churn(point: Vector3) -> float:
	if churn == null:
		return 0.0
	return 1.0 - smoothstep(0.35, 1.0, _flatten(point - churn.global_position).length() / churn_radius)


func _get_point(x: int, z: int) -> Vector3:
	return Vector3(ground.corner.x + x * ground.spacing, 0.0, ground.corner.y + z * ground.spacing)


func _flatten(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
