class_name EquipmentPage
extends Control
## The page of the menu with everything the player has, one section for each slot.

## An item was pressed, to equip it.
signal chosen(item: EquipmentItem)

@export var sections: Array[EquipmentSection] = []
## Shows how the equipped bow shoots.
@export var bow_panel: BowStatsPanel
## Shows what the equipped arrows do.
@export var arrow_panel: ArrowStatsPanel


func _ready() -> void:
	if bow_panel == null or arrow_panel == null:
		push_error("%s needs a panel for the bow and for the arrows." % get_path())
	for section in sections:
		section.chosen.connect(chosen.emit)


func show_equipment(equipment: Equipment) -> void:
	for section in sections:
		section.show_items(equipment.get_items(section.slot), equipment.get_equipped(section.slot))
	if bow_panel != null:
		bow_panel.show_bow(equipment.get_equipped(EquipmentItem.Slot.BOW) as BowItem)
	if arrow_panel != null:
		arrow_panel.show_arrows(equipment.get_equipped(EquipmentItem.Slot.ARROWS) as ArrowItem)
