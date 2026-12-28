"""Builds the undergrowth and exports it to ../plants/<name>.glb, each with three detail levels.

Run: blender --background --python <full path to>/plants.py                all plants
     blender --background --python <full path to>/plants.py -- bush fern    only these

Made with the tools of trees.py, so read that first. The texture is plant_atlas.png. Small plants come
in patches of about a meter, which takes far fewer objects than single ones. Logs and other wood that
arrows can hit are in wood.py.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import trees
from trees import GOLDEN_ANGLE, UP, mix, scaled

OUTPUT = HERE.parent / "plants"
VARIANTS = 2


# Atlas cells as (left, bottom, right, top), matching plant_atlas.py.
def cell(column, row, width=1, inset=0.012, low_inset=None):
    low = inset if low_inset is None else low_inset
    return (column / 4 + inset, 1 - (row + 1) / 3 + low, (column + width) / 4 - inset, 1 - row / 3 - inset)


# Grass and reeds are cut off at the bottom, below which their cells are empty.
GRASS, REEDS = cell(0, 0, low_inset=0.014), cell(1, 0, low_inset=0.014)
FERN = cell(2, 0, 2, inset=0.016)
DAISY, FLOWER, GROUND_LEAVES = cell(0, 1), cell(1, 1), cell(2, 1)
PLAIN = cell(3, 1, inset=0.05)
BUSH_LEAVES, BUSH_FILLED = cell(0, 2), cell(1, 2, inset=0.04)
BARK = cell(2, 2, inset=0.010)


def around(rng, i, count, spread):
    """Evenly spread spots inside a circle."""
    angle = i * GOLDEN_ANGLE + rng.uniform(-0.3, 0.3)
    far = math.sqrt((i + 0.4) / count) * spread
    return Vector((math.cos(angle) * far, math.sin(angle) * far, 0))


def upright(plant, foot, angle, width, height, leaves, low, high, lean=0.0):
    """A flat piece that stands on the ground. Lit like the ground, so it blends in with it."""
    side = Vector((math.cos(angle), math.sin(angle), 0)) * width / 2
    tip = Vector((-math.sin(angle), math.cos(angle), 0)) * lean + UP * height
    corners = [
        plant.point(foot - side, UP, (leaves[0], leaves[1]), low),
        plant.point(foot + side, UP, (leaves[2], leaves[1]), low),
        plant.point(foot + side + tip, UP, (leaves[2], leaves[3]), high, 0.9),
        plant.point(foot - side + tip, UP, (leaves[0], leaves[3]), high, 0.9),
    ]
    plant.faces.append(tuple(corners))


def facing(plant, middle, half, leaves, color, flutter=0.7, turn=0.0):
    """A flat piece that always faces the camera."""
    corners = []
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        offset = (half * (x * math.cos(turn) - y * math.sin(turn)), half * (x * math.sin(turn) + y * math.cos(turn)))
        uv = (leaves[0] if x < 0 else leaves[2], leaves[1] if y < 0 else leaves[3])
        corners.append(plant.point(middle, UP, uv, color, flutter, offset))
    plant.faces.append(tuple(corners))


GRASS_LOW, GRASS_HIGH = (0.42, 0.64, 0.17), (0.60, 0.84, 0.25)


def tufts(plant, count, spread, height, low=GRASS_LOW, high=GRASS_HIGH, leaves=GRASS, wide=1.0):
    rng = plant.rng
    kept = plant.pick(count, count, max(count // 2, 2))
    for i in range(count):
        foot = around(rng, i, count, spread) - UP * 0.04
        tall = height * rng.uniform(0.75, 1.15)
        angle = rng.uniform(0, math.pi)
        tint = rng.uniform(0.88, 1.10)
        lean = rng.uniform(-0.12, 0.12) * tall
        if i >= kept:
            continue
        for k in range(plant.pick(2, 1, 1)):
            size = wide * tall * plant.pick(1.0, 1.15, 1.5)
            upright(plant, foot, angle + k * math.pi / 2, size, tall, leaves, scaled(low, tint), scaled(high, tint), lean)


def grass(plant):
    tufts(plant, 6, 0.62, 0.40, wide=1.15)


def tall_grass(plant):
    tufts(plant, 6, 0.55, 0.78, (0.44, 0.62, 0.18), (0.76, 0.86, 0.36))


def reeds(plant):
    tufts(plant, 5, 0.55, 1.75, (0.36, 0.52, 0.18), (0.64, 0.80, 0.32), REEDS, 0.8)


def blossoms(plant, count, spread, leaves, colors, low, high, size):
    rng = plant.rng
    tufts(plant, 3, spread * 0.7, high * 0.95, wide=1.4)
    kept = plant.pick(count, count, count // 2)
    for i in range(count):
        middle = around(rng, i, count, spread) + UP * rng.uniform(low, high)
        color = scaled(rng.choice(colors), rng.uniform(0.92, 1.0))
        half = size / 2 * rng.uniform(0.8, 1.15)
        if i < kept:
            facing(plant, middle, half * plant.pick(1.0, 1.1, 1.5), leaves, color, turn=rng.uniform(-0.5, 0.5))


def daisies(plant):
    blossoms(plant, 9, 0.65, DAISY, [(1, 1, 1)], 0.22, 0.42, 0.15)


def bluebells(plant):
    blossoms(plant, 11, 0.62, FLOWER, [(0.50, 0.52, 1.0), (0.66, 0.50, 1.0), (0.42, 0.62, 1.0)], 0.18, 0.44, 0.13)


def poppies(plant):
    blossoms(plant, 8, 0.65, FLOWER, [(1.0, 0.34, 0.20), (1.0, 0.46, 0.22), (1.0, 0.74, 0.20)], 0.25, 0.48, 0.16)


def ground_leaves(plant):
    """Low leaves for the shade under trees."""
    rng = plant.rng
    count = 9
    kept = plant.pick(9, 6, 3)
    for i in range(count):
        spot = around(rng, i, count, 0.55)
        half = rng.uniform(0.15, 0.22)
        tint = rng.uniform(0.75, 1.1)
        turn = rng.uniform(-math.pi, math.pi)
        if i < kept:
            half *= plant.pick(1.0, 1.25, 1.7)
            facing(plant, spot + UP * half * 0.62, half, GROUND_LEAVES, scaled((0.36, 0.62, 0.17), tint), 0.3, turn)


def fern(plant):
    rng = plant.rng
    count = plant.pick(11, 8, 5)
    start = rng.uniform(0, math.tau)
    for i in range(count):
        angle = start + i * GOLDEN_ANGLE
        out = Vector((math.cos(angle), math.sin(angle), 0))
        # The inner fronds are younger and stand more upright.
        inner = i / count
        length = rng.uniform(0.85, 1.05) * (1 - 0.25 * inner)
        rise = 0.62 + 0.30 * inner
        reach = length * (1 - 0.45 * inner)
        steps = plant.pick(4, 2, 2)
        path, normals, colors = [], [], []
        for k in range(steps + 1):
            t = k / steps
            path.append(out * reach * t + UP * (rise * length * math.sin(t * 2.25) - 0.03))
            normals.append(UP * 0.8 + out * (t - 0.2))
            colors.append(scaled(mix((0.13, 0.30, 0.09), (0.46, 0.74, 0.24), 0.15 + t * 0.85), rng.uniform(0.94, 1.05)))
        side = UP.cross(out) * 0.21 * length * plant.pick(1.0, 1.15, 1.5)
        plant.strip(path, [side] * (steps + 1), FERN, colors, normals=normals, fold=plant.pick(0.35, 0.0, 0.0))


def leafy(plant, clumps, card_size, cards):
    plant.filling = BUSH_FILLED
    top = max(center[2] + size[2] for center, size in clumps)
    wide = max(math.hypot(center[0], center[1]) + size[0] for center, size in clumps)
    plant.crown, plant.crown_size = Vector((0, 0, top * 0.35)), Vector((wide, wide, top * 0.7))
    for center, size in clumps:
        plant.clump(center, size, cards, card_size, BUSH_LEAVES, underside=-0.25, fill=0.74)


def bush(plant):
    rng = plant.rng
    plant.shade, plant.light = (0.13, 0.28, 0.10), (0.50, 0.74, 0.25)
    turn = rng.uniform(0, math.tau)
    clumps = [((0, 0, 0.52), (0.72, 0.72, 0.60))]
    for k in range(2):
        angle = turn + k * rng.uniform(2.2, 3.4)
        clumps.append(((math.cos(angle) * 0.62, math.sin(angle) * 0.62, 0.34), (0.52, 0.52, 0.42)))
    leafy(plant, clumps, 0.62, 12)


def flower_bush(plant):
    """Lighter than the other one, with blossoms."""
    rng = plant.rng
    plant.shade, plant.light = (0.18, 0.34, 0.12), (0.56, 0.78, 0.32)
    leafy(plant, [((0, 0, 0.50), (0.66, 0.66, 0.56)), ((0.42, 0.25, 0.32), (0.44, 0.44, 0.36))], 0.55, 12)
    count = plant.pick(16, 10, 5)
    for i in range(16):
        z = 0.95 - i / 16 * 0.9
        flat = math.sqrt(1 - z * z)
        angle = i * GOLDEN_ANGLE
        middle = Vector((math.cos(angle) * flat * 0.74, math.sin(angle) * flat * 0.74, 0.50 + z * 0.62))
        half = rng.uniform(0.06, 0.085)
        if i < count:
            facing(plant, middle, half * plant.pick(1.0, 1.2, 1.7), FLOWER, (1.0, 0.72, 0.84), 0.9, rng.uniform(-1, 1))


def mushrooms(plant):
    rng = plant.rng
    for i in range(4):
        foot = around(rng, i, 4, 0.30) - UP * 0.02
        tall = rng.uniform(0.10, 0.20) * (1.25 if i == 0 else 1)
        lean = Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), tall))
        width = tall * rng.uniform(0.50, 0.62)
        if plant.lod == 2 and i > 1:
            continue
        sides = plant.pick(8, 5, 4)
        plant.tube([foot, foot + lean], [tall * 0.17, tall * 0.13], plant.pick(5, 3, 3), PLAIN, (0.72, 0.66, 0.54), (0.97, 0.93, 0.84))
        cap = foot + lean
        rings = plant.pick([(-0.10, 1.0), (0.18, 0.92), (0.44, 0.58), (0.56, 0.02)], [(-0.10, 1.0), (0.30, 0.78), (0.56, 0.02)], [(-0.10, 1.0), (0.56, 0.02)])
        plant.tube([cap + UP * width * z for z, _ in rings], [width * r for _, r in rings], sides, PLAIN, (0.72, 0.16, 0.09), (0.95, 0.30, 0.16))


def sticks(plant):
    """A fallen branch and a few twigs, lying on the ground."""
    rng = plant.rng
    pale, dark = (1.25, 1.15, 1.0), (0.85, 0.78, 0.7)

    def branch(start, angle, length, radius, side_twigs):
        along = Vector((math.cos(angle), math.sin(angle), 0))
        across = Vector((-along.y, along.x, 0))
        bend = rng.uniform(-0.12, 0.12) * length
        steps = plant.pick(3, 2, 1)
        points = [start + along * length * k / steps + across * bend * math.sin(k / steps * math.pi) + UP * (radius * 0.7 + 0.05 * length * (k / steps) ** 2) for k in range(steps + 1)]
        plant.tube(points, [radius * (1 - 0.65 * k / steps) for k in range(steps + 1)], plant.pick(5, 3, 3), BARK, dark, pale, wrap=0.4)
        for k in range(side_twigs):
            t = 0.35 + 0.25 * k
            turn = angle + (0.75 if k % 2 else -0.8) * rng.uniform(0.8, 1.2)
            spot = start + along * length * t + across * bend * math.sin(t * math.pi) + UP * radius * 0.7
            tip = spot + Vector((math.cos(turn), math.sin(turn), rng.uniform(0.05, 0.35))) * length * rng.uniform(0.26, 0.38)
            if plant.lod < 2:
                plant.tube([spot, tip], [radius * 0.5, radius * 0.15], 3, BARK, dark, pale, wrap=0.3)

    angle = rng.uniform(0, math.tau)
    branch(Vector((-0.55 * math.cos(angle), -0.55 * math.sin(angle), 0)), angle, 1.25, 0.040, 3)
    branch(Vector((0.25, -0.30, 0)), angle + rng.uniform(0.7, 1.4), 0.62, 0.020, 0)
    branch(Vector((-0.30, 0.32, 0)), angle + rng.uniform(1.8, 2.6), 0.50, 0.018, 0)


PLANTS = {f.__name__: f for f in (grass, tall_grass, reeds, daisies, bluebells, poppies, ground_leaves, fern, bush, flower_bush, mushrooms, sticks)}

if __name__ == "__main__":
    trees.export_all(PLANTS, VARIANTS, OUTPUT, HERE / "plants.blend", sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
