extends SceneTree
## Checks that nothing stands between a shooting spot and its target: straight, up to 1 m higher in the
## middle, and up to 0.6 m beside the target. Needs a renderer because of the planted rocks and trees.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const EYE_HEIGHT := 1.5


func _initialize() -> void:
	var level := (load(LEVEL) as PackedScene).instantiate()
	root.add_child(level)
	await process_frame
	await process_frame
	var target := level.get_node("MainTarget")
	var ground: MeshInstance3D = level.get_node("Ground")
	var surfaces: Array[ArrowSurface] = []
	for surface in ArrowSurface.active:
		if not target.is_ancestor_of(surface):
			surfaces.append(surface)
	var blocked := 0
	var spots := (level.get_node("Spots") as ShootingSpots).get_spots()
	for spot in spots:
		var from := spot.get_stand_point(ground) + Vector3.UP * EYE_HEIGHT
		var to := spot.get_target_point()
		var side := (to - from).cross(Vector3.UP).normalized()
		var in_the_way: Dictionary[String, bool] = {}
		for lift: float in [0.0, 0.5, 1.0]:
			for aside: float in [-0.6, 0.0, 0.6]:
				var end := to + side * aside
				var middle := (from + end) * 0.5 + Vector3.UP * lift
				for surface in surfaces:
					if surface.cast(from, middle) <= 1.0 or surface.cast(middle, end) <= 1.0:
						in_the_way[str(level.get_path_to(surface))] = true
		if not in_the_way.is_empty():
			blocked += 1
			print("FOUND blocked lane: ", spot.name, " by ", ", ".join(in_the_way.keys()))
	print("| %d of %d lanes are clear, tested against %d surfaces" % [spots.size() - blocked, spots.size(), surfaces.size()])
	print("DONE")
	quit()
