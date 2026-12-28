class_name Equipment
extends Node
## What the player has, and which of it is equipped: always one item for each slot. Saved on the device
## every time it changes.

signal changed

const SECTION := "equipment"
const EQUIPPED_KEY := "equipped"

@export var save_path: String = "user://equipment.cfg"
## Everything the player has. The first one for a slot is equipped until another one is chosen.
@export var items: Array[EquipmentItem] = []

## Ids of the items that were chosen.
var _equipped: PackedStringArray = []


func _ready() -> void:
	for item in items:
		if item == null or item.id.is_empty():
			push_error("%s has an item that is empty or has no id." % get_path())
	_equipped = SaveFile.read(save_path, SECTION, EQUIPPED_KEY, PackedStringArray())


func get_items(slot: EquipmentItem.Slot) -> Array[EquipmentItem]:
	return items.filter(func(item: EquipmentItem) -> bool: return item != null and item.slot == slot)


## Returns null only if there is nothing for that slot.
func get_equipped(slot: EquipmentItem.Slot) -> EquipmentItem:
	var choices := get_items(slot)
	for item in choices:
		if _equipped.has(String(item.id)):
			return item
	return null if choices.is_empty() else choices[0]


## Takes the place of what was equipped in the same slot. Saves right away.
func equip(item: EquipmentItem) -> void:
	if not items.has(item) or get_equipped(item.slot) == item:
		return
	for other in get_items(item.slot):
		var index := _equipped.find(String(other.id))
		if index >= 0:
			_equipped.remove_at(index)
	_equipped.append(String(item.id))
	SaveFile.write(save_path, SECTION, EQUIPPED_KEY, _equipped)
	changed.emit()
