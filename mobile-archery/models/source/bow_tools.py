"""What compound_bow.py and bows.py share: the shapes that bows are made of, exporting and previews.

Everything is written in Godot axes: x right, y up, -z toward the target, in meters.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

# Godot axes to Blender axes. The glTF exporter turns them back.
TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def reset():
    """Starts with an empty file."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return mat


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def catmull(points, steps):
    out = []
    for i in range(len(points) - 1):
        p0, p1 = points[max(i - 1, 0)], points[i]
        p2, p3 = points[i + 1], points[min(i + 2, len(points) - 1)]
        for s in range(steps):
            t = s / steps
            out.append(tuple(
                0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                       + (3 * b - a - 3 * c + d) * t ** 3)
                for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(tuple(points[-1]))
    return out


def round_corners(points, passes=3):
    for _ in range(passes):
        out = []
        for i, p in enumerate(points):
            q = points[(i + 1) % len(points)]
            out.append((p[0] * 0.75 + q[0] * 0.25, p[1] * 0.75 + q[1] * 0.25))
            out.append((p[0] * 0.25 + q[0] * 0.75, p[1] * 0.25 + q[1] * 0.75))
        points = out
    return points


def circle(center, radius, count):
    return [(center[0] + radius * math.cos(math.tau * i / count),
             center[1] + radius * math.sin(math.tau * i / count)) for i in range(count)]


def plate(outlines, x_center, half_width, bevel, bend=None, cuts=()):
    """A beveled plate from (z, y) outlines. Inner outlines become holes. Returns a bmesh."""
    curve = bpy.data.curves.new("plate", "CURVE")
    curve.dimensions = "2D"
    curve.fill_mode = "BOTH"
    curve.extrude = half_width - bevel
    curve.bevel_depth = bevel
    curve.bevel_resolution = 1
    curve.offset = -bevel
    for outline in outlines:
        spline = curve.splines.new("POLY")
        spline.points.add(len(outline) - 1)
        for point, (z, y) in zip(spline.points, outline):
            point.co = (z, y, 0, 1)
        spline.use_cyclic_u = True
    obj = bpy.data.objects.new("plate", curve)
    bpy.context.scene.collection.objects.link(obj)
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    bm = bmesh.new()
    bm.from_mesh(evaluated.to_mesh())
    bpy.data.objects.remove(obj)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for y in cuts:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                               plane_co=(0, y, 0), plane_no=(0, 1, 0))
    for v in bm.verts:
        z, y, x = v.co
        v.co = (x + x_center + (bend(y) if bend else 0.0), y, z)
    return bm


def loft(rings):
    bm = bmesh.new()
    loops = [[bm.verts.new(p) for p in ring] for ring in rings]
    for a, b in zip(loops, loops[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(loops[0])
    bm.faces.new(loops[-1])
    return bm


def rod(start, end, radius, count=12, bevel=0.0):
    start, end = Vector(start), Vector(end)
    axis = (end - start).normalized()
    side = axis.orthogonal().normalized()
    other = axis.cross(side)
    stops = [(0.0, radius), (1.0, radius)]
    if bevel:
        b = bevel / (end - start).length
        stops = [(0.0, radius - bevel), (b, radius), (1 - b, radius), (1.0, radius - bevel)]
    return loft([[start.lerp(end, t) + (side * math.cos(math.tau * i / count)
                  + other * math.sin(math.tau * i / count)) * r for i in range(count)]
                 for t, r in stops])


def box(center, half, y_axis=(0, 1, 0), bevel=0.003):
    y_axis = Vector(y_axis).normalized()
    x_axis = Vector((1, 0, 0))
    basis = Matrix((x_axis, y_axis, x_axis.cross(y_axis))).transposed()
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2)
    for v in bm.verts:
        v.co = Vector(a * b for a, b in zip(v.co, half))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.5)
    for v in bm.verts:
        v.co = basis @ v.co + Vector(center)
    return bm


def build(name, parts, origin=(0, 0, 0), mirror=False, drawn=None):
    """Joins (bmesh, material) parts into one object, flipped upside down if mirrored."""
    flip = Matrix.Diagonal((1, -1 if mirror else 1, 1))
    mesh = bpy.data.meshes.new(name)
    whole = bmesh.new()
    for bm, mat in parts:
        if mat.name not in mesh.materials:
            mesh.materials.append(mat)
        index = mesh.materials.find(mat.name)
        part = bpy.data.meshes.new("part")
        for face in bm.faces:
            face.material_index = index
            face.smooth = True
        bm.to_mesh(part)
        whole.from_mesh(part)
    for v in whole.verts:
        v.co = TO_BLENDER @ flip @ v.co
    bmesh.ops.recalc_face_normals(whole, faces=whole.faces)
    for edge in whole.edges:
        edge.smooth = len(edge.link_faces) == 2 and edge.calc_face_angle(0) < math.radians(35)
    whole.to_mesh(mesh)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = TO_BLENDER @ flip @ Vector(origin)
    bpy.context.scene.collection.objects.link(obj)
    if drawn is not None:
        obj.shape_key_add(name="Basis")
        key = obj.shape_key_add(name="Drawn")
        key.value = 0.0
        for point, co in zip(key.data, drawn):
            point.co = TO_BLENDER @ flip @ Vector(co)
    return obj


class Profile:
    """The side view of a riser: rows of y, front z and back z, from the top down."""

    def __init__(self, rows, steps=6):
        self.edges = catmull(rows, steps)

    def at(self, y):
        """Returns the front and back z."""
        for a, b in zip(self.edges, self.edges[1:]):
            if b[0] <= y <= a[0]:
                t = (a[0] - y) / max(a[0] - b[0], 1e-9)
                return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
        raise ValueError(y)

    def outline(self):
        return [(f, y) for y, f, _ in self.edges] + [(b, y) for y, _, b in reversed(self.edges)]

    def hole(self, front_top, back_top, front_bottom, back_bottom, wall=0.0105):
        """The outline of a hole that keeps this much wall in front and behind."""
        corners = []
        front = [front_bottom + (front_top - front_bottom) * i / 4 for i in range(5)]
        back = [back_top + (back_bottom - back_top) * i / 4 for i in range(5)]
        corners += [(self.at(y)[0] + wall, y) for y in front]
        corners += [(self.at(y)[1] - wall, y) for y in back]
        return round_corners(corners)


def riser_grip(profile, window, top, length):
    """A rubber grip around a riser. Window says how far the riser is to the right at some y."""
    rings = []
    for i in range(15):
        t = i / 14
        y = top - length * t
        front, back = profile.at(y)
        swell = 1.0 + 0.16 * math.sin(math.pi * (0.15 + 0.85 * t)) - 0.10 * math.cos(t * math.tau * 2) * 0.4
        end = 0.86 if i in (0, 14) else 1.0
        half_z = ((back - front) * 0.5 + 0.0035) * end
        half_x = 0.0165 * swell * end
        ring = []
        for k in range(20):
            a = math.tau * k / 20
            c, s = math.cos(a), math.sin(a)
            ring.append((window(y) + half_x * math.copysign(abs(c) ** 0.75, c), y,
                         (front + back) * 0.5 + half_z * math.copysign(abs(s) ** 0.75, s)))
        rings.append(ring)
    return loft(rings)


def split_limb(root, direction, axle):
    """Two flat blades of a compound bow, bent along a curve from the pocket to the axle."""
    control = root + direction * (axle - root).length * 0.5
    blades = []
    for x in (-0.0195, 0.0195):
        rings = []
        for i in range(17):
            t = i / 16 * 1.035 - 0.01
            point = root.lerp(control, t).lerp(control.lerp(axle, t), t)
            tangent = (control.lerp(axle, t) - root.lerp(control, t)).normalized()
            normal = Vector((0, tangent.z, -tangent.y))
            thick = 0.0068 - 0.0022 * smoothstep(0.1, 0.75, t) + 0.0018 * smoothstep(0.88, 0.98, t)
            wide = 0.0095 - 0.0022 * smoothstep(0.1, 0.9, t)
            if i == 16:
                thick, wide = thick * 0.6, wide * 0.75
            corner = 0.35
            shape = [(1, -1 + corner), (1, 1 - corner), (1 - corner, 1), (-1 + corner, 1),
                     (-1, 1 - corner), (-1, -1 + corner), (-1 + corner, -1), (1 - corner, -1)]
            rings.append([point + normal * thick * n + Vector((x + wide * w, 0, 0))
                          for w, n in shape])
        blades.append(rings)
    return blades


def sector_hole(start, end, inner, outer):
    """The outline of a hole in a wheel, between two angles and two distances from the middle."""
    count = 7
    angles = [math.radians(start + (end - start) * i / (count - 1)) for i in range(count)]
    points = [(math.cos(a) * outer, math.sin(a) * outer) for a in angles]
    points += [(math.cos(a) * inner, math.sin(a) * inner) for a in reversed(angles)]
    return round_corners(points, 2)


def count_triangles():
    triangles = 0
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
        print("PART", obj.name, len(obj.data.loop_triangles))
    print("TRIANGLES", triangles)


def export(path):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                              export_yup=True, export_morph=True, export_morph_normal=True,
                              export_animations=False, export_texcoords=False)


def render_previews(path, size=1.0):
    """Renders the bow from the side, from the archer and from the target. Size is for bows that are larger
    than the compound bow."""
    scene = bpy.context.scene
    path = Path(path)
    world = bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.55, 0.6, 0.68, 1)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(40), math.radians(25), 0)
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 60
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 700, 1000
    target = Vector((0, 0.03, 0))
    for index, position in enumerate([(-1.9, 0.0, 0.0), (0.9, 0.35, 1.7), (-0.8, 0.2, -1.8)]):
        camera.location = TO_BLENDER @ (Vector(position) * size)
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(path.with_name(f"{path.stem}_{index}.png"))
        bpy.ops.render.render(write_still=True)
