@tool
extends "res://scripts/rocks/rock_import.gd"
## Imports logs, stumps and the footbridge like a rock, so arrows can hit them, but with the texture of
## the plants.


func _get_material_path() -> String:
	return "res://materials/plants/plants.tres"
