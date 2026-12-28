"""Builds every tree and exports it to ../trees/<name>.glb, each with three detail levels.

Run: blender --background --python trees.py              all trees
     blender --background --python trees.py -- oak palm  only these

Leaves are cards: flat pieces showing a cluster from tree_atlas.png. They sit around a plain filled
shape that closes the gaps, and their normals point away from the middle of the crown instead of
from the card, so the crown shades as one soft, round volume. All corners of a leaf card are stored
at its middle, with the way to the corner in UV2. tree.gdshader moves them there facing the camera,
so no card is ever seen from its side.

A mesh holds LOD0, LOD1 and LOD2. scripts/trees/tree_import.gd merges them into a single mesh when
Godot imports the file. Vertex color RGB tints the texture (as sRGB), alpha is how much a point
flutters in the wind.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent / "trees"
VARIANTS = 2
LODS = 3
UP = Vector((0, 0, 1))
GOLDEN_ANGLE = 2.39996

# Atlas cells as (left, bottom, right, top), matching tree_atlas.py.
def cell(column, row, width=1, inset=0.010, side_inset=None):
    side = inset if side_inset is None else side_inset
    return (column / 4 + side, 1 - (row + 1) / 4 + inset, (column + width) / 4 - side, 1 - row / 4 - inset)


OAK_LEAVES, OAK_LEAVES_UP, SMALL_LEAVES, MAPLE_LEAVES = (cell(i, 0) for i in range(4))
BLOSSOM, CYPRESS = cell(0, 1), cell(3, 1)
# Cropped to the branch, since its corners are empty and would pick up the cells next to it.
FIR = cell(2, 1, inset=0.018, side_inset=0.032)
FILLED = cell(1, 1, inset=0.035)
PALM, WILLOW = cell(0, 2, 2, inset=0.016), cell(2, 2, 2, inset=0.016)
OAK_BARK, BIRCH_BARK, PALM_BARK, PINE_BARK = (cell(i, 3, inset=0.008) for i in range(4))


def mix(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Tree:
    """One detail level of one tree."""

    def __init__(self, lod, seed):
        self.lod = lod
        self.rng = random.Random(seed)
        self.verts, self.normals, self.uvs, self.offsets, self.colors, self.faces = [], [], [], [], [], []
        # Middle and size of the whole crown, which its light and shade are based on.
        self.crown = Vector((0, 0, 5))
        self.crown_size = Vector((3, 3, 3))
        self.shade, self.light = (0.2, 0.3, 0.1), (0.5, 0.6, 0.2)
        # The part of the texture that covers the plain shape inside a clump.
        self.filling = FILLED

    def pick(self, *by_lod):
        return by_lod[min(self.lod, len(by_lod) - 1)]

    def point(self, position, normal, uv, color, flutter=0.0, offset=(0.0, 0.0)):
        self.verts.append(Vector(position))
        self.normals.append(Vector(normal).normalized())
        self.uvs.append(uv)
        # The exporter turns V around.
        self.offsets.append((offset[0], 1 - offset[1]))
        self.colors.append((*(min(max(c, 0), 1) for c in color[:3]), flutter))
        return len(self.verts) - 1

    def tube(self, points, radii, sides, bark, low=(0.75, 0.75, 0.75), high=(1, 1, 1), wrap=1.0, cap=False):
        """Trunk or branch. The bark runs back and forth along it, so it never shows a seam."""
        points = [Vector(p) for p in points]
        rings = []
        side = None
        for i, (p, radius) in enumerate(zip(points, radii)):
            along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            if side is None:
                side = along.cross(Vector((0, 1, 0)) if abs(along.y) < 0.9 else Vector((1, 0, 0))).normalized()
            else:
                side = (side - along * side.dot(along)).normalized()
            other = along.cross(side)
            t = i / (len(points) - 1)
            ring = []
            for k in range(sides + 1):
                angle = k / sides * math.tau
                out = side * math.cos(angle) + other * math.sin(angle)
                uv = (bark[0] + (bark[2] - bark[0]) * k / sides * wrap, bark[3] if i % 2 else bark[1])
                ring.append(self.point(p + out * radius, out, uv, mix(low, high, t)))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                self.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
        return points[-1]

    def shading(self, position, center, size):
        """Normal and brightness for a leaf: part of its own clump, part of the whole crown."""
        own = Vector(((position[i] - center[i]) / size[i] for i in range(3)))
        whole = Vector(((position[i] - self.crown[i]) / self.crown_size[i] for i in range(3)))
        normal = (own.normalized() * 0.6 + whole * 0.5 + UP * 0.22) if own.length > 0.001 else UP
        brightness = 0.36 + 0.34 * own.z + 0.26 * whole.z + 0.14 * min(whole.length, 1.0)
        return normal, brightness

    def filled(self, center, size, detail):
        """The plain shape inside a clump. Always darker than the leaves around it."""
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0)
        indices = {}
        for v in bm.verts:
            wobble = 1 + self.rng.uniform(-0.07, 0.07)
            position = Vector((center[i] + v.co[i] * size[i] * wobble for i in range(3)))
            normal, brightness = self.shading(position, center, size)
            u = 0.5 + 0.5 * v.co.x * 0.98
            w = 0.5 + 0.5 * (v.co.z * 0.75 + v.co.y * 0.25)
            cover = self.filling
            uv = (cover[0] + (cover[2] - cover[0]) * u, cover[1] + (cover[3] - cover[1]) * w)
            indices[v] = self.point(position, normal, uv, mix(self.shade, self.light, brightness * 0.6 + 0.03), 0.25)
        for f in bm.faces:
            self.faces.append(tuple(indices[v] for v in f.verts))
        bm.free()

    def card(self, middle, out, turn, half, leaves, center, size, tint):
        # Shaded as if it lies on the clump, which is how it looks to a camera in front of it.
        right = UP.cross(out)
        right = right.normalized() if right.length > 0.05 else Vector((1, 0, 0))
        up = out.cross(right)
        corners = []
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            offset = (half * (x * math.cos(turn) - y * math.sin(turn)), half * (x * math.sin(turn) + y * math.cos(turn)))
            normal, brightness = self.shading(middle + right * offset[0] + up * offset[1], center, size)
            uv = (leaves[0] if x < 0 else leaves[2], leaves[1] if y < 0 else leaves[3])
            corners.append(self.point(middle, normal, uv, scaled(mix(self.shade, self.light, brightness), tint), 1.0, offset))
        self.faces.append(tuple(corners))

    def clump(self, center, size, cards, card_size, leaves, upright=False, fill=0.64, underside=-0.6):
        """A round mass of leaves. size is a radius for each axis."""
        center, size = Vector(center), Vector(size)
        # Fewer but larger cards further away.
        count = max(2, round(cards * self.pick(1.0, 0.5, 0.2)))
        half = card_size * 0.5 * self.pick(1.0, 1.3, 1.75)
        if self.lod < 2:
            self.filled(center, size * fill, 1)
        start = self.rng.uniform(0, math.tau)
        for i in range(count):
            z = 1 - (i + 0.5) / count * (1 - underside)
            flat = math.sqrt(max(0.0, 1 - z * z))
            angle = start + i * GOLDEN_ANGLE
            out = Vector((math.cos(angle) * flat, math.sin(angle) * flat, z))
            middle = Vector((center[k] + out[k] * size[k] * self.pick(0.80, 0.66, 0.35) for k in range(3)))
            facing = Vector((out.x, out.y, out.z * 0.35)).normalized()
            turn = self.rng.uniform(-0.25, 0.25) if upright else self.rng.uniform(-math.pi, math.pi)
            self.card(middle, facing, turn, half * self.rng.uniform(0.86, 1.14), leaves, center, size, self.rng.uniform(0.92, 1.07))

    def strip(self, path, sides, leaves, colors, along_x=True, normals=None, fold=0.0):
        """A long leaf or frond along a path. sides holds half the width at each point, as a vector.

        With fold, both halves hang down from the middle by that part of their width."""
        across = (-1, 0, 1) if fold else (-1, 1)
        rows = []
        for i, (p, side) in enumerate(zip(path, sides)):
            t = i / (len(path) - 1)
            row = []
            for k in across:
                position = p + side * k - UP * abs(k) * side.length * fold
                normal = normals[i] + side.normalized() * k * 0.45
                a, b = t, 0.5 + k * 0.5
                if not along_x:
                    a, b = b, a
                uv = (leaves[0] + (leaves[2] - leaves[0]) * a, leaves[1] + (leaves[3] - leaves[1]) * b)
                row.append(self.point(position, normal, uv, colors[i], t))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(len(across) - 1):
                self.faces.append((a[k], b[k], b[k + 1], a[k + 1]))


def scaled(color, factor):
    return tuple(c * factor for c in color)


def broadleaf(tree, height, spread, trunk, bark, leaves, clumps, card_size, cards=15, fork=0.36, flat=0.8, lean=0.25, bark_tint=(1, 1, 1), crown_low=0.52, leaf_mix=None):
    """A round tree: a trunk that splits into a branch for every clump of leaves."""
    rng = tree.rng
    middle = height * (crown_low + 1) / 2
    tree.crown = Vector((0, 0, middle))
    tree.crown_size = Vector((spread, spread, height * (1 - crown_low) / 2 * 1.1))
    bend = Vector((rng.uniform(-lean, lean), rng.uniform(-lean, lean), 0))
    split = Vector((0, 0, height * fork)) + bend
    dark = scaled(bark_tint, 0.72)
    sides = tree.pick(8, 5, 3)
    # The trunk goes on into the crown, so there is never a gap below the leaves.
    leader = split.lerp(Vector((0, 0, middle)) + bend, 0.8)
    path = [Vector((0, 0, -0.15)), Vector((0, 0, height * 0.05)), split * 0.55 - bend * 0.2, split, leader]
    radii = [trunk * 1.75, trunk * 1.15, trunk * 0.92, trunk * 0.76, trunk * 0.25]
    keep = tree.pick((0, 1, 2, 3, 4), (0, 1, 3, 4), (0, 4))
    tree.tube([path[k] for k in keep], [radii[k] for k in keep], sides, bark, dark, bark_tint)

    spots = []
    start = rng.uniform(0, math.tau)
    ring = clumps - 2
    for i in range(ring):
        angle = start + i / ring * math.tau + rng.uniform(-0.25, 0.25)
        radius = spread * rng.uniform(0.38, 0.41) * rng.uniform(1.18, 1.38)
        size = spread * rng.uniform(0.47, 0.57)
        low = height * crown_low + size * flat * 0.9
        spots.append((Vector((math.cos(angle) * radius, math.sin(angle) * radius, low + rng.uniform(0, 0.10) * height)), size))
    spots.append((Vector((rng.uniform(-0.1, 0.1) * spread, rng.uniform(-0.1, 0.1) * spread, middle + height * 0.02)), spread * 0.66))
    top = spread * 0.52
    spots.append((Vector((rng.uniform(-0.2, 0.2) * spread, rng.uniform(-0.2, 0.2) * spread, height - top * flat)), top))
    for i, (spot, size) in enumerate(spots):
        spot += bend
        seed = rng.random()
        if tree.lod == 0 and i < clumps - 2:
            elbow = split.lerp(spot, 0.45) - UP * 0.03 * height
            tree.tube([split - UP * trunk * 1.6, elbow, spot], [trunk * 0.5, trunk * 0.33, trunk * 0.12], 4, bark, bark_tint, dark, wrap=0.5)
        # Every clump gets its own random numbers, so all detail levels keep the same layout.
        outer, tree.rng = tree.rng, random.Random(seed)
        picked = leaves if leaf_mix is None or i % 2 else leaf_mix
        tree.clump(spot, (size, size, size * flat), cards, card_size, picked)
        tree.rng = outer


def oak(tree):
    tree.shade, tree.light = (0.14, 0.29, 0.10), (0.58, 0.76, 0.27)
    broadleaf(tree, 7.2, 3.0, 0.34, OAK_BARK, OAK_LEAVES, 7, 1.7, cards=15, fork=0.30, crown_low=0.30, leaf_mix=OAK_LEAVES_UP)


def maple(tree):
    tree.shade, tree.light = (0.50, 0.12, 0.05), (1.0, 0.60, 0.16)
    broadleaf(tree, 6.8, 2.5, 0.25, OAK_BARK, MAPLE_LEAVES, 7, 1.5, cards=15, fork=0.32, flat=0.92, crown_low=0.30, bark_tint=(0.95, 0.9, 0.88))


def cherry(tree):
    tree.shade, tree.light = (0.86, 0.45, 0.53), (1.0, 0.90, 0.90)
    broadleaf(tree, 5.2, 2.7, 0.24, PINE_BARK, BLOSSOM, 7, 1.35, cards=15, fork=0.28, flat=0.66, lean=0.45, crown_low=0.36, bark_tint=(0.72, 0.62, 0.62))


def birch(tree):
    tree.shade, tree.light = (0.26, 0.42, 0.12), (0.75, 0.88, 0.36)
    rng = tree.rng
    height = 8.4
    tree.crown, tree.crown_size = Vector((0, 0, 5.6)), Vector((1.7, 1.7, 3.0))
    bend = Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), 0))
    def trunk_at(z):
        t = z / height
        return bend * math.sin(t * math.pi) + Vector((0, 0, z))
    heights = tree.pick([-0.15, 0.4, 2.0, 3.6, 5.2, 7.4], [-0.15, 0.5, 3.6, 7.0], [-0.15, 6.0])
    tree.tube([trunk_at(z) for z in heights], [0.16 * (1 - max(z, 0) / height * 0.82) * (1.35 if z < 0 else 1) for z in heights], tree.pick(7, 5, 3), BIRCH_BARK, (0.8, 0.79, 0.77), (1, 1, 1))
    start = rng.uniform(0, math.tau)
    for i in range(8):
        t = i / 7
        z = 3.3 + t * 4.3
        width = 1.15 * (1 - 0.50 * t) * rng.uniform(0.9, 1.1)
        reach = 0.72 * (1 - 0.85 * t) if i else 0.55
        angle = start + i * GOLDEN_ANGLE
        spot = trunk_at(z) + Vector((math.cos(angle) * reach, math.sin(angle) * reach, 0))
        seed = rng.random()
        if tree.lod == 0 and i < 6:
            tree.tube([trunk_at(z - 0.75), spot], [0.055, 0.02], 3, BIRCH_BARK, (0.7, 0.68, 0.66), (0.5, 0.48, 0.45), wrap=0.4)
        outer, tree.rng = tree.rng, random.Random(seed)
        tree.clump(spot, (width, width, width * 0.85), 12, 1.3 * (1 - 0.25 * t), SMALL_LEAVES)
        tree.rng = outer


def willow(tree):
    tree.shade, tree.light = (0.23, 0.36, 0.12), (0.72, 0.84, 0.38)
    broadleaf(tree, 6.2, 2.5, 0.36, OAK_BARK, SMALL_LEAVES, 7, 1.5, cards=11, fork=0.36, flat=0.62, crown_low=0.50)
    rng = random.Random(tree.rng.random())
    # Two rings of hanging strands, wider ones further away.
    count = tree.pick(30, 16, 9)
    width = tree.pick(0.52, 0.85, 1.35)
    for i in range(count):
        outer = i % 3 != 0
        angle = i * GOLDEN_ANGLE + rng.uniform(-0.15, 0.15)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        radius = rng.uniform(2.35, 2.85) if outer else rng.uniform(1.4, 1.9)
        top, low = rng.uniform(4.3, 4.8) + (0 if outer else 0.3), rng.uniform(0.8, 1.9)
        steps = tree.pick(4, 2, 2)
        path = []
        for k in range(steps + 1):
            t = k / steps
            path.append(out * (radius - 0.75 * (1 - t) ** 2.5) + UP * (top - (top - low) * t ** 1.15 + 0.1))
        turn = UP.cross(out)
        turn = (turn + out * rng.uniform(-0.45, 0.45)).normalized()
        tint = rng.uniform(0.9, 1.07)
        colors = [scaled(mix(tree.light, tree.shade, 0.30 + k / steps * 0.35 - 0.45 * (k / steps) * (1 - k / steps) + (0.0 if outer else 0.25)), tint) for k in range(steps + 1)]
        tree.strip(path, [turn * width] * (steps + 1), WILLOW, colors, normals=[out + UP * 0.45] * (steps + 1))


def conifer(tree, height, radius, tiers, bare, tip_color=None):
    rng = tree.rng
    tree.tube(tree.pick([(0, 0, -0.15), (0, 0, 0.35), (0, 0, height * 0.9)], [(0, 0, -0.15), (0, 0, height * 0.8)]),
              tree.pick([0.33, 0.2, 0.03], [0.26, 0.04]), tree.pick(7, 4, 3), PINE_BARK, (0.7, 0.7, 0.7), (0.9, 0.9, 0.9))
    # Dark filled cone behind the branches.
    sides = tree.pick(9, 6, 4)
    low, top = bare + height * 0.05, height * 0.93
    rows = []
    for z, r in ((low, radius * 0.46), (low + (top - low) * 0.5, radius * 0.24), (top, 0.02)):
        row = []
        for k in range(sides + 1):
            out = Vector((math.cos(k / sides * math.tau), math.sin(k / sides * math.tau), 0))
            uv = (FILLED[0] + (FILLED[2] - FILLED[0]) * abs(2 * k / sides - 1), FILLED[1] + (FILLED[3] - FILLED[1]) * (z - low) / (top - low))
            row.append(tree.point(out * r + UP * z, out + UP * 0.4, uv, scaled(tree.shade, 0.9), 0.0))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            tree.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    count = tree.pick(tiers, round(tiers * 0.8), 6)
    for i in range(count):
        t = i / (count - 1)
        z = bare + (height * 0.945 - bare) * (1 - (1 - t) ** 1.12)
        reach = radius * (1 - t) ** 0.88 + 0.30
        branches = max(4, round(tree.pick(9, 6, 4) * (1 - 0.45 * t)))
        for k in range(branches):
            angle = (k + 0.5 * (i % 2)) / branches * math.tau + rng.uniform(-0.12, 0.12)
            out = Vector((math.cos(angle), math.sin(angle), 0))
            length = reach * rng.uniform(0.88, 1.1)
            drop = length * (0.98 - 0.18 * t) + rng.uniform(-0.04, 0.04)
            base = UP * (z + length * 0.62) + out * 0.02
            tip = base + out * length - UP * drop
            half = max(length * tree.pick(0.56, 0.72, 1.0), 0.26)
            side = UP.cross(out) * half
            path = [base, base.lerp(tip, 0.55) + UP * length * 0.09, tip] if tree.lod == 0 and t < 0.75 else [base, tip]
            tint = rng.uniform(0.9, 1.1)
            colors = []
            for step in range(len(path)):
                s = step / (len(path) - 1)
                color = mix(tree.shade, tree.light, 0.12 + 0.62 * s + 0.26 * t)
                if tip_color:
                    color = mix(color, tip_color, -0.45 + 1.4 * s)
                colors.append(scaled(color, tint))
            normals = [out * 0.8 + UP * (0.55 + 0.25 * step) for step in range(len(path))]
            tree.strip(path, [side] * len(path), FIR, colors, along_x=False, normals=normals, fold=0.5)
    # The very top.
    for turn in range(2):
        side = Vector((math.cos(turn * math.pi / 2), math.sin(turn * math.pi / 2), 0)) * tree.pick(0.26, 0.3, 0.5)
        color = tip_color or tree.light
        path = [UP * (height * tree.pick(0.90, 0.88, 0.80)), UP * height]
        tree.strip(path, [side, side], FIR, [color, color], along_x=False, normals=[UP + side, UP + side])


def pine(tree):
    tree.shade, tree.light = (0.11, 0.23, 0.10), (0.45, 0.64, 0.27)
    conifer(tree, 8.6 + tree.rng.uniform(-0.6, 0.6), 2.1, 11, 0.85)


def pine_snowy(tree):
    tree.shade, tree.light = (0.10, 0.22, 0.20), (0.40, 0.58, 0.48)
    conifer(tree, 8.6 + tree.rng.uniform(-0.6, 0.6), 2.1, 11, 0.85, tip_color=(0.95, 0.98, 1.0))


def cypress(tree):
    tree.shade, tree.light = (0.08, 0.20, 0.10), (0.38, 0.56, 0.26)
    rng = tree.rng
    height = 7.8 + rng.uniform(-0.5, 0.5)
    tree.crown, tree.crown_size = Vector((0, 0, height * 0.52)), Vector((0.95, 0.95, height * 0.5))
    tree.tube([(0, 0, -0.15), (0, 0, 1.2)], [0.24, 0.15], tree.pick(7, 5, 3), OAK_BARK, (0.7, 0.7, 0.7), (0.8, 0.8, 0.8))
    for i in range(5):
        t = i / 4
        width = (0.80, 0.92, 0.82, 0.60, 0.34)[i]
        tall = height * (0.17, 0.18, 0.18, 0.16, 0.13)[i]
        seed = rng.random()
        outer, tree.rng = tree.rng, random.Random(seed)
        tree.clump((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), 0.45 + tall + (height - 1.5 - tall) * t * 0.93), (width, width, tall), (16, 16, 14, 11, 8)[i], 1.15 * (1 - 0.4 * t), CYPRESS, upright=True, fill=0.72, underside=-0.85)
        tree.rng = outer


def palm(tree):
    tree.shade, tree.light = (0.20, 0.38, 0.12), (0.60, 0.80, 0.29)
    rng = tree.rng
    height = 6.4 + rng.uniform(-0.5, 0.7)
    lean = rng.uniform(0.9, 1.7)
    turn = rng.uniform(0, math.tau)
    way = Vector((math.cos(turn), math.sin(turn), 0))
    steps = tree.pick(7, 4, 2)
    path = [way * lean * (k / steps) ** 1.7 + UP * (-0.15 + (height + 0.15) * k / steps) for k in range(steps + 1)]
    radii = [0.25 if k == 0 else 0.185 - 0.065 * k / steps for k in range(steps + 1)]
    top = tree.tube(path, radii, tree.pick(8, 5, 3), PALM_BARK, (0.78, 0.78, 0.78), (1, 1, 1))
    count = tree.pick(17, 12, 8)
    for i in range(count):
        t = (i + 0.5) / count
        angle = i * GOLDEN_ANGLE + rng.uniform(-0.15, 0.15)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        # Young fronds stand up in the middle, old ones hang.
        rise = 1.15 - 1.35 * t
        length = 2.75 * (0.78 + 0.3 * math.sin(t * math.pi)) * rng.uniform(0.92, 1.08)
        parts = tree.pick(5, 3, 2)
        heading = math.atan2(rise, 1.0)
        spot = top + UP * 0.02
        frond, normals = [spot.copy()], []
        for k in range(parts):
            step = length / parts
            spot = spot + (out * math.cos(heading) + UP * math.sin(heading)) * step
            normals.append(UP * math.cos(heading) - out * math.sin(heading))
            frond.append(spot.copy())
            heading = max(heading - (1.55 + 0.35 * t) / parts, -1.45)
        normals.append(normals[-1])
        half = tree.pick(0.56, 0.62, 0.72)
        side = UP.cross(out) * half
        tint = rng.uniform(0.92, 1.08)
        colors = [scaled(mix(tree.shade, tree.light, 0.25 + 0.75 * (k / parts) + 0.35 * (1 - t) - 0.2), tint) for k in range(parts + 1)]
        tree.strip(frond, [side] * (parts + 1), PALM, colors, normals=[n * 0.7 + UP * 0.5 + out * 0.2 for n in normals], fold=0.45)
    if tree.lod == 0:
        for i in range(3):
            angle = turn + 0.6 + i * 2.1
            spot = top + Vector((math.cos(angle) * 0.17, math.sin(angle) * 0.17, -0.16))
            tree.nut(spot, 0.125)


def nut(self, center, radius):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    uv = ((PALM_BARK[0] + PALM_BARK[2]) / 2, (PALM_BARK[1] + PALM_BARK[3]) / 2)
    index = {v: self.point(center + v.co, v.co, uv, (0.62, 0.46, 0.34)) for v in bm.verts}
    self.faces.extend(tuple(index[v] for v in f.verts) for f in bm.faces)
    bm.free()


Tree.nut = nut


def acacia(tree):
    tree.shade, tree.light = (0.24, 0.31, 0.10), (0.66, 0.72, 0.30)
    rng = tree.rng
    height = 5.6
    tree.crown, tree.crown_size = Vector((0, 0, height * 0.86)), Vector((3.1, 3.1, 1.0))
    bend = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0))
    split = Vector((0, 0, 1.9)) + bend
    tree.tube([(0, 0, -0.15), (bend * 0.2 + UP * 0.35), split], [0.38, 0.24, 0.18], tree.pick(7, 5, 3), OAK_BARK, (0.75, 0.72, 0.7), (1, 0.95, 0.9))
    start = rng.uniform(0, math.tau)
    for i in range(6):
        middle = i == 5
        angle = start + i / 5 * math.tau + rng.uniform(-0.2, 0.2)
        radius = 0.0 if middle else rng.uniform(1.5, 2.0)
        size = 1.45 if middle else rng.uniform(1.15, 1.45)
        spot = bend + Vector((math.cos(angle) * radius, math.sin(angle) * radius, height * (0.92 if middle else rng.uniform(0.80, 0.88))))
        seed = rng.random()
        if tree.lod < 2:
            elbow = split.lerp(spot, 0.5) + Vector((spot.x, spot.y, 0)) * 0.12
            tree.tube(tree.pick([split - UP * 0.1, elbow, spot], [split - UP * 0.1, spot]), tree.pick([0.13, 0.085, 0.03], [0.12, 0.03]), tree.pick(4, 3), OAK_BARK, (1, 0.95, 0.9), (0.7, 0.66, 0.62), wrap=0.5)
        outer, tree.rng = tree.rng, random.Random(seed)
        tree.clump(spot, (size, size, size * 0.36), 15, 1.25, SMALL_LEAVES, underside=-0.35)
        tree.rng = outer


def dead(tree):
    rng = tree.rng
    pale, dark = (1.0, 0.97, 0.95), (0.72, 0.69, 0.67)

    def grow(start, way, length, radius, depth, seed):
        rng = random.Random(seed)
        steps = tree.pick((4, 3, 2)[depth], (3, 2, 1)[depth], (2, 1, 1)[depth])
        spot, path = start.copy(), [start.copy()]
        joints = []
        for k in range(4):
            way = (way + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 0.6))) * (0.12 + 0.13 * depth)).normalized()
            spot = spot + way * length / 4
            joints.append((spot.copy(), way.copy()))
        path += [joints[round((k + 1) * 4 / steps) - 1][0] for k in range(steps)]
        radii = [radius * (1 - 0.72 * k / steps) for k in range(steps + 1)]
        if depth == 0:
            path.insert(0, start - UP * 0.35)
            radii.insert(0, radius * 1.7)
        tree.tube(path, radii, tree.pick((8, 5, 3)[depth], (5, 3, 3)[depth], 3), OAK_BARK, dark, pale, wrap=(1.0, 0.6, 0.3)[depth])
        if depth == 2 or (tree.lod == 2 and depth == 1):
            for _ in range(4):
                rng.random()
            return
        for k in range((6, 4)[depth]):
            joint, heading = joints[min(1 + k // (2 if depth == 0 else 1), 3)]
            angle = k * GOLDEN_ANGLE + seed * 7
            side = Vector((math.cos(angle), math.sin(angle), 0.55))
            grow(joint - heading * length * 0.04 * (k % 2), (heading * 0.45 + side).normalized(), length * (0.62 - 0.05 * k), radius * (0.50 - 0.045 * k), depth + 1, seed * 3.1 + k * 1.7 + depth)

    grow(Vector((0, 0, 0.2)), UP, 4.6, 0.26, 0, rng.uniform(0, 100))


SPECIES = {f.__name__: f for f in (oak, maple, cherry, birch, willow, pine, pine_snowy, cypress, palm, acacia, dead)}


def build(species, variant, lod, table):
    # The same seed for every detail level keeps the shape in place when they swap.
    tree = Tree(lod, f"{species}{variant}")
    table[species](tree)
    mesh = bpy.data.meshes.new(f"LOD{lod}")
    mesh.from_pydata(tree.verts, [], tree.faces)
    corners = [loop.vertex_index for loop in mesh.loops]
    uv = mesh.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", [c for i in corners for c in tree.uvs[i]])
    offsets = mesh.uv_layers.new(name="Offset")
    offsets.data.foreach_set("uv", [c for i in corners for c in tree.offsets[i]])
    color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    color.data.foreach_set("color", [c for rgba in tree.colors for c in rgba])
    mesh.color_attributes.active_color = color
    uv = mesh.uv_layers["UVMap"]
    uv.active_render = True
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    # Stored as they are: normals_split_custom_set() can't handle leaf cards without any area.
    normals = mesh.attributes.new("custom_normal", "FLOAT_VECTOR", "POINT")
    normals.data.foreach_set("vector", [c for normal in tree.normals for c in normal])
    obj = bpy.data.objects.new(f"{species}_{variant}_LOD{lod}", mesh)
    return obj, sum(len(f) - 2 for f in tree.faces)


def export_all(table, variants, output, blend, names=()):
    """Builds and exports everything in a table of names and functions, or only the given names."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    output.mkdir(exist_ok=True)
    for row, species in enumerate(names or table):
        for variant in range(1, variants + 1):
            name = f"{species}_{variant}"
            bpy.ops.object.select_all(action="DESELECT")
            counts = []
            for lod in range(LODS):
                obj, triangles = build(species, variant, lod, table)
                bpy.context.scene.collection.objects.link(obj)
                obj.select_set(True)
                counts.append(triangles)
            bpy.ops.export_scene.gltf(filepath=str(output / f"{name}.glb"), export_format="GLB", export_yup=True, use_selection=True,
                                      export_animations=False, export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
            broken = sum(1 for o in bpy.context.selected_objects for v, n in zip(o.data.vertices, o.data.attributes["custom_normal"].data) if (v.normal - n.vector).length > 0.02)
            print("TREE", name, "TRIANGLES", counts, "WRONG NORMALS", broken)
            # Side by side in the .blend, to look at.
            for lod, obj in enumerate(o for o in bpy.context.selected_objects):
                obj.location = (row * 8, variant * 8 + lod * 20, 0)
    if not names:
        bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)


if __name__ == "__main__":
    export_all(SPECIES, VARIANTS, OUTPUT, HERE / "trees.blend", sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
