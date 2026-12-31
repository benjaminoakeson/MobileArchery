@tool
extends "res://scripts/plants/wood_import.gd"
## Imports small or flat things like wood, but arrows fly through them and hit what is behind. For
## flowers, and for paint on a wall.


func _post_import(scene: Node) -> Object:
	var thing := super(scene) as MeshInstance3D
	if thing == null or not thing.mesh is HullMesh:
		return thing
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, thing.mesh.surface_get_arrays(0))
	mesh.surface_set_material(0, thing.mesh.surface_get_material(0))
	mesh.resource_name = thing.name
	thing.mesh = mesh
	return thing
