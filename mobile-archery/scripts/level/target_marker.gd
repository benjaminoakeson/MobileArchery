@tool
class_name TargetMarker
extends Marker3D
## Where an extra target hangs at a stage, and which kind it is. Place it as a child of a ShootingSpot. The
## target is only there while that spot is picked, and always turns to the player.
##
## Unlike the main target, it keeps no lane free: plants and props around it stay, to hide it.

const NO_TARGET := "None"

## Which target hangs here.
@export var kind: String = NO_TARGET:
	set(value):
		kind = value
		update_configuration_warnings()
## The scenes to choose from. Set them in target_marker.tscn, so that every marker has the same ones.
@export var kinds: Array[PackedScene] = []:
	set(value):
		kinds = value
		notify_property_list_changed()
		update_configuration_warnings()

var _target: Node3D
## The scene that _target was made from.
var _target_scene: PackedScene


func _validate_property(property: Dictionary) -> void:
	if property.name == "kind":
		var names := PackedStringArray([NO_TARGET])
		for scene in kinds:
			if scene != null:
				names.append(_get_kind_name(scene))
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(names)


func has_target() -> bool:
	return kind != NO_TARGET


## Hangs the target here, facing a player who stands at this point.
func show_target(stand: Vector3) -> void:
	var scene := _find_scene()
	if scene == null:
		if has_target():
			push_warning("%s has no kind of target named %s." % [get_path(), kind])
		hide_target()
		return
	var way := Vector3(global_position.x - stand.x, 0.0, global_position.z - stand.z)
	if way.is_zero_approx():
		push_warning("%s is right above or below the player." % get_path())
		hide_target()
		return
	if _target == null or _target_scene != scene:
		hide_target()
		_target = scene.instantiate()
		_target_scene = scene
		# Without an owner, so the editor doesn't save it into the level.
		add_child(_target, false, Node.INTERNAL_MODE_BACK)
	# The front of a target is its +Z side.
	_target.global_transform = Transform3D(Basis.looking_at(way), global_position)


func hide_target() -> void:
	if _target == null:
		return
	# Out of the tree right away, so that no arrow can hit it any more.
	remove_child(_target)
	_target.queue_free()
	_target = null
	_target_scene = null


func _find_scene() -> PackedScene:
	for scene in kinds:
		if scene != null and _get_kind_name(scene) == kind:
			return scene
	return null


## Such as "Special Target" for special_target.tscn.
func _get_kind_name(scene: PackedScene) -> String:
	return scene.resource_path.get_file().get_basename().capitalize()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if has_target() and _find_scene() == null:
		warnings.append("There is no kind of target named %s." % kind)
	if is_inside_tree() and not get_parent() is ShootingSpot:
		warnings.append("Place this below a ShootingSpot, or its target never shows up.")
	return warnings
