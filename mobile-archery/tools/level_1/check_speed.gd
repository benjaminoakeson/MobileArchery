extends SceneTree
## How long the level takes to plant, and the shot preview per frame at every spot. On this computer, not on a phone.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const REPEATS := 20


func _initialize() -> void:
	await process_frame
	var level := (load(LEVEL) as PackedScene).instantiate()
	var start := Time.get_ticks_msec()
	root.add_child(level)
	await process_frame
	await process_frame
	print("| First frames after %d ms" % (Time.get_ticks_msec() - start))
	var total := 0
	var slowest := 0
	var slowest_name := ""
	for patch: TreePatch in level.find_children("*", "TreePatch", true, false):
		var began := Time.get_ticks_usec()
		patch._pick_spots()
		var spent := Time.get_ticks_usec() - began
		total += spent
		if spent > slowest:
			slowest = spent
			slowest_name = patch.name
	print("| Picking places for plants takes %d ms, %d of it for %s" % [total / 1000.0, slowest / 1000.0, slowest_name])
	var player: Player = level.get_node("Player")
	var system: ArrowSystem = level.get_node("ArrowSystem")
	var spots: ShootingSpots = level.get_node("Spots")
	for place in spots.get_spots():
		spots.spot = place.name
		await process_frame
		var shot := ShotData.new()
		player._set_up_shot(shot, 1.0, 0.0)
		var path := ShotPath.new()
		var began := Time.get_ticks_usec()
		for i in REPEATS:
			system.predict(shot, path)
		print("| Shot preview at %-14s %.2f ms" % [place.name, (Time.get_ticks_usec() - began) / 1000.0 / REPEATS])
	print("DONE")
	quit()
