class_name EquipmentCard
extends Button
## Shows one item. Pressing it chooses that item.

@export var picture: TextureRect
@export var title_label: Label
## Only visible on the item that is equipped.
@export var equipped_label: Label

@export_group("Look")
## From the theme.
@export var normal_look: StringName = &"ItemCard"
@export var equipped_look: StringName = &"EquippedCard"

var item: EquipmentItem


func _ready() -> void:
	if picture == null or title_label == null or equipped_label == null:
		push_error("%s is missing parts." % get_path())


func show_item(new_item: EquipmentItem, is_equipped: bool) -> void:
	item = new_item
	picture.texture = item.picture
	title_label.text = item.title
	# Keeps its place, so that all titles line up.
	equipped_label.modulate.a = 1.0 if is_equipped else 0.0
	theme_type_variation = equipped_look if is_equipped else normal_look
