class_name EquipmentItem
extends Resource
## Something the player can equip.

enum Slot { BOW, ARROWS, QUIVER }

## Saved on the device, so never change it once the game is out.
@export var id: StringName
@export var title: String
@export var slot := Slot.BOW
@export var picture: Texture2D
