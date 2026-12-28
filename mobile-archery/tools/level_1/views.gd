extends SceneTree
## Saves pictures of the level to output/views, and prints their draw calls and triangles.
## "spots" or names of spots: what the player sees there. "paths": along every path at eye level.
## "10,4,20:0,2,0": from the first point to the second. A third number is the field of view.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const FOLDER := "res://tools/level_1/output/views"
const PATHS := "res://tools/level_1/output/paths.json"
const STEP := 20.0
const LOOK_AHEAD := 13.0
const EYE_HEIGHT := 1.9

var _camera := Camera3D.new()
var _level: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	# "2/4" makes the third of four parts.
	var part := PackedFloat64Array([0, 1])
	if args.size() > 0 and args[-1].contains("/"):
		part = args[-1].split_floats("/")
		args.remove_at(args.size() - 1)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	root.size = Vector2i(540, 960)
	_level = (load(LEVEL) as PackedScene).instantiate()
	root.add_child(_level)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.far = 600.0
	root.add_child(_camera)
	for i in 6:
		await process_frame
	var spots: ShootingSpots = _level.get_node("Spots")
	var spot_names := spots.get_spots().map(func(spot: ShootingSpot) -> String: return spot.name)
	var views: Array[PackedStringArray] = []
	for arg in args:
		if arg == "spots":
			for spot: String in spot_names:
				views.append([spot])
		elif arg == "paths":
			views.append_array(_get_path_views())
		elif arg.contains(":"):
			views.append(["view_" + str(views.size() + 1), arg])
		elif spot_names.has(arg):
			views.append([arg])
		elif part[0] == 0:
			print("FOUND no spot called ", arg)
	for i in range(int(part[0]), views.size(), int(part[1])):
		if views[i].size() == 1:
			spots.spot = views[i][0]
			await _save("spot_" + views[i][0], _level.get_node("Player/PreviewCamera"))
			continue
		var values := views[i][1].split(":")
		var from := values[0].split_floats(",")
		var to := values[1].split_floats(",")
		_camera.fov = float(values[2]) if values.size() > 2 else 75.0
		_camera.look_at_from_position(Vector3(from[0], from[1], from[2]), Vector3(to[0], to[1], to[2]))
		await _save(views[i][0], _camera)
	print("DONE")
	quit()


func _get_path_views() -> Array[PackedStringArray]:
	var views: Array[PackedStringArray] = []
	var ground: HeightfieldMesh = (_level.get_node("Ground") as MeshInstance3D).mesh
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATHS))
	for path: String in paths:
		var curve := Curve3D.new()
		for point: Array in paths[path]:
			curve.add_point(Vector3(point[0], 0.0, point[1]))
		var at := 3.0
		while at < curve.get_baked_length() - LOOK_AHEAD:
			var from := curve.sample_baked(at)
			var to := curve.sample_baked(at + LOOK_AHEAD)
			from.y = ground.get_height(from.x, from.z) + EYE_HEIGHT
			to.y = ground.get_height(to.x, to.z) + EYE_HEIGHT * 0.5
			if not is_nan(from.y) and not is_nan(to.y):
				views.append(["%s_%03d" % [path, at], "%f,%f,%f:%f,%f,%f" % [from.x, from.y, from.z, to.x, to.y, to.z]])
			at += STEP
	return views


func _save(picture: String, camera: Camera3D) -> void:
	for i in 12:
		camera.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [FOLDER, picture])
	print("| %-20s %4d draw calls %7d triangles" % [
		picture,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	])
