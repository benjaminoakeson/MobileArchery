@tool
class_name ShootingSpot
extends Node3D
## A place in a level to shoot from, and where the target hangs for it. Place it as a child of
## ShootingSpots, which does the rest. In the editor, a line shows the way from the player to the target.
##
## Every TargetMarker below it hangs an extra target there, such as a special one.

## Where the middle of the target goes. The target always turns to the player.
@export var target_point: Node3D
## The player stands on the ground, whatever the height of this node is. This is for standing on
## something else, such as a rock or a bridge.
@export_range(0.0, 20.0, 0.05, "or_greater", "suffix:m") var height_above_ground: float = 0.0


## Where the player's feet are, in world space.
func get_stand_point(ground: MeshInstance3D) -> Vector3:
	var point := global_position
	var mesh := ground.mesh as HeightfieldMesh if is_instance_valid(ground) else null
	if mesh == null:
		return point + Vector3.UP * height_above_ground
	var place := ground.global_transform.affine_inverse() * point
	var height := mesh.get_height(place.x, place.z)
	if is_nan(height):
		return point + Vector3.UP * height_above_ground
	return ground.global_transform * Vector3(place.x, height, place.z) + Vector3.UP * height_above_ground


func get_target_point() -> Vector3:
	return target_point.global_position if is_instance_valid(target_point) else global_position


## The markers below this spot that have a target.
func get_target_markers() -> Array[TargetMarker]:
	var markers: Array[TargetMarker] = []
	for child in get_children():
		var marker := child as TargetMarker
		if marker != null and marker.has_target():
			markers.append(marker)
	return markers


## Hangs the extra targets of this spot, or takes them away.
func set_extra_targets_shown(is_shown: bool, ground: MeshInstance3D) -> void:
	for child in get_children():
		var marker := child as TargetMarker
		if marker == null:
			continue
		if is_shown:
			marker.show_target(get_stand_point(ground))
		else:
			marker.hide_target()


## The start and end of the way from the player to the main target, seen from above. It goes on for a bit
## at both ends, to leave room for the cameras. Extra targets have none, so that plants can hide them.
func get_lane(room_behind: float) -> PackedVector2Array:
	var from := Vector2(global_position.x, global_position.z)
	var target := get_target_point()
	var to := Vector2(target.x, target.z)
	var way := (to - from).normalized() * room_behind
	return [from - way, to + way * 0.5]


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if target_point != null else PackedStringArray(["Choose a target point."])
