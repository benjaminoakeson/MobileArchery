class_name TrunkSurface
extends ArrowSurface
## Hit shape for the trunks of many trees at once: one upright cylinder per tree, scaled with it.
## Arrows fly through leaves and branches.

## The trees below this node get a trunk, such as a ProtonScatter or a TreePatch.
@export var trees: Node3D
## For a tree that isn't scaled. Slightly thinner than the bark looks better than thicker: trunks
## lean a little, and an arrow should never stop in the air next to one.
@export_range(0.05, 3.0, 0.01, "or_greater", "suffix:m") var trunk_radius: float = 0.25
@export_range(0.1, 20.0, 0.1, "or_greater", "suffix:m") var trunk_height: float = 2.4
## Trunks are looked up by the square they stand in, so only those near the arrow are tested.
@export_range(1.0, 50.0, 0.5, "or_greater", "suffix:m") var cell_size: float = 4.0

var _feet: PackedVector3Array = []
var _scales: PackedFloat32Array = []
## The trunks that reach into each square.
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## Top of the highest trunk.
var _top: float = -INF
## Which way the trunk faces at the last hit, in local space.
var _hit_normal: Vector3 = Vector3.UP


func _ready() -> void:
	super()
	if trees == null:
		push_error("%s has no trees, arrows will pass through them." % get_path())
		return
	# ProtonScatter plants its trees a moment after the level has loaded.
	if trees.has_signal(&"build_completed"):
		trees.connect(&"build_completed", rebuild)
	# Deferred, since a parent plants its trees after its children are ready.
	rebuild.call_deferred()


## Call this after adding, moving or removing trees.
func rebuild() -> void:
	_feet.clear()
	_scales.clear()
	_cells.clear()
	_top = -INF
	if not is_inside_tree() or not is_instance_valid(trees):
		return
	var to_surface := global_transform.affine_inverse()
	for tree: MeshInstance3D in trees.find_children("*", "MeshInstance3D", true, false):
		_add_trunk(to_surface * tree.global_transform)
	for group: MultiMeshInstance3D in trees.find_children("*", "MultiMeshInstance3D", true, false):
		if group.multimesh == null:
			continue
		for i in group.multimesh.instance_count:
			_add_trunk(to_surface * group.global_transform * group.multimesh.get_instance_transform(i))
	physics_shapes_changed.emit()


func get_trunk_count() -> int:
	return _feet.size()


## The way the trunk faces at the last hit, in world space.
func get_normal(_local_point: Vector3) -> Vector3:
	return (global_basis * _hit_normal).normalized()


## The trunks all share one shape, scaled with each tree.
func add_physics_shapes(body: SurfaceBody) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = trunk_radius
	shape.height = trunk_height
	for i in _feet.size():
		var place := Basis.from_scale(Vector3.ONE * _scales[i])
		body.add_shape(shape, Transform3D(place, _feet[i] + Vector3.UP * trunk_height * _scales[i] * 0.5))


func _add_trunk(tree: Transform3D) -> void:
	var index := _feet.size()
	var tree_scale := tree.basis.get_scale().y
	var reach := Vector3(trunk_radius, 0.0, trunk_radius) * tree_scale
	_feet.append(tree.origin)
	_scales.append(tree_scale)
	_top = maxf(_top, tree.origin.y + trunk_height * tree_scale)
	var first := _get_cell(tree.origin - reach)
	var last := _get_cell(tree.origin + reach)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			var members: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			members.append(index)
			_cells[cell] = members


func _get_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / cell_size), floori(point.z / cell_size))


func _cast_local(from: Vector3, to: Vector3) -> float:
	if minf(from.y, to.y) > _top:
		return NO_HIT
	var first := _get_cell(from.min(to))
	var last := _get_cell(from.max(to))
	var nearest := NO_HIT
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			for index in _cells[cell]:
				var fraction := _cast_trunk(index, from, to)
				if fraction < nearest:
					nearest = fraction
					var out := from.lerp(to, fraction) - _feet[index]
					_hit_normal = Vector3(out.x, 0.0, out.z).normalized()
	return nearest


## The path is inside the trunk while it is inside the circle and between foot and top at once.
func _cast_trunk(index: int, from: Vector3, to: Vector3) -> float:
	var start := from - _feet[index]
	var path := to - from
	var radius := trunk_radius * _scales[index]
	var height := trunk_height * _scales[index]
	var enter := 0.0
	var leave := 1.0

	# Where the path crosses the circle: a * t² + 2 * b * t + c = 0.
	var a := path.x * path.x + path.z * path.z
	var b := start.x * path.x + start.z * path.z
	var c := start.x * start.x + start.z * start.z - radius * radius
	if a > 0.0:
		var root := b * b - a * c
		if root < 0.0:
			return NO_HIT
		root = sqrt(root)
		enter = maxf(enter, (-b - root) / a)
		leave = minf(leave, (-b + root) / a)
	elif c > 0.0:
		return NO_HIT

	if path.y != 0.0:
		var foot := -start.y / path.y
		var top := (height - start.y) / path.y
		enter = maxf(enter, minf(foot, top))
		leave = minf(leave, maxf(foot, top))
	elif start.y < 0.0 or start.y > height:
		return NO_HIT

	# An arrow that starts on a trunk and moves away from it leaves at 0.
	if enter > leave or leave <= 0.0:
		return NO_HIT
	return enter
