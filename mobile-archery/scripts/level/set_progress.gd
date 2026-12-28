class_name SetProgress
extends Node
## Remembers which sets of stages the player has completed. Saved on the device every time it changes.
## A set can be played once the one before it is completed.

const SECTION := "progress"
const COMPLETED_KEY := "completed_sets"

@export var save_path: String = "user://progress.cfg"
## Makes every set playable, for testing. Does nothing in an exported release.
@export var unlock_all: bool = false

## Names of the completed sets.
var _completed: PackedStringArray = []


func _ready() -> void:
	_completed = SaveFile.read(save_path, SECTION, COMPLETED_KEY, PackedStringArray())


## Saves right away, so it can't be lost by leaving the app.
func complete(stage_set: StageSet) -> void:
	if is_completed(stage_set):
		return
	_completed.append(stage_set.name)
	SaveFile.write(save_path, SECTION, COMPLETED_KEY, _completed)


func is_completed(stage_set: StageSet) -> bool:
	return _completed.has(String(stage_set.name))


func is_unlocked(sets: Array[StageSet], index: int) -> bool:
	if index == 0 or (unlock_all and OS.is_debug_build()):
		return true
	# A completed set stays open, even if another one is put in front of it later.
	return is_completed(sets[index]) or is_completed(sets[index - 1])


## The set to go on with: the first one that isn't completed yet, or else the last one.
func get_next_index(sets: Array[StageSet]) -> int:
	for i in sets.size():
		if not is_completed(sets[i]):
			return i
	return maxi(sets.size() - 1, 0)
