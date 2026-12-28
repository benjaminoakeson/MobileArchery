"""Builds the cave of level 1 and exports it to ../rocks/cave_<part>.glb.

Run: blender --background --python <full path to>/cave.py

The cave is made to fit the trench in the ground of level 1: it follows LINE, and all parts go in the
same place, at ORIGIN. It is made of blocks like the other rocks, see rocks.py. The light of the
torches is painted on, since the game has no shadows to keep the sun out.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.append(str(Path(__file__).resolve().parent))
import rocks

# Down the middle of the cave from the northern entrance: X and Z in the level, half the width.
LINE = [
    (-141.00, -139.00, 4.20),
    (-141.26, -135.97, 4.20),
    (-141.96, -133.05, 4.20),
    (-142.99, -130.22, 4.20),
    (-144.27, -127.45, 4.22),
    (-145.68, -124.73, 4.78),
    (-147.11, -122.02, 5.90),
    (-148.48, -119.31, 7.24),
    (-149.68, -116.57, 8.49),
    (-150.61, -113.77, 9.33),
    (-151.16, -110.91, 9.42),
    (-151.29, -107.96, 8.59),
    (-151.06, -104.97, 7.22),
    (-150.50, -101.96, 5.76),
    (-149.68, -98.97, 4.69),
    (-148.63, -96.02, 4.37),
    (-147.41, -93.15, 4.30),
    (-146.06, -90.39, 4.25),
    (-144.64, -87.77, 4.21),
    (-143.20, -85.32, 4.20),
]
ORIGIN = (-146.0, -112.0)
# Middle of the chamber, where the roof is open.
CHAMBER = (-151.0, -112.0)
STEP = 4.0
# X and Z in the level, and height above the floor. The torches in the level stand here.
TORCHES = [(-146.16, -130.37, 2.3), (-143.65, -115.31, 2.3), (-159.28, -107.81, 2.3), (-144.19, -95.69, 2.3)]
TORCH_COLOR = Vector((1.0, 0.62, 0.30))
TORCH_REACH = 6.0
PARTS = ("north", "chamber", "south")


def place(x, z):
    """From the level to Blender, where Y points north."""
    return Vector((x - ORIGIN[0], ORIGIN[1] - z, 0))


points = [(place(x, z), wide) for x, z, wide in LINE]
lengths = [0.0]
for (a, _), (b, _) in zip(points, points[1:]):
    lengths.append(lengths[-1] + (b - a).length)
LENGTH = lengths[-1]


def sample(along):
    """The place, the direction and half the width, this far from the northern entrance."""
    at = min(max(along, 0.0), LENGTH)
    i = max(k for k in range(len(points) - 1) if lengths[k] <= at)
    part = (at - lengths[i]) / (lengths[i + 1] - lengths[i])
    (a, wide_a), (b, wide_b) = points[i], points[i + 1]
    way = (b - a).normalized()
    return a.lerp(b, part) + way * (along - at), way, wide_a + (wide_b - wide_a) * part


def get_roof(wide):
    return 5.7 + (wide - 4.2) * 0.9


def spike(rock, base, length, wide):
    """Hangs from the roof, or stands on the floor."""
    rng = rock.rng
    lean = Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0)) * abs(length)
    ring = [Vector((math.cos(k * math.tau / 6) * wide * rng.uniform(0.8, 1.2), math.sin(k * math.tau / 6) * wide * rng.uniform(0.8, 1.2), 0)) for k in range(6)]
    rock.shape([base + p - Vector((0, 0, length * 0.25)) for p in ring] + [base + p * 0.55 + lean * 0.4 + Vector((0, 0, length * 0.4)) for p in ring] + [base + p * 0.12 + lean + Vector((0, 0, length)) for p in ring[::2]], bevel=0)


def build():
    rock = rocks.Rock("cave")
    rng = rock.rng
    parts = []

    def done(along):
        while len(parts) < len(rock.blocks):
            parts.append("north" if along < LENGTH * 0.30 else "south" if along > LENGTH * 0.70 else "chamber")

    count = round(LENGTH / STEP)
    for i in range(count + 1):
        along = LENGTH * i / count
        middle, way, wide = sample(along)
        across = Vector((-way.y, way.x, 0))
        angle = math.atan2(way.y, way.x)
        roof = get_roof(wide)
        for side in (-1, 1):
            long = 5.4 + (wide - 4.2) * 0.45
            top = roof * 0.62
            rock.block(middle + across * side * (wide + 1.7 + rng.uniform(-0.3, 0.4)) + Vector((0, 0, (top - 1.5) / 2)), (long, 3.8, top + 2.3), cuts=6, depth=(0.74, 0.93), bevel=0.15,
                       turn=angle + rng.uniform(-0.22, 0.22), lean=0.06, flatness=0.6)
            rock.block(middle + across * side * (wide + 1.1 + rng.uniform(-0.3, 0.3)) + Vector((0, 0, roof * 0.78 + 0.5)), (long, 4.2, roof * 0.55 + 2.0), cuts=5, depth=(0.74, 0.92), bevel=0.12,
                       turn=angle + rng.uniform(-0.25, 0.25), lean=0.09, flatness=0.6)
            if 0 < i < count and rng.random() < 0.55:
                spike(rock, middle + across * side * (wide - rng.uniform(0.0, 0.5)) + way * rng.uniform(-1.5, 1.5), rng.uniform(0.7, 1.7), rng.uniform(0.25, 0.42))
        if wide < 6.6:
            rock.block(middle + Vector((0, 0, roof + 1.2 + rng.uniform(-0.25, 0.25))), (5.6, wide * 2 + 6.5, 2.6), cuts=6, depth=(0.80, 0.94), bevel=0.14, turn=angle + rng.uniform(-0.15, 0.15), lean=0.07)
            for _ in range(2 if 0 < i < count else 0):
                spike(rock, middle + across * rng.uniform(-0.75, 0.75) * wide + way * rng.uniform(-1.8, 1.8) + Vector((0, 0, roof + 0.15)), -rng.uniform(0.6, 1.5), rng.uniform(0.2, 0.38))
        done(along)

    # The roof of the chamber, around the opening.
    center = place(*CHAMBER)
    roof = get_roof(max(wide for _, wide in points))
    for i in range(10):
        angle = math.tau * i / 10 + rng.uniform(-0.1, 0.1)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        rock.block(center + out * rng.uniform(6.9, 7.5) + Vector((0, 0, roof + 0.7 + rng.uniform(-0.4, 0.5))), (8.2, 5.6, 3.0), cuts=6, depth=(0.78, 0.94), bevel=0.15, turn=angle + rng.uniform(-0.12, 0.12), lean=0.08)
        spike(rock, center + out * rng.uniform(5.0, 7.5) + Vector((0, 0, roof - 0.6)), -rng.uniform(1.0, 2.4), rng.uniform(0.3, 0.5))
        done(LENGTH / 2)

    # Around both entrances, up to the top of the ridge.
    for along, outward in ((0.0, -1), (LENGTH, 1)):
        middle, way, wide = sample(along)
        out = way * outward
        across = Vector((-out.y, out.x, 0))
        angle = math.atan2(out.y, out.x)
        roof = get_roof(wide)
        for side in (-1, 1):
            rock.block(middle + out * rng.uniform(1.6, 2.2) + across * side * (wide + 2.5) + Vector((0, 0, 3.0)), (4.6, 5.0, 9.4), cuts=7, depth=(0.70, 0.90), bevel=0.22, turn=angle + rng.uniform(-0.3, 0.3), lean=0.05, flatness=0.7)
            rock.block(middle + out * rng.uniform(1.0, 2.4) + across * side * (wide + 6.4) + Vector((0, 0, 1.6)), (4.4, 5.0, 6.8), cuts=7, depth=(0.70, 0.90), bevel=0.22, turn=angle + rng.uniform(-0.5, 0.5), lean=0.06, flatness=0.7)
            rock.block(middle + out * 3.6 + across * side * (wide + 1.6 + rng.uniform(0, 1.2)) + Vector((0, 0, 0.3)), (1.8, 1.7, 1.6), cuts=6, bevel=0.1, turn=rng.uniform(0, 3))
        rock.block(middle + out * 1.5 + Vector((0, 0, roof + 1.7)), (4.4, wide * 2 + 7.0, 3.4), cuts=7, depth=(0.76, 0.92), bevel=0.22, turn=angle + rng.uniform(-0.1, 0.1), lean=0.04)
        for back, top in ((1.2, 10.5), (4.4, 14.5), (8.2, 21.5)):
            for side in (-1, 1):
                rock.block(middle - out * (back + rng.uniform(-0.5, 0.5)) + across * side * rng.uniform(4.0, 4.8) + Vector((0, 0, (top + roof) / 2)), (4.8, 10.5, top - roof + 1.0), cuts=7, depth=(0.72, 0.90), bevel=0.2, turn=angle + rng.uniform(-0.2, 0.2), lean=0.05, flatness=0.7)
        done(along)

    # A second layer over the gaps between the blocks of the roof, so that no sky shows through.
    for i in range(count):
        along = LENGTH * (i + 0.5) / count
        middle, way, wide = sample(along)
        if wide < 7.0:
            rock.block(middle + Vector((0, 0, get_roof(wide) + 2.9)), (5.0, wide * 2 + 7.0, 2.4), cuts=4, depth=(0.88, 0.96), bevel=0.14, turn=math.atan2(way.y, way.x), lean=0.02)
        done(along)
    return rock, parts


def main():
    rock, parts = build()
    meshes = [rocks.hull(p) for p in rock.blocks]
    everything = BVHTree.FromPolygons(
        [v.co.copy() for bm in meshes for v in bm.verts],
        [[v.index + start for v in f.verts] for bm, start in zip(meshes, rocks.offsets(meshes)) for f in bm.faces])
    rays = rocks.get_rays(120)
    torches = [place(x, z) + Vector((0, 0, high)) for x, z, high in TORCHES]

    def shade(position, normal):
        start = position + normal * 0.04
        seen = total = 0.0
        for ray in rays:
            ray = ray if ray.dot(normal) > 0 else -ray
            weight = ray.dot(normal)
            total += weight
            if ray.z < -0.02 or everything.ray_cast(start, ray, 80.0)[0] is not None:
                continue
            seen += weight
        seen /= total
        # The game lights sides that face down the least, so they get a little more here.
        daylight = 0.27 + 0.16 * max(-normal.z, 0) + 0.73 * min(seen * 2.0, 1) ** 0.75
        color = Vector((0.92, 0.97, 1.08)) * daylight if seen < 0.25 else Vector((1, 1, 1)) * daylight
        # Those sides also get the green of the sky's lower half. This evens it out.
        down = min(max(0.25 - normal.z, 0) / 0.75, 1)
        color = Vector((color.x * (1 + 0.22 * down), color.y * (1 - 0.20 * down), color.z * (1 + 0.22 * down)))
        for torch in torches:
            way = torch - start
            far = way.length
            if far > TORCH_REACH * 2.5:
                continue
            blocked = everything.ray_cast(start, way.normalized(), far - 0.5)[0] is not None
            facing = max(way.normalized().dot(normal), 0) * 0.8 + 0.2
            color += TORCH_COLOR * (0.95 * facing * (0.35 if blocked else 1.0) / (1 + (far / TORCH_REACH * 2.0) ** 2))
        moss = min(max((normal.z - 0.62) / 0.25, 0), 1) * min(max(seen * 1.6 - 0.35, 0), 1)
        return tuple(min(c, 1.0) for c in color) + (moss,)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    for part in PARTS:
        chosen = [bm for bm, name in zip(meshes, parts) if name == part]
        obj, triangles = rocks.make_object(f"cave_{part}", chosen, shade, random.Random(part))
        rocks.export(obj, rocks.OUTPUT / f"cave_{part}.glb")
        print("ROCK", part, "BLOCKS", len(chosen), "TRIANGLES", triangles)
    bpy.ops.wm.save_as_mainfile(filepath=str(rocks.HERE / "cave.blend"), compress=True)


if __name__ == "__main__":
    main()
