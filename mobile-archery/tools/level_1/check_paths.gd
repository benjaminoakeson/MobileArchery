extends SceneTree
## Follows the middle of every path and lists where the dirt is missing. Only bridges may interrupt it.
## Run `run.sh ground` first, it writes down where the paths are.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const PATHS := "res://tools/level_1/output/paths.json"
## Shorter ones are bits of bare rock that show in the path.
const SHORTEST_GAP := 3


func _initialize() -> void:
	var level := (load(LEVEL) as PackedScene).instantiate()
	root.add_child(level)
	await process_frame
	var ground: HeightfieldMesh = (level.get_node("Ground") as MeshInstance3D).mesh
	var material := ground.material as ShaderMaterial
	var dirt := -1
	for i in 4:
		if (material.get_shader_parameter("albedo_%d" % (i + 1)) as Texture2D).resource_path.contains("Dirt"):
			dirt = i
	var bridges := level.find_children("*ootbridge*", "", true, false)
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATHS))
	var length := 0
	for path: String in paths:
		var curve := Curve3D.new()
		for point: Array in paths[path]:
			curve.add_point(Vector3(point[0], 0.0, point[1]))
		if path == "Trail":
			curve = (level.get_node("Trail") as Path3D).curve
		var gap := PackedVector3Array()
		var end := floori(curve.get_baked_length())
		length += end
		for at in end + 1:
			var point := curve.sample_baked(at)
			if not _is_near(ground, point, dirt):
				gap.append(point)
			if gap.is_empty() or (at < end and gap[-1] == point):
				continue
			if gap.size() < SHORTEST_GAP:
				gap.clear()
				continue
			var middle := gap[floori(gap.size() / 2.0)]
			var is_bridge := bridges.any(func(bridge: Node3D) -> bool:
				return Vector2(bridge.global_position.x - middle.x, bridge.global_position.z - middle.z).length() < 6.0)
			print("%s: %s is missing %d m of dirt from %.0f, %.0f to %.0f, %.0f" % [
				"| Bridge" if is_bridge else "FOUND gap", path, gap.size(), gap[0].x, gap[0].z, gap[-1].x, gap[-1].z
			])
			gap.clear()
	print("| Followed %d paths, %d m" % [paths.size(), length])
	print("DONE")
	quit()


## The ground only has a point every 1.5 m, so this asks for all four around the place.
func _is_near(ground: HeightfieldMesh, point: Vector3, texture: int) -> bool:
	var half := ground.spacing * 0.5
	for x: float in [-half, half]:
		for z: float in [-half, half]:
			if ground.get_texture_index(point.x + x, point.z + z) == texture:
				return true
	return false
