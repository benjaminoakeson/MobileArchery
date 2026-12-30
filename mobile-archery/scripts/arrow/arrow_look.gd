class_name ArrowLook
extends Resource
## What the parts of an arrow are made of. Works on every model that arrow.py builds, broken ones included.
## A part that is left empty looks like it does in the model.

## Names of the materials in the models.
const TIP := "Steel"
const SHAFT := "Carbon"
const VANES := "VaneBlue"
const TOP_VANE := "VaneWhite"

@export var tip: Material
@export var shaft: Material
## Two of the three vanes, and the nock.
@export var vanes: Material
## The vane that points up.
@export var top_vane: Material


## Changes all arrow models below a node.
func apply_to(node: Node) -> void:
	for child: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if child.mesh == null:
			continue
		for i in child.mesh.get_surface_count():
			var original := child.mesh.surface_get_material(i)
			if original == null:
				continue
			match original.resource_name:
				TIP:
					child.set_surface_override_material(i, tip)
				SHAFT:
					child.set_surface_override_material(i, shaft)
				VANES:
					child.set_surface_override_material(i, vanes)
				TOP_VANE:
					child.set_surface_override_material(i, top_vane)
