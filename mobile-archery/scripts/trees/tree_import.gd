@tool
extends EditorScenePostImport
## Turns the detail levels in a tree model into one mesh that switches between them on its own.
## Set as the import script of every model in models/trees, with Generate LODs turned off there.
##
## Godot picks the level from the size on screen, so zooming in brings back the detail, which
## distance based switching would not.

const MATERIAL_PATH := "res://materials/trees/tree.tres"
const LOD_SUFFIX := "_LOD"
## A level is used once the tree is shorter than this on screen, in pixels, with the default mesh
## LOD threshold of 1 pixel. The first entry belongs to LOD1.
const LOD_SCREEN_HEIGHTS: Array[float] = [420.0, 130.0]
## Room for the wind, so a tree at the edge of the screen isn't hidden too early.
const WIND_MARGIN := 0.2


func _post_import(scene: Node) -> Object:
	var levels: Array[Mesh] = []
	levels.resize(LOD_SCREEN_HEIGHTS.size() + 1)
	for child: Node in scene.find_children("*%s*" % LOD_SUFFIX, "MeshInstance3D", true, false):
		var level := String(child.name).get_slice(LOD_SUFFIX, 1).to_int()
		if level < levels.size():
			levels[level] = (child as MeshInstance3D).mesh
	if levels.has(null):
		push_error("%s needs a mesh for each of its %d detail levels." % [get_source_file(), levels.size()])
		return scene

	var tree := MeshInstance3D.new()
	tree.name = get_source_file().get_file().get_basename().to_pascal_case()
	tree.mesh = _merge(levels)
	tree.mesh.resource_name = tree.name
	return tree


func _get_material_path() -> String:
	return MATERIAL_PATH


## What has to be smaller on screen than LOD_SCREEN_HEIGHTS for the next level.
func _get_size(mesh: Mesh) -> float:
	return mesh.get_aabb().end.y


## All levels share one vertex buffer; each has its own list of triangles.
func _merge(levels: Array[Mesh]) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var offsets := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var lods := {}
	var height := _get_size(levels[0])
	for level in levels.size():
		var arrays := levels[level].surface_get_arrays(0)
		var first := vertices.size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		offsets.append_array(arrays[Mesh.ARRAY_TEX_UV2])
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
		var level_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in level_indices.size():
			level_indices[i] += first
		if level == 0:
			indices = level_indices
		else:
			lods[height / LOD_SCREEN_HEIGHTS[level - 1]] = level_indices

	var merged: Array = []
	merged.resize(Mesh.ARRAY_MAX)
	merged[Mesh.ARRAY_VERTEX] = vertices
	merged[Mesh.ARRAY_NORMAL] = normals
	merged[Mesh.ARRAY_TEX_UV] = uvs
	merged[Mesh.ARRAY_TEX_UV2] = offsets
	merged[Mesh.ARRAY_COLOR] = colors
	merged[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged, [], lods)
	mesh.surface_set_material(0, load(_get_material_path()) as Material)
	# The shader unfolds the leaf cards, so the mesh itself is smaller than what is drawn.
	var reach := 0.0
	for offset in offsets:
		reach = maxf(reach, offset.length())
	mesh.custom_aabb = mesh.get_aabb().grow(reach + WIND_MARGIN)
	return mesh
