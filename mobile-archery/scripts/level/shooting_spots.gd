@tool
class_name ShootingSpots
extends Node3D
## The places in a level to shoot from: every ShootingSpot below this node. Picking one moves the
## player and the target there. In the editor, moving the picked spot takes them along, and every shot
## shows as a line with its length, green for extra targets. Those only hang at the picked spot.
##
## Only a change moves them, so they can still be placed by hand after that.
##
## Selecting a spot in the editor, or anything in it, picks it too, unless they are placed by hand.

## Plants that keep the lanes free have to be planted again.
signal lanes_changed

const NO_SPOT := "Placed by hand"
## Waits this long after the last change in the editor before plants move, in seconds.
const SETTLE_TIME := 0.4
const LINE_COLOR := Color(1.0, 0.75, 0.1)
const EXTRA_LINE_COLOR := Color(0.35, 1.0, 0.4)
## Lengths further away than this from the editor's view are hidden, in meters.
const LABEL_RANGE := 120.0

## Where the player and the target are.
@export var spot: String = NO_SPOT:
	set(value):
		spot = value
		if is_node_ready():
			apply()

@export var player: Node3D
@export var target: Node3D
## The level's ground, for the player to stand on. Leave empty to use the height of the spots.
@export var ground: MeshInstance3D
## Height of the player's origin above the feet.
@export_range(0.0, 3.0, 0.01, "suffix:m") var player_height: float = 1.0

var _shown: Array[Vector3] = []
## The same for every extra target, and which kinds they are.
var _shown_extra: Array[Vector3] = []
var _shown_kinds: PackedStringArray = []
## The spot that is selected in the editor, or null.
var _selected: ShootingSpot
var _settle_left: float = 0.0
var _lines: MeshInstance3D
## The length of each line, in the order of the spots.
var _labels: Array[Label3D] = []


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	_show_extra_targets()
	if Engine.is_editor_hint():
		_shown = _get_points()
		_shown_extra = _get_extra_points()
		_shown_kinds = _get_extra_kinds()
		_draw_lines()


## Only in the editor: follows changes to the spots and the ground.
func _process(delta: float) -> void:
	_follow_selection()
	_follow_extra_targets()
	var points := _get_points()
	if points != _shown:
		var index := get_spots().find(_find_spot(spot))
		if index >= 0 and _shown.size() == points.size():
			# Leaves a player or target that was moved by hand alone, unless this spot changed.
			if points[index * 2] != _shown[index * 2] or points[index * 2 + 1] != _shown[index * 2 + 1]:
				apply()
		_shown = points
		_draw_lines()
		notify_property_list_changed()
		_settle_left = SETTLE_TIME
	elif _settle_left > 0.0:
		_settle_left -= delta
		if _settle_left <= 0.0:
			lanes_changed.emit()


func _validate_property(property: Dictionary) -> void:
	if property.name == "spot":
		var names := PackedStringArray([NO_SPOT])
		for place in get_spots():
			names.append(place.name)
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(names)


func get_spots() -> Array[ShootingSpot]:
	var spots: Array[ShootingSpot] = []
	for child in get_children():
		if child is ShootingSpot:
			spots.append(child)
	return spots


## Moves the player and the target to the picked spot, facing each other.
func apply() -> void:
	if not is_inside_tree():
		return
	_show_extra_targets()
	if spot == NO_SPOT:
		return
	var place := _find_spot(spot)
	if place == null:
		push_warning("%s has no spot named %s." % [name, spot])
		return
	var stand := place.get_stand_point(ground)
	var goal := place.get_target_point()
	var way := Vector3(goal.x - stand.x, 0.0, goal.z - stand.z)
	if way.is_zero_approx():
		push_warning("%s: the target is right above or below the player." % place.name)
		return
	var facing := Basis.looking_at(way)
	if player != null:
		player.global_transform = Transform3D(facing, stand + Vector3.UP * player_height)
	if target != null:
		# The front of a target is its +Z side, so this also turns it to the player.
		target.global_transform = Transform3D(facing, goal)


## The start and end of every lane, seen from above. See ShootingSpot.get_lane().
func get_lanes(room_behind: float) -> PackedVector2Array:
	var lanes := PackedVector2Array()
	for place in get_spots():
		lanes.append_array(place.get_lane(room_behind))
	return lanes


func _find_spot(spot_name: String) -> ShootingSpot:
	return get_node_or_null(NodePath(spot_name)) as ShootingSpot


## The feet and the target of every spot.
func _get_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for place in get_spots():
		points.append(place.get_stand_point(ground))
		points.append(place.get_target_point())
	return points


## The feet and the target for every extra target.
func _get_extra_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for place in get_spots():
		for marker in place.get_target_markers():
			points.append(place.get_stand_point(ground))
			points.append(marker.global_position)
	return points


func _get_extra_kinds() -> PackedStringArray:
	var kinds := PackedStringArray()
	for place in get_spots():
		for marker in place.get_target_markers():
			kinds.append(marker.kind)
	return kinds


## Only the picked spot has its extra targets.
func _show_extra_targets() -> void:
	var picked := _find_spot(spot)
	for place in get_spots():
		place.set_extra_targets_shown(place == picked, ground)


## Only in the editor: picks the spot that gets selected. Leaves the player and target alone while they are
## placed by hand, because that would be lost.
func _follow_selection() -> void:
	# By name, because an exported game doesn't have this class.
	var editor := Engine.get_singleton(&"EditorInterface")
	var selected := _find_selected_spot(editor.get_selection().get_selected_nodes())
	if selected == _selected:
		return
	_selected = selected
	if selected != null and spot != NO_SPOT and spot != selected.name:
		spot = selected.name
		notify_property_list_changed()


## The spot that one of these nodes is, or is a part of.
func _find_selected_spot(nodes: Array[Node]) -> ShootingSpot:
	for node in nodes:
		if is_ancestor_of(node):
			for place in get_spots():
				if place == node or place.is_ancestor_of(node):
					return place
	return null


## Only in the editor. Leaves lanes_changed alone, because extra targets have no lane.
func _follow_extra_targets() -> void:
	var points := _get_extra_points()
	var kinds := _get_extra_kinds()
	if points == _shown_extra and kinds == _shown_kinds:
		return
	_shown_extra = points
	_shown_kinds = kinds
	_show_extra_targets()
	_draw_lines()


func _draw_lines() -> void:
	if _lines == null:
		_lines = MeshInstance3D.new()
		_lines.mesh = ImmediateMesh.new()
		_lines.top_level = true
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.no_depth_test = true
		# Also in front of water and other transparent things.
		material.render_priority = Material.RENDER_PRIORITY_MAX - 2
		_lines.material_override = material
		add_child(_lines, false, Node.INTERNAL_MODE_BACK)
	_lines.global_transform = Transform3D.IDENTITY
	var mesh := _lines.mesh as ImmediateMesh
	mesh.clear_surfaces()
	_draw_lengths()
	var ends := _shown + _shown_extra
	if ends.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(0, ends.size(), 2):
		var eyes := ends[i] + Vector3.UP * player_height
		mesh.surface_set_color(LINE_COLOR if i < _shown.size() else EXTRA_LINE_COLOR)
		for point: Vector3 in [ends[i], eyes, eyes, ends[i + 1]]:
			mesh.surface_add_vertex(point)
	mesh.surface_end()


## Writes on every line how far it is from the player's eyes to the middle of the target.
func _draw_lengths() -> void:
	var ends := _shown + _shown_extra
	while _labels.size() * 2 > ends.size():
		_labels.pop_back().queue_free()
	while _labels.size() * 2 < ends.size():
		_labels.append(_create_label())
	for i in _labels.size():
		var eyes := ends[i * 2] + Vector3.UP * player_height
		var goal := ends[i * 2 + 1]
		_labels[i].modulate = LINE_COLOR if i * 2 < _shown.size() else EXTRA_LINE_COLOR
		_labels[i].text = "%.1f m" % eyes.distance_to(goal)
		_labels[i].global_position = eyes.lerp(goal, 0.5)


func _create_label() -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_render_priority = Material.RENDER_PRIORITY_MAX - 1
	label.render_priority = Material.RENDER_PRIORITY_MAX
	# The same size on the screen at any distance, just above the line.
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = 40
	label.outline_size = 14
	label.offset = Vector2(0.0, 28.0)
	label.visibility_range_end = LABEL_RANGE
	_lines.add_child(label)
	return label
