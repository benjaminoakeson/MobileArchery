class_name EquipmentPage
extends Control
## The page of the menu with everything the player has, one section for each slot.

## An item was pressed, to equip it.
signal chosen(item: EquipmentItem)

@export var sections: Array[EquipmentSection] = []


func _ready() -> void:
	for section in sections:
		section.chosen.connect(chosen.emit)


func show_equipment(equipment: Equipment) -> void:
	for section in sections:
		section.show_items(equipment.get_items(section.slot), equipment.get_equipped(section.slot))
