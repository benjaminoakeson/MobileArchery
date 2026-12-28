class_name SurfaceBody
extends StaticBody3D
## Lets cosmetic physics objects, such as currency and pieces of arrows, bump into an ArrowSurface.
## Place it as a child of the surface, without an offset. Arrows and scoring never use it.

@export var surface: ArrowSurface


func _ready() -> void:
	if surface == null:
		push_error("%s needs a surface." % get_path())
		return
	surface.physics_shapes_changed.connect(_rebuild)
	_rebuild()


## Adds a shape at a place in the surface's local space.
func add_shape(shape: Shape3D, place: Transform3D) -> void:
	var shape_owner := create_shape_owner(self)
	shape_owner_set_transform(shape_owner, place)
	shape_owner_add_shape(shape_owner, shape)


func _rebuild() -> void:
	for shape_owner in get_shape_owners():
		remove_shape_owner(shape_owner)
	surface.add_physics_shapes(self)
