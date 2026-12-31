"""Builds the wooden things that arrows can hit and exports them to ../plants/<name>.glb: fallen logs, a
stump, a footbridge, a fence and a torch.

Run: blender --background --python <full path to>/wood.py              everything
     blender --background --python <full path to>/wood.py -- fence     only this

Made of blocks without dents (convex ones), like the rocks, see rocks.py. The texture is
plant_atlas.png and scripts/plants/wood_import.gd turns them into something arrows can hit. Vertex
color RGB tints the texture, as sRGB.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plants import BARK, OUTPUT, cell
from rocks import export
from trees import UP, mix, scaled

END_GRAIN = cell(3, 2, inset=0.008)
MOSS = (0.62, 0.95, 0.38)
WEATHERED = (1.0, 0.94, 0.86)


class Wood:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.verts, self.normals, self.uvs, self.blocks, self.colors, self.faces = [], [], [], [], [], []
        self.count = 0

    def point(self, position, normal, uv, color):
        self.verts.append(Vector(position))
        self.normals.append(Vector(normal).normalized())
        self.uvs.append(uv)
        self.blocks.append(self.count)
        self.colors.append((*(min(max(c, 0), 1) for c in color), 0))
        return len(self.verts) - 1

    def pole(self, start, end, radius, end_radius=None, sides=8, rings=2, tint=(1, 1, 1), moss=0.0, wrap=1.0, sawn=(True, True)):
        """A round piece of wood. moss is how much of its upper side is green."""
        start, end = Vector(start), Vector(end)
        end_radius = radius if end_radius is None else end_radius
        along = (end - start).normalized()
        side = along.cross(UP if abs(along.z) < 0.9 else Vector((1, 0, 0))).normalized()
        other = along.cross(side)
        turn = self.rng.uniform(0, math.tau / sides)
        outs = [side * math.cos(turn + k / sides * math.tau) + other * math.sin(turn + k / sides * math.tau) for k in range(sides + 1)]
        # Straight along the pole, so that every side stays one flat piece.
        rows = []
        for i in range(rings):
            t = i / (rings - 1)
            row = []
            for k, out in enumerate(outs):
                shade = mix((0.62, 0.62, 0.62), (1, 1, 1), 0.6 + out.z * 0.6)
                cover = min(max((out.z - 0.35) * 2.2, 0), 1) * moss
                color = tuple(a * b * c for a, b, c in zip(tint, shade, mix((1, 1, 1), MOSS, cover)))
                uv = (BARK[0] + (BARK[2] - BARK[0]) * k / sides * wrap, BARK[3] if i % 2 else BARK[1])
                row.append(self.point(start.lerp(end, t) + out * (radius + (end_radius - radius) * t), out, uv, color))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(sides):
                self.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
        for middle, size, way, shown in ((start, radius, -along, sawn[0]), (end, end_radius, along, sawn[1])):
            corners = []
            for out in outs[:-1]:
                x, y = out.dot(side) * 0.48 + 0.5, out.dot(other) * 0.48 + 0.5
                uv = (END_GRAIN[0] + (END_GRAIN[2] - END_GRAIN[0]) * x, END_GRAIN[1] + (END_GRAIN[3] - END_GRAIN[1]) * y)
                corners.append(self.point(middle + out * size, way, uv, scaled(tint, 0.95 if shown else 0.35)))
            self.faces.append(tuple(corners if way.dot(along) > 0 else reversed(corners)))
        self.count += 1

    def plank(self, middle, size, matrix, tint):
        """A sawn board. Its length is along Y, and shows two squares of the checker."""
        half = Vector(size) / 2
        # Two boards next to each other are about as wide as a square. The next two start with the other
        # tone.
        shift = self.rng.uniform(0.02, 0.13) + 0.5 * (self.count // 2 % 2)
        for axis in range(3):
            for sign in (-1, 1):
                normal = Vector((0, 0, 0))
                normal[axis] = sign
                a, b = [k for k in range(3) if k != axis]
                corners = []
                for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = Vector((0, 0, 0))
                    p[axis], p[a], p[b] = sign * half[axis], x * half[a], y * half[b]
                    # The grain runs along the board.
                    u = shift + 0.33 * (p.x / half.x * 0.5 + 0.5 if axis != 0 else p.z / half.z * 0.5 + 0.5)
                    v = p.y / half.y * 0.5 + 0.5 if axis != 1 else p.z / half.z * 0.05 + 0.5
                    uv = (BARK[0] + (BARK[2] - BARK[0]) * min(u, 1), BARK[1] + (BARK[3] - BARK[1]) * v)
                    shade = 1.0 if normal.z > 0 else (0.45 if normal.z < 0 else 0.75)
                    corners.append(self.point(matrix @ p + Vector(middle), matrix @ normal, uv, scaled(tint, shade)))
                turned = (sign > 0) != (axis == 1)
                self.faces.append(tuple(corners if turned else reversed(corners)))
        self.count += 1


def log_1(wood):
    """A fallen trunk with the stubs of two branches."""
    wood.pole((-2.3, 0, 0.20), (2.3, 0.05, 0.17), 0.31, 0.23, sides=10, rings=5, moss=0.9)
    wood.pole((-0.5, -0.05, 0.25), (-0.95, -0.42, 0.72), 0.09, 0.06, sides=6)
    wood.pole((1.0, 0.05, 0.20), (1.35, 0.55, 0.42), 0.07, 0.04, sides=6)


def log_2(wood):
    """Short and thick, sawn off at both ends."""
    wood.pole((-1.15, 0, 0.30), (1.15, 0, 0.28), 0.38, 0.35, sides=11, rings=3, moss=0.7)


def stump(wood):
    wood.pole((0, 0, -0.35), (0, 0, 0.16), 0.58, 0.38, sides=10, sawn=(False, False))
    wood.pole((0, 0, 0.14), (0.02, 0, 0.56), 0.385, 0.35, sides=10)
    # Roots.
    for k in range(4):
        angle = k * math.tau / 4 + wood.rng.uniform(-0.3, 0.3)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        wood.pole(out * 0.25 + UP * 0.10, out * 0.92 - UP * 0.16, 0.15, 0.07, sides=6, moss=0.8, sawn=(False, False))


BRIDGE_LENGTH, BRIDGE_WIDTH, BRIDGE_RISE = 14.6, 1.7, 0.42


def footbridge(wood):
    """Reaches along X. The deck starts and ends at height 0 and rises toward the middle."""
    rng = wood.rng
    half = BRIDGE_LENGTH / 2

    def deck(x):
        return Vector((x, 0, BRIDGE_RISE * (1 - (x / half) ** 2)))

    def slope(x):
        return math.atan(-2 * BRIDGE_RISE * x / half ** 2)

    # Two long beams, each from a few straight pieces.
    pieces = 4
    for y in (-0.55, 0.55):
        for i in range(pieces):
            a, b = (deck(-half + BRIDGE_LENGTH * k / pieces) - UP * 0.20 + Vector((0, y, 0)) for k in (i, i + 1))
            along = (b - a).normalized() * 0.03
            wood.pole(a - along, b + along, 0.14, sides=7, wrap=0.7, tint=(0.85, 0.82, 0.8))
    count = 37
    for i in range(count):
        x = -half + (i + 0.5) * BRIDGE_LENGTH / count
        size = (BRIDGE_LENGTH / count - 0.045, BRIDGE_WIDTH + rng.uniform(-0.10, 0.10), 0.07)
        turn = Matrix.Rotation(rng.uniform(-0.02, 0.02), 3, "Z") @ Matrix.Rotation(-slope(x), 3, "Y")
        wood.plank(deck(x) - UP * (0.035 + rng.uniform(0, 0.012)) + Vector((0, rng.uniform(-0.04, 0.04), 0)), size, turn, scaled(WEATHERED, rng.uniform(0.80, 1.0)))
    # Posts that stand in the river, with a cross beam.
    for x in (-2.4, 2.4):
        for y in (-0.72, 0.72):
            wood.pole((x, y * 1.12, -2.9), (x, y, deck(x).z - 0.06), 0.13, 0.11, sides=7, wrap=0.7, tint=(0.75, 0.74, 0.72))
        wood.pole((x, -0.95, deck(x).z - 0.42), (x, 0.95, deck(x).z - 0.42), 0.10, sides=7, wrap=0.7, tint=(0.8, 0.78, 0.76))
    # Railings.
    stops = [-half + 0.35 + k * (BRIDGE_LENGTH - 0.7) / 5 for k in range(6)]
    for y in (-0.82, 0.82):
        for x in stops:
            wood.pole(deck(x) + Vector((0, y, -0.28)), deck(x) + Vector((0, y * 1.03, 0.98)), 0.065, 0.055, sides=6, wrap=0.5)
        for a, b in zip(stops, stops[1:]):
            wood.pole(deck(a) + Vector((-0.10, y * 1.02, 0.88)), deck(b) + Vector((0.10, y * 1.02, 0.88)), 0.045, sides=6, wrap=0.4, tint=WEATHERED)


def fence(wood):
    """3 m along X, from one post to where the next one goes, so that pieces line up."""
    rng = wood.rng
    wood.pole((0, 0, -0.8), (rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), 1.12), 0.085, 0.075, sides=7, wrap=0.5, moss=0.4)
    for height, sag in ((0.92, 0.03), (0.50, -0.02)):
        wood.pole((-0.12, 0.09, height + sag), (3.12, 0.09, height - sag), 0.05, 0.045, sides=6, wrap=0.4, tint=WEATHERED)


def torch(wood):
    """Stands on the floor. The flame goes at a height of 2.3 m."""
    wood.pole((0, 0, -0.5), (0, 0, 2.0), 0.06, 0.075, sides=7, wrap=0.5)
    wood.pole((0, 0, 1.92), (0, 0, 2.18), 0.10, 0.15, sides=8, wrap=0.6, tint=(0.30, 0.27, 0.25))
    for k in range(3):
        angle = k * math.tau / 3
        out = Vector((math.cos(angle), math.sin(angle), 0))
        wood.pole(out * 0.42 - UP * 0.10, out * 0.03 + UP * 0.75, 0.04, sides=5, wrap=0.4, tint=(0.8, 0.78, 0.75))


WOOD = {"log_1": log_1, "log_2": log_2, "stump_1": stump, "footbridge": footbridge, "fence": fence, "torch": torch}


def build(name, wood):
    """Joins the blocks into one object."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(wood.verts, [], wood.faces)
    corners = [loop.vertex_index for loop in mesh.loops]
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for i in corners for c in wood.uvs[i]])
    mesh.uv_layers.new(name="Block").data.foreach_set("uv", [c for i in corners for c in (wood.blocks[i], 0.0)])
    mesh.uv_layers["UVMap"].active_render = True
    color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    color.data.foreach_set("color", [c for rgba in wood.colors for c in rgba])
    mesh.color_attributes.active_color = color
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    inward = sum(1 for p in mesh.polygons if p.normal.dot(sum((wood.normals[i] for i in p.vertices), Vector())) < 0)
    mesh.normals_split_custom_set([wood.normals[i] for i in corners])
    return bpy.data.objects.new(name, mesh), wood.count, sum(len(f) - 2 for f in wood.faces), inward


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    OUTPUT.mkdir(exist_ok=True)
    for row, chosen in enumerate(arguments or WOOD):
        pieces = Wood(chosen)
        WOOD[chosen](pieces)
        wood_object, block_count, triangles, inward = build(chosen, pieces)
        export(wood_object, OUTPUT / f"{chosen}.glb")
        print("WOOD", chosen, "BLOCKS", block_count, "TRIANGLES", triangles, "FACING INWARD", inward)
        wood_object.location = (0, row * 4, 0)
    if not arguments:
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "wood.blend"), compress=True)
