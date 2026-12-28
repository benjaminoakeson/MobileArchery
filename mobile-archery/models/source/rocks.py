"""Builds the boulders, stones and cliff walls and exports them to ../rocks/<name>.glb.

Run: blender --background --python <full path to>/rocks.py              all rocks
     blender --background --python <full path to>/rocks.py -- cliff_1   only these

Every rock is made of blocks without dents (convex ones). That way the flat sides of a block are also
an exact shape to test arrows against. scripts/rocks/rock_import.gd reads them when Godot imports the
file. The second UV map holds the number of the block a point belongs to.

Vertex color RGB is how much light reaches a point, alpha how much moss grows there. A cliff's face
looks toward +Z in Godot, and its foot reaches FOOT below the ground.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent / "rocks"
# Repeats of the texture per meter, the same as on the ground.
# Size of the squares of the checker, in meters. On cliffs they are as large as on the ground. Smaller
# rocks have smaller ones, so that each rock shows both tones.
SQUARE = 2.0
SMALLER_SQUARES = {"boulder": 1.0, "stones": 0.35}
AO_RAYS = 48
UP = Vector((0, 0, 1))
FOOT = 2.5


def hull(points):
    """The convex shape around the points, with its flat sides in one piece."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    result = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=list({v for v in result["geom_interior"] + result["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.1), verts=bm.verts, edges=bm.edges)
    bm.normal_update()
    return bm


def clip(points, normal, distance):
    """What is left of the convex shape around the points below a plane."""
    bm = hull(points)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=normal * distance, plane_no=normal, clear_outer=True)
    left = [v.co.copy() for v in bm.verts]
    bm.free()
    return left


def simplify(points, distance):
    """Merges points that are close together, which removes the tiniest sides."""
    bm = hull(points)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=distance)
    left = [v.co.copy() for v in bm.verts]
    bm.free()
    return left


def reach(points, normal):
    return max(p.dot(normal) for p in points)


def direction(rng, flatness=1.0):
    while True:
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1) * flatness))
        if d.length > 0.1:
            return d.normalized()


class Rock:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.blocks = []

    def block(self, center, size, cuts=8, depth=(0.72, 0.93), bevel=0.08, turn=0.0, lean=0.0, flatness=1.0, jitter=0.10):
        """A box with corners cut off at random. size is the whole width, depth and height."""
        rng = self.rng
        center = Vector(center)
        half = Vector(size) / 2
        points = [Vector((x * half.x * rng.uniform(1 - jitter, 1 + jitter), y * half.y * rng.uniform(1 - jitter, 1 + jitter), z * half.z * rng.uniform(1 - jitter * 0.6, 1 + jitter * 0.6)))
                  for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        for _ in range(cuts):
            normal = direction(rng, flatness)
            # The underside stays whole, since it stands on something.
            normal.z = abs(normal.z)
            # Cuts are chosen on a cube, so long blocks lose their corners and not half their length.
            normal = Vector((normal.x / half.x, normal.y / half.y, normal.z / half.z)).normalized()
            points = clip(points, normal, reach(points, normal) * rng.uniform(*depth))
        points = self.bevel(points, bevel)
        rotation = Vector((lean * rng.uniform(-1, 1), lean * rng.uniform(-1, 1), turn))
        matrix = Euler(rotation).to_matrix()
        self.blocks.append([matrix @ p + center for p in points])
        return self

    def shape(self, points, bevel=0.08):
        """A block with these corners."""
        self.blocks.append(self.bevel(points, bevel))
        return self

    def bevel(self, points, bevel):
        """A narrow slanted side along every edge catches the light."""
        rng = self.rng
        if bevel:
            bm = hull(points)
            planes = []
            for edge in bm.edges:
                if len(edge.link_faces) == 2 and edge.link_faces[0].normal.angle(edge.link_faces[1].normal) > math.radians(30) and edge.calc_length() > bevel * 3:
                    normal = (edge.link_faces[0].normal + edge.link_faces[1].normal).normalized()
                    planes.append((normal, edge.verts[0].co.dot(normal) - bevel * rng.uniform(0.6, 1.2) * math.sin(edge.link_faces[0].normal.angle(edge.link_faces[1].normal) / 2)))
            bm.free()
            for normal, distance in planes:
                points = clip(points, normal, distance)
            points = simplify(points, bevel * 0.75)
        return points


def boulder_1(rock):
    rock.block((0, 0, 0.42), (1.9, 1.6, 1.5), cuts=9, depth=(0.62, 0.84), bevel=0.11, jitter=0.2)


def boulder_2(rock):
    """Low and flat, good to stand on."""
    rock.block((0, 0, 0.22), (2.9, 2.2, 1.0), cuts=7, depth=(0.72, 0.90), bevel=0.11, flatness=0.6)


def boulder_3(rock):
    rock.block((0, 0, 0.85), (1.7, 1.5, 2.5), cuts=9, depth=(0.62, 0.84), bevel=0.12, lean=0.15, jitter=0.2)


def boulder_4(rock):
    rock.block((-0.3, 0.1, 0.55), (2.2, 2.0, 2.0), cuts=9, depth=(0.62, 0.86), bevel=0.12, turn=0.3, jitter=0.2)
    rock.block((1.05, -0.45, 0.25), (1.3, 1.2, 1.0), cuts=6, bevel=0.09, turn=1.0)
    rock.block((0.35, -1.05, 0.1), (0.8, 0.7, 0.55), cuts=4, bevel=0, turn=2.0)


def stones(rock, count, spread, small, large):
    for i in range(count):
        angle = i * 2.39996 + rock.rng.uniform(-0.4, 0.4)
        far = math.sqrt((i + 0.3) / count) * spread
        size = rock.rng.uniform(small, large) * (1.25 - 0.5 * far / spread)
        rock.block((math.cos(angle) * far, math.sin(angle) * far, size * 0.14), (size, size * rock.rng.uniform(0.65, 0.9), size * rock.rng.uniform(0.5, 0.7)),
                   cuts=4, depth=(0.68, 0.86), bevel=0, turn=rock.rng.uniform(0, math.pi))


def stones_1(rock):
    stones(rock, 5, 0.75, 0.30, 0.55)


def stones_2(rock):
    stones(rock, 4, 0.55, 0.22, 0.45)


def cliff(rock, widths, tops, ledges, deep=6.0):
    """Pillars side by side, each stacked from a few blocks, with lower ones standing in front."""
    rng = rock.rng
    left = -sum(widths) / 2
    for i, (width, top) in enumerate(zip(widths, tops)):
        x = left + width / 2
        front = rng.uniform(-0.6, 0.6)
        low = -FOOT
        count = 3 if top > 14 else 2
        cuts = sorted(rng.uniform(-0.09, 0.09) + (k + 1) / count for k in range(count - 1))
        ends = [low + (top - low) * c for c in cuts] + [top]
        for k, end in enumerate(ends):
            # Every block steps back a little from the one below it.
            y = front + 0.55 * k + rng.uniform(-0.45, 0.45)
            tall = end - low + 1.6
            rock.block((x + rng.uniform(-0.5, 0.5), y + deep / 2 - 0.1, low + tall / 2 - 0.45), (width + 1.9, deep, tall), cuts=6, depth=(0.68, 0.90), bevel=0.24,
                       turn=rng.uniform(-0.38, 0.38), lean=0.06, flatness=0.8, jitter=0.12)
            low = end
        left += width
    for x, top, wide, out in ledges:
        rock.block((x, 0.9 - out, (top - FOOT) / 2), (wide, 3.6, top + FOOT), cuts=6, depth=(0.68, 0.88), bevel=0.22, turn=rng.uniform(-0.5, 0.5), lean=0.07, flatness=0.8, jitter=0.14)
        size = rng.uniform(1.0, 1.7)
        rock.block((x + wide * rng.choice((-0.6, 0.6)), -out - 1.2, size * 0.2), (size * 1.2, size, size), cuts=6, bevel=0.10, turn=rng.uniform(0, 3))


def cliff_1(rock):
    cliff(rock, (3.6, 4.4, 3.0, 2.8), (17.6, 19.0, 18.2, 16.6), ((-3.6, 6.4, 3.8, 1.1), (3.0, 9.6, 3.2, 0.7)))


def cliff_2(rock):
    cliff(rock, (2.6, 3.4, 4.6, 3.2), (18.4, 17.2, 18.8, 17.6), ((-1.2, 10.8, 3.6, 0.8), (4.4, 4.2, 3.4, 1.4)))


def cliff_3(rock):
    """Lower, for the ends of a cliff."""
    cliff(rock, (3.4, 4.0, 3.2), (9.6, 11.8, 8.4), ((-2.4, 3.6, 3.6, 1.0), (2.6, 5.4, 3.0, 0.8)))


def crag_1(rock):
    """Crags are low cliffs, for around a hill about 9 m tall."""
    cliff(rock, (3.0, 3.6, 2.8), (7.6, 9.4, 8.5), ((-2.6, 3.4, 3.0, 0.9), (2.4, 5.2, 2.6, 0.6)), 4.6)


def crag_2(rock):
    cliff(rock, (3.4, 2.6, 3.2), (9.0, 7.7, 9.6), ((0.6, 4.4, 3.2, 1.0), (3.9, 2.2, 2.4, 1.2)), 4.6)


def crag_3(rock):
    """Gets lower to the right, for the end of a cliff."""
    cliff(rock, (2.8, 3.2, 2.6), (6.8, 4.7, 2.4), ((-1.5, 2.3, 2.6, 1.0), (2.3, 1.1, 2.0, 0.8)), 4.6)


def crag_4(rock):
    """Gets lower to the left."""
    cliff(rock, (2.6, 3.0, 3.0), (2.2, 4.4, 7.0), ((1.6, 2.6, 2.8, 1.0), (-2.2, 1.0, 1.9, 0.8)), 4.6)


def pillar(rock, width, tops, wander):
    """A tower of blocks. Some are wider than the one below them, where softer rock wore away."""
    rng = rock.rng
    low = -1.5
    for i, top in enumerate(tops):
        wide = width * (rng.uniform(1.0, 1.16) if i % 2 else rng.uniform(0.72, 0.86)) * (1.18 if i == 0 else 1)
        rock.block((rng.uniform(-wander, wander), rng.uniform(-wander, wander), (low + top) / 2 - 0.2), (wide, wide * rng.uniform(0.85, 1.05), top - low + 0.8), cuts=7, depth=(0.68, 0.88), bevel=0.16,
                   turn=rng.uniform(0, math.pi), lean=0.05, flatness=0.7, jitter=0.14)
        low = top
    for i in range(3):
        angle = i * 2.2 + rng.uniform(-0.5, 0.5)
        size = rng.uniform(0.9, 1.6)
        rock.block((math.cos(angle) * width * 0.75, math.sin(angle) * width * 0.75, size * 0.2), (size * 1.2, size, size), cuts=6, bevel=0.09, turn=rng.uniform(0, 3))


def pillar_1(rock):
    pillar(rock, 3.6, (3.4, 5.4, 8.6, 10.6), 0.25)


def pillar_2(rock):
    pillar(rock, 2.7, (2.8, 4.2, 6.4), 0.2)


def arch_1(rock):
    """A stone arch over a path along Y. The opening is about 8 m wide and 7 m high."""
    rng = rock.rng
    for side in (-1, 1):
        rock.block((side * 6.6, 0, 0.8), (5.0, 5.4, 5.2), cuts=7, depth=(0.70, 0.90), bevel=0.2, turn=rng.uniform(-0.3, 0.3), flatness=0.8)
        rock.block((side * 6.3, 0.2, 4.4), (4.2, 4.4, 4.6), cuts=7, depth=(0.70, 0.90), bevel=0.2, turn=rng.uniform(-0.4, 0.4), lean=0.06, flatness=0.8)
        rock.block((side * 9.4, rng.uniform(-1, 1), 0.6), (3.4, 4.0, 4.0), cuts=7, bevel=0.18, turn=rng.uniform(-0.6, 0.6))
    # Wedges between two rings, each reaching a little into the next.
    count = 6
    for i in range(count):
        a, b = (math.pi * (0.13 + 0.74 * (i + k) / count) for k in (-0.10, 1.10))
        inner, outer = rng.uniform(4.6, 5.0), rng.uniform(7.3, 8.0)
        deep = rng.uniform(1.6, 2.1)
        rock.shape([Vector((math.cos(angle) * far * 1.02, y * deep * rng.uniform(0.85, 1.1), 2.4 + math.sin(angle) * far)) for angle in (a, b) for far in (inner, outer) for y in (-1, 1)], bevel=0.17)


ROCKS = {f.__name__: f for f in (boulder_1, boulder_2, boulder_3, boulder_4, stones_1, stones_2, cliff_1, cliff_2, cliff_3, crag_1, crag_2, crag_3, crag_4, pillar_1, pillar_2, arch_1)}


def build(name):
    rock = Rock(name)
    ROCKS[name](rock)
    is_cliff = name.startswith(("cliff", "crag"))
    meshes = [hull(points) for points in rock.blocks]
    everything = BVHTree.FromPolygons(
        [v.co.copy() for bm in meshes for v in bm.verts],
        [[v.index + start for v in f.verts] for bm, start in zip(meshes, offsets(meshes)) for f in bm.faces])
    rays = get_rays(AO_RAYS)
    size = max(max(abs(c) for c in v.co) for bm in meshes for v in bm.verts)
    far = 5.0 if is_cliff else size

    def light(position, normal):
        """The part of the sky a point can see. The ground counts as closed."""
        seen = total = 0.0
        start = position + normal * 0.03
        for ray in rays:
            ray = ray if ray.dot(normal) > 0 else -ray
            weight = ray.dot(normal)
            total += weight
            if ray.z * far + position.z < 0:
                continue
            if everything.ray_cast(start, ray, far)[0] is None:
                seen += weight
        return seen / total

    def shade(position, normal):
        seen = light(position, normal)
        moss = min(max((normal.z - 0.62) / 0.25, 0), 1) * min(max(seen * 1.6 - 0.35, 0), 1)
        return (0.34 + 0.66 * min(seen * 1.25, 1) ** 0.9,) * 3 + (moss if is_cliff else moss * 0.55,)

    obj, triangles = make_object(name, meshes, shade, rock.rng, SMALLER_SQUARES.get(name.split("_")[0], SQUARE))
    return obj, len(rock.blocks), triangles


def get_rays(count):
    return [direction(random.Random(i)) for i in range(count)]


def make_object(name, meshes, shade, rng, square=SQUARE):
    """Joins the blocks. shade returns the color of a point: how much light it gets, and its moss."""
    # The texture is two squares wide.
    scale = 0.5 / square
    verts, normals, uvs, blocks, colors, faces = [], [], [], [], [], []
    for number, bm in enumerate(meshes):
        shift = Vector((rng.random(), rng.random()))
        lit = {}
        for v in bm.verts:
            # The largest side next to a point sets its normal, so big sides stay flat and only the
            # narrow ones along the edges are shaded round.
            largest = max(v.link_faces, key=lambda f: f.calc_area())
            lit[v] = (largest.normal.copy(), shade(v.co, largest.normal))
        for face in bm.faces:
            axis = max(range(3), key=lambda k: abs(face.normal[k]))
            across, along = ((1, 2), (0, 2), (0, 1))[axis]
            corners = []
            for v in face.verts:
                normal, color = lit[v]
                verts.append(v.co.copy())
                normals.append(normal)
                uvs.append((v.co[across] * scale + shift.x, v.co[along] * scale + shift.y))
                blocks.append(number)
                colors.append(color)
                corners.append(len(verts) - 1)
            faces.append(corners)
        bm.free()

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    corners = [loop.vertex_index for loop in mesh.loops]
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for i in corners for c in uvs[i]])
    mesh.uv_layers.new(name="Block").data.foreach_set("uv", [c for i in corners for c in (blocks[i], 0.0)])
    mesh.uv_layers["UVMap"].active_render = True
    color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    color.data.foreach_set("color", [c for rgba in colors for c in rgba])
    mesh.color_attributes.active_color = color
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.normals_split_custom_set([normals[i] for i in corners])
    obj = bpy.data.objects.new(name, mesh)
    return obj, sum(len(f) - 2 for f in faces)


def offsets(meshes):
    start = 0
    for bm in meshes:
        bm.verts.index_update()
        yield start
        start += len(bm.verts)


def export(obj, path):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, use_selection=True, export_animations=False,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    OUTPUT.mkdir(exist_ok=True)
    for column, chosen in enumerate(arguments or ROCKS):
        rock_object, block_count, triangles = build(chosen)
        export(rock_object, OUTPUT / f"{chosen}.glb")
        print("ROCK", chosen, "BLOCKS", block_count, "TRIANGLES", triangles)
        # Side by side in the .blend, to look at.
        rock_object.location = (column * 8, 0, 0)
    if not arguments:
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "rocks.blend"), compress=True)
