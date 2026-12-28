@tool
class_name HeightfieldTiles
extends Node3D
## Shows the tiles of a large HeightfieldMesh. Place it as a child of the ground, without an offset.

@export var ground: MeshInstance3D

var _mesh: HeightfieldMesh
var _tiles: Array[MeshInstance3D] = []


func _ready() -> void:
	if ground == null:
		push_error("%s needs a ground." % get_path())
		return
	_mesh = ground.mesh as HeightfieldMesh
	if _mesh == null:
		return
	if Engine.is_editor_hint():
		_mesh.changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for tile in _tiles:
		tile.queue_free()
	_tiles.clear()
	for mesh in _mesh.tiles:
		var tile := MeshInstance3D.new()
		tile.mesh = mesh
		tile.cast_shadow = ground.cast_shadow
		add_child(tile, false, Node.INTERNAL_MODE_BACK)
		_tiles.append(tile)
