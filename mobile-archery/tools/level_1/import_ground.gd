extends SceneTree
## Compares the maps in output/ with the terrain of level 1. With "write" it also imports them and bakes
## the ground and the water. It stops if the terrain was changed by hand since the last import, which it
## knows from last_import.txt.

const SCENE := "res://terrain/level_1_sculpt.tscn"
const DATA := "res://terrain/level_1"
const BAKED := "res://models/terrain"
const TOOLS := "res://tools/level_1"
const RECORD := TOOLS + "/last_import.txt"
const SIZE := 512
const CORNER := Vector3(-SIZE / 2.0, 0.0, -SIZE / 2.0)
## Smaller differences can't be seen.
const SAME_HEIGHT := 0.001
const SAME_PAINT := 0.02
const TEXTURE_COUNT := 32


func _initialize() -> void:
	var scene := (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var terrain: Terrain3D = scene.get_node("Terrain3D")
	# Without this the baker finds no textures when there is no window.
	terrain.assets = load("res://terrain/textures.tres")
	var data := terrain.data
	var old: Array[PackedByteArray] = [
		data.layered_to_image(Terrain3DRegion.TYPE_HEIGHT).get_data(),
		data.layered_to_image(Terrain3DRegion.TYPE_CONTROL).get_data(),
		data.layered_to_image(Terrain3DRegion.TYPE_COLOR).get_data(),
	]
	var new: Array[PackedByteArray] = []
	for map: String in ["height", "control", "color"]:
		new.append(FileAccess.get_file_as_bytes("%s/output/%s.raw" % [TOOLS, map]))
		if new[-1].size() != SIZE * SIZE * 4 or old[new.size() - 1].size() != new[-1].size():
			return _stop("The %s map is missing or has the wrong size. Run `run.sh ground` first." % map)
	var is_same := _compare(old, new)
	if is_same:
		_write_record(old)

	var args := OS.get_cmdline_user_args()
	if not args.has("write"):
		return _stop("Only compared, nothing was written.")
	if FileAccess.get_file_as_string(RECORD).strip_edges() != _get_mark(old) and not args.has("force"):
		return _stop(
			"STOPPED: the terrain was changed by hand since the last import, and writing would undo that. "
			+ "Bring those changes into the ground scripts first, or add `force` to give them up."
		)
	_back_up()
	var images: Array[Image] = [
		Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, new[0]),
		Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, new[1]),
		Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, new[2]),
	]
	data.import_images(images, CORNER, 0.0, 1.0)
	data.save_directory(DATA)
	_write_record(new)
	var baker: TerrainBaker = scene.get_node("TerrainBaker")
	var error := baker.bake()
	print("| Ground: ", error_string(error))
	if error == OK:
		var ground: HeightfieldMesh = load(baker.output_path)
		for water: WaterBaker in scene.find_children("*", "WaterBaker"):
			water.ground = ground
			print("| ", water.name, ": ", error_string(water.bake()))
	_stop("Imported.")


func _stop(message: String) -> void:
	print("| ", message)
	print("DONE")
	quit()


## Says where the new maps differ, in squares of 32 m. True if nobody could see a difference.
func _compare(old: Array[PackedByteArray], new: Array[PackedByteArray]) -> bool:
	var heights: Dictionary[Vector2i, float] = {}
	var paints: Dictionary[Vector2i, int] = {}
	var shades := 0
	for i in SIZE * SIZE:
		var at := i * 4
		@warning_ignore("integer_division")
		var square := Vector2i(i % SIZE / 32, i / SIZE / 32)
		var change := new[0].decode_float(at) - old[0].decode_float(at)
		if absf(change) > SAME_HEIGHT and absf(change) > absf(heights.get(square, 0.0)):
			heights[square] = change
		var before := old[1].decode_u32(at)
		var after := new[1].decode_u32(at)
		if before != after and _get_paint_change(before, after) > SAME_PAINT:
			paints[square] = paints.get(square, 0) + 1
		if old[2].decode_u32(at) != new[2].decode_u32(at):
			shades += 1
	if heights.is_empty() and paints.is_empty() and shades == 0:
		print("| The new maps are the same as the terrain in the project.")
		return true
	print("| Differences to the terrain in the project:")
	for z in range(0, SIZE, 32):
		for x in range(0, SIZE, 32):
			@warning_ignore("integer_division")
			var square := Vector2i(x / 32, z / 32)
			if heights.has(square) or paints.has(square):
				print("|   x %d to %d, z %d to %d: height up to %+.2f m, paint at %d points" % [
					x - 256, x - 224, z - 256, z - 224, heights.get(square, 0.0), paints.get(square, 0)
				])
	print("|   darkness at %d points" % shades)
	return false


func _get_paint_change(before: int, after: int) -> float:
	var change := PackedFloat32Array()
	change.resize(TEXTURE_COUNT)
	for part: Array in [[before, -1.0], [after, 1.0]]:
		var control: int = part[0]
		var over := ((control >> 14) & 255) / 255.0
		change[control >> 27] += (1.0 - over) * part[1]
		change[(control >> 22) & 31] += over * part[1]
	var largest := 0.0
	for share in change:
		largest = maxf(largest, absf(share))
	return largest


func _write_record(maps: Array[PackedByteArray]) -> void:
	FileAccess.open(RECORD, FileAccess.WRITE).store_line(_get_mark(maps))


func _get_mark(maps: Array[PackedByteArray]) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for map in maps:
		hash.update(map)
	return hash.finish().hex_encode()


## Keeps the terrain and the baked meshes as they were, in output/.
func _back_up() -> void:
	var folder := "%s/output/before_%s" % [TOOLS, Time.get_datetime_string_from_system().replace(":", "-")]
	for source: String in [DATA, BAKED]:
		var to := folder.path_join(source.get_file())
		DirAccess.make_dir_recursive_absolute(to)
		for file in DirAccess.get_files_at(source):
			if source == DATA or file.begins_with("level_1"):
				DirAccess.copy_absolute(source.path_join(file), to.path_join(file))
	print("| Kept the state from before in ", folder)
