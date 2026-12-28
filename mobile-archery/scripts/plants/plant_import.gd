@tool
extends "res://scripts/trees/tree_import.gd"
## Imports undergrowth like a tree, but with its own texture. Set as the import script of the plants in
## models/plants, with Generate LODs turned off there.


func _get_material_path() -> String:
	return "res://materials/plants/plants.tres"


## Most plants come in patches that are wider than they are tall.
func _get_size(mesh: Mesh) -> float:
	return mesh.get_aabb().get_longest_axis_size()
