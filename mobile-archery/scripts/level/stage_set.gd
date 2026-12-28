@tool
class_name StageSet
extends Node
## Stages that are played one after the other, each a place to shoot from with its own target. Place it
## as a child of the level's Sets node. The sets are played in the order they have there.
##
## Progress is saved under the name of this node, so renaming it locks the next set again.

## Shown to the player. Leave empty to use the name of this node.
@export var title: String = ""
## In the order they are played.
@export var stages: Array[ShootingSpot] = []:
	set(value):
		stages = value
		update_configuration_warnings()


func get_title() -> String:
	return String(name) if title.is_empty() else title


func _get_configuration_warnings() -> PackedStringArray:
	if stages.is_empty() or stages.has(null):
		return PackedStringArray(["Choose a shooting spot for every stage."])
	return PackedStringArray()
