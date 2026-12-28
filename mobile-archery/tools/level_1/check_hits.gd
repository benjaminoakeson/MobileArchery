extends SceneTree
## Shoots random lines at the rocks or the wood ("rocks" or "wood") and compares what arrows hit with the
## triangles that are drawn. Needs a renderer because of the planted rocks.

const LEVEL := "res://scenes/levels/world_1/level_1.tscn"
const LINES := 3000
const GRAZE := 0.002


func _initialize() -> void:
	var level := (load(LEVEL) as PackedScene).instantiate()
	root.add_child(level)
	await process_frame
	await process_frame
	var is_wood := OS.get_cmdline_user_args().has("wood")
	_compare(level.get_node("Wood/Surface" if is_wood else "Rocks/Surface"))
	print("DONE")
	quit()


func _compare(surface: HullSurface) -> void:
	# The triangles of every solid, in the space of the surface.
	var triangles: Array[PackedVector3Array] = []
	for i in surface._meshes.size():
		triangles.append(surface._to_solids[i].affine_inverse() * surface._meshes[i].get_faces())
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var hits := 0
	var grazed := 0
	var worst := 0.0
	for n in LINES:
		var box := surface._bounds[random.randi_range(0, surface._bounds.size() - 1)]
		var middle := box.position + box.size * Vector3(random.randf(), random.randf(), random.randf())
		var way := Vector3(random.randfn(), random.randfn() * 0.5, random.randfn()).normalized()
		var from := middle - way * random.randf_range(0.5, 6.0)
		var to := middle + way * random.randf_range(0.0, 3.0)
		if _is_inside(surface, from):
			continue
		var drawn := _cast_triangles(surface, triangles, from, to)
		var found := surface.cast(from, to)
		if (found <= 1.0) == (drawn <= 1.0):
			if found <= 1.0:
				hits += 1
				worst = maxf(worst, absf(found - drawn) * from.distance_to(to))
			continue
		# A line that only touches an edge may go either way.
		var agreed := 0
		for i in 40:
			var nudge := Vector3(random.randfn(), random.randfn(), random.randfn()) * GRAZE
			agreed += int((surface.cast(from + nudge, to) <= 1.0) == (drawn <= 1.0))
		if agreed > 0:
			grazed += 1
		else:
			print("FOUND wrong hit: %s from %s to %s, arrows %s, triangles %s" % [
				surface.get_path(), from, to, found, drawn
			])
	print("| %s: %d hits agree, at most %.3f m apart along the line. %d lines grazed an edge" % [
		surface.get_parent().name, hits, worst, grazed
	])


func _is_inside(surface: HullSurface, point: Vector3) -> bool:
	for i in surface._meshes.size():
		if surface._bounds[i].grow(0.01).has_point(point):
			if surface._meshes[i].is_near(surface._to_solids[i] * point, 0.0):
				return true
	return false


func _cast_triangles(surface: HullSurface, triangles: Array[PackedVector3Array], from: Vector3, to: Vector3) -> float:
	var best := INF
	var path := AABB(from, Vector3.ZERO).expand(to)
	for i in triangles.size():
		if not surface._bounds[i].grow(0.01).intersects(path):
			continue
		var points := triangles[i]
		for k in range(0, points.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, points[k], points[k + 1], points[k + 2])
			if hit != null:
				best = minf(best, from.distance_to(hit) / from.distance_to(to))
	return best
