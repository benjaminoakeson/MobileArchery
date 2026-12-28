extends SceneTree
## Shows what a change does to the planting. "save" before the change, "compare" after it.
## compare also says which Count keeps each patch as it was, without new plants at the end.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const SAVED := "res://tools/level_1/output/planting.json"
## Looks further than the count, to see what later tries would add.
const EXTRA := 3


func _initialize() -> void:
	var level := (load(LEVEL) as PackedScene).instantiate()
	root.add_child(level)
	await process_frame
	var is_saving := OS.get_cmdline_user_args().has("save")
	var saved: Dictionary = {}
	if not is_saving:
		if not FileAccess.file_exists(SAVED):
			print("| Nothing to compare with. Run `run.sh planting save` before the change.")
			print("DONE")
			return quit()
		saved = JSON.parse_string(FileAccess.get_file_as_string(SAVED))
	var picks: Dictionary[String, Dictionary] = {}
	var changed := 0
	for patch: TreePatch in level.find_children("*", "TreePatch", true, false):
		var path := str(level.get_path_to(patch))
		picks[path] = _pick(patch)
		if saved.has(path) and _compare(path, patch, saved[path]):
			changed += 1
	if is_saving:
		FileAccess.open(SAVED, FileAccess.WRITE).store_string(JSON.stringify(picks))
		print("| Saved the places of %d patches" % picks.size())
	else:
		for path: String in saved:
			if not picks.has(path):
				print("| ", path, ": is gone")
		print("| %d of %d patches changed" % [changed, picks.size()])
	print("DONE")
	quit()


## The places in the world, by the number of the try that found them.
func _pick(patch: TreePatch) -> Dictionary:
	var places := {}
	var picked := patch._pick_spots()
	for number in picked:
		var place := patch.global_transform * Vector3(picked[number].x, 0.0, picked[number].y)
		places[str(number)] = "%.2f, %.2f" % [place.x, place.z]
	return places


func _compare(path: String, patch: TreePatch, before: Dictionary) -> bool:
	var after := _pick(patch)
	var gone := before.keys().filter(func(number: String) -> bool: return after.get(number) != before[number])
	var added := after.keys().filter(func(number: String) -> bool: return not before.has(number))
	if gone.is_empty() and added.is_empty():
		return false
	var last := 0
	for number: String in before:
		last = maxi(last, int(number))
	patch.count *= EXTRA
	var kept := _pick(patch).keys().filter(func(number: String) -> bool: return int(number) <= last).size()
	var where: Array = gone.slice(0, 5).map(func(number: String) -> String: return before[number])
	print("| %s: %d gone, %d new. Count %d keeps the rest as it was%s" % [
		path, gone.size(), added.size(), kept, "" if where.is_empty() else ". Gone at " + "; ".join(where)
	])
	return true
