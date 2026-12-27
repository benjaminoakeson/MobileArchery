class_name SurfaceBody
extends StaticBody3D
## Lets cosmetic physics objects, such as currency, bump into an ArrowSurface. Place it as a child of
## the surface, without an offset. Arrows and scoring never use it.

@export var surface: ArrowSurface


func _ready() -> void:
	var shape := surface.create_physics_shape() if surface != null else null
	if shape == null:
		push_error("%s needs a surface with a physics shape." % get_path())
		return
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
