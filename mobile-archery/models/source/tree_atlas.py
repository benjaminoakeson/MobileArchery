"""Renders the texture shared by every tree to ../../textures/trees/tree_atlas.png: leaf clusters,
fronds and bark, all in one image so that all trees can use a single material.

Run: blender --background --python tree_atlas.py

Leaves are almost white; the trees tint them with vertex colors, which is how one cluster serves both a
green and an orange tree. Bark is stored in its own colors. trees.py holds the matching cell list.
"""
import math
import sys
from pathlib import Path

from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from atlas_tools import *
from atlas_tools import SAFE

OUTPUT = HERE.parent.parent / "textures" / "trees" / "tree_atlas.png"

start(4, 4)

OAK = profile(0.30, 26, lambda t: math.sin(math.pi * t ** 0.72) ** 0.7 * (0.82 + 0.2 * math.cos(t * math.tau * 3.5)) if 0 < t < 1 else 0)
OVAL = profile(0.33, 8, lambda t: math.sin(math.pi * t ** 0.62) if 0 < t < 1 else 0)
NEEDLE = profile(0.075, 4, lambda t: math.sin(math.pi * t ** 0.6) if 0 < t < 1 else 0)
PALM_LEAFLET = profile(0.045, 6, lambda t: math.sin(math.pi * t ** 0.55) if 0 < t < 1 else 0)
SLIM = profile(0.085, 6, lambda t: math.sin(math.pi * t ** 0.7) if 0 < t < 1 else 0)


def star_points():
    """A maple leaf: five points, the lower two short."""
    lobes = [(90, 1.0), (38, 0.86), (142, 0.86), (-18, 0.55), (198, 0.55)]
    corners = []
    for angle, length in lobes:
        corners += [(angle - 13, length * 0.62), (angle - 8, length * 0.66), (angle, length), (angle + 8, length * 0.66), (angle + 13, length * 0.62)]
    corners += [(64, 0.4), (116, 0.4), (10, 0.36), (170, 0.36), (-60, 0.2), (240, 0.2)]
    corners.sort(key=lambda c: (c[0] + 90) % 360)
    return [(math.cos(math.radians(a)) * r * 0.55, math.sin(math.radians(a)) * r * 0.55) for a, r in corners]


MAPLE = star_points()
BLOSSOM = [(math.cos(a) * r, math.sin(a) * r) for a, r in
           ((i / 40 * math.tau, 0.5 * (0.5 + 0.5 * abs(math.sin(i / 40 * math.tau * 2.5)) ** 0.45)) for i in range(40))]


# Row 0: broad leaves. Row 1: blossom, a filled leaf surface, conifers.
cluster(cell_center(0, 0), 62, 0.25, leafy(OAK))
cluster(cell_center(1, 0), 44, 0.28, leafy(OAK), up=0.8)
cluster(cell_center(2, 0), 115, 0.155, leafy(OVAL))
cluster(cell_center(3, 0), 60, 0.27, lambda m, out: add_fan(MAPLE, m, tone(0.68 + 0.14 * out)), reach=0.40, grow=0.0)
cluster(cell_center(0, 1), 100, 0.17, lambda m, out: add_fan(BLOSSOM, m, tone(0.84), 0.3, (0.8, 0.5, 0.55, 1)), reach=0.41, grow=0.0)

mass = cell_center(1, 1)
for i in range(620):
    spot = mass + Vector((rng.uniform(-0.56, 0.56), rng.uniform(-0.56, 0.56), rng.uniform(0.0, 0.12)))
    spin = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Euler((rng.uniform(-0.5, 0.5), 0, 0)).to_matrix().to_4x4()
    leaf = rng.uniform(0.12, 0.17)
    # Leaves over the border would show up in the cells next to this one.
    middle = spot + spin @ Vector((0, leaf / 2, 0))
    if max(abs(middle.x - mass.x), abs(middle.y - mass.y)) < 0.46 - leaf * 0.5:
        add_leaf(OVAL, Matrix.Translation(spot) @ spin @ Matrix.Scale(leaf, 4), tone(0.6, 0.95))

# A conifer branch, growing up from the lower edge of its cell, with needles along every twig.
fir = cell_center(2, 1)
twigs = [((0, -SAFE + 0.03), (0, SAFE - 0.10))]
for i in range(9):
    t = i / 8
    y = -SAFE + 0.08 + t * 0.66
    length = 0.40 * (0.55 + 0.45 * math.sin(math.pi * min(1, 0.32 + t * 0.55))) * (1 - 0.62 * t)
    for side in (-1, 1):
        lean = math.radians(52 - 14 * t + rng.uniform(-4, 4))
        twigs.append(((0, y), (side * math.sin(lean) * length * 1.12, y + math.cos(lean) * length)))
for a, b in twigs:
    a, b = Vector(a), Vector(b)
    along = b - a
    add_stem((fir.x + a.x, fir.y + a.y, 0.05), (fir.x + b.x, fir.y + b.y, 0.05), 0.018, (0.6, 0.5, 0.4, 1))
    for i in range(int(along.length / 0.0065)):
        t = i / (along.length / 0.0065)
        spot = fir + Vector((a.x + along.x * t, a.y + along.y * t, rng.uniform(0.06, 0.12)))
        side = 1 if i % 2 else -1
        turn = math.atan2(along.y, along.x) - math.pi / 2 + side * math.radians(rng.uniform(28, 52))
        add_leaf(NEEDLE, Matrix.Translation(spot) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Scale(0.085 * (1 - 0.35 * t), 4), tone(0.66 + 0.14 * t, 1.0))

# Cypress: small sprays that all point up.
cypress = cell_center(3, 1)
for i in range(170):
    angle, distance = i * 2.39996, math.sqrt((i + 0.5) / 170)
    leaf = rng.uniform(0.13, 0.19)
    spot = cypress + Vector((math.cos(angle) * distance * 0.37, math.sin(angle) * distance * 0.36 - 0.09, 0.3 - 0.2 * distance + rng.uniform(0, 0.1)))
    add_leaf(OVAL, Matrix.Translation(spot) @ Matrix.Rotation(-math.cos(angle) * distance * 0.5 + rng.uniform(-0.3, 0.3), 4, "Z") @ Matrix.Diagonal((0.62, 1, 1, 1)) @ Matrix.Scale(leaf, 4), tone(0.62 + 0.2 * distance, 1.0))

# Row 2: a palm frond and a hanging willow strand, both two cells wide and growing along +X.
branch(cell_center(0, 2, 2), 0.93, 0.425, 0.052, PALM_LEAFLET, 0.60, 66, droop=0.15, tip=0.4)
for offset in (-0.255, 0.0, 0.255):
    branch(cell_center(2, 2, 2) + Vector((rng.uniform(-0.02, 0.02), offset, 0.05 * offset)), 0.92 - abs(offset) * 0.35, 0.165, 0.062, SLIM, 0.30, 42, tip=0.6)

finish_leaves()

# Row 3: bark. Linear colors.
BARKS = {
    "Oak": bark([(0.34, (0.035, 0.018, 0.009)), (0.5, (0.13, 0.072, 0.036)), (0.68, (0.27, 0.165, 0.09))], 3.2, 3.0),
    "Birch": bark([(0.3, (0.42, 0.38, 0.33)), (0.5, (0.72, 0.69, 0.64)), (0.7, (0.86, 0.84, 0.80))], 1.2, 5.0, marks=(0.8, 15.0, 0.57, 0.63, (0.035, 0.028, 0.024))),
    "Palm": bark([(0.2, (0.06, 0.035, 0.018)), (0.42, (0.21, 0.135, 0.075)), (0.7, (0.38, 0.27, 0.165))], 2.5, 5.0, rings=7.0),
    "Pine": bark([(0.35, (0.03, 0.014, 0.008)), (0.5, (0.135, 0.06, 0.03)), (0.66, (0.28, 0.14, 0.075))], 2.6, 4.5, distortion=1.4),
}
for i, (name, build) in enumerate(BARKS.items()):
    add_plane(f"{name}Bark", cell_center(i, 3), 0, material(f"{name}Bark", build))

add_plane("Backing", mass, -0.05, material("Backing", backing_nodes), 0.46)
render(OUTPUT, 256)
