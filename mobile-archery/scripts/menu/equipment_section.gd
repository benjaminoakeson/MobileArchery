class_name EquipmentSection
extends Control
## Shows everything the player has for one slot, in rows of cards. The rest of the last row is filled up with
## empty places.

signal chosen(item: EquipmentItem)

@export var slot := EquipmentItem.Slot.BOW
@export var title: String:
	set(value):
		title = value
		if title_label != null:
			title_label.text = title
@export var title_label: Label
@export var grid: GridContainer
## Needs an EquipmentCard as its root.
@export var card_scene: PackedScene
@export var empty_scene: PackedScene

var _cards: Array[EquipmentCard] = []


func _ready() -> void:
	if title_label == null or grid == null or card_scene == null or empty_scene == null:
		push_error("%s is missing parts." % get_path())
		return
	title_label.text = title


func show_items(items: Array[EquipmentItem], equipped: EquipmentItem) -> void:
	if _cards.size() != items.size():
		_create_cards(items.size())
	for i in _cards.size():
		_cards[i].show_item(items[i], items[i] == equipped)


func _create_cards(count: int) -> void:
	_cards.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for i in count:
		var card := card_scene.instantiate() as EquipmentCard
		if card == null:
			push_error("%s needs a scene with an EquipmentCard as its root." % get_path())
			return
		card.pressed.connect(_on_card_pressed.bind(card))
		grid.add_child(card)
		_cards.append(card)
	var rows := maxi(ceili(float(count) / grid.columns), 1)
	for i in rows * grid.columns - count:
		grid.add_child(empty_scene.instantiate())


func _on_card_pressed(card: EquipmentCard) -> void:
	chosen.emit(card.item)
