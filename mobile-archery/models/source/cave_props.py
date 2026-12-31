"""Builds what travelers use in and around the cave and exports it to ../props/<name>.glb: fire bowls, a
rail for horses, a camp, stores, a basin with flowers, drawings for a wall and a signal fire.

Run: blender --background --python <full path to>/cave_props.py                   everything
     blender --background --python <full path to>/cave_props.py -- basin cave_camp  only these

Works like props.py, and uses its tools, so read that first. Things in STONE are made of rock. There are
no shadows in the game, so things for inside the cave are darker, and warmer near their fire.
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from highland_props import ring
from props import BLUE, BURLAP, CANVAS, FRESH, GOLD, IRON, ROPE, SAWN, SOOT, STRAW, SYMBOLS, make
from river_props import bucket
from trees import UP, mix, scaled
from wood import WEATHERED

ACROSS = Matrix.Rotation(math.pi / 2, 3, "Z")
LEATHER, EMBERS, WATER = (0.50, 0.30, 0.18), (1.0, 0.45, 0.14), (0.36, 0.60, 0.72)
OCHRE, RED, CHALK, COAL = (0.86, 0.58, 0.24), (0.70, 0.27, 0.16), (0.95, 0.90, 0.78), (0.17, 0.15, 0.15)
# How much larger the drawings are than they are written down below.
DRAWN = 1.5
# How bright things inside the cave are, and the height of the fire that lights them.
IN_CAVE = {"cave_camp": 0.62, "cave_stores": 0.62, "basin_flowers": 0.88, "wall_drawings": 0.62}


def fire_bowl(rock):
    """Stands at the way into the cave. Its fire goes at a height of 1.02 m."""
    rock.shape(ring((0, 0), 0.40, 0.40, -0.8, 8, 0.39) + ring((0, 0), 0.38, 0.38, 0.16, 8, 0.39), bevel=0.03)
    rock.shape(ring((0, 0), 0.24, 0.24, 0.10, 8, 0.39) + ring((0, 0), 0.19, 0.19, 0.78, 8, 0.39), bevel=0.02)
    rock.shape(ring((0, 0), 0.22, 0.22, 0.74, 10) + ring((0, 0), 0.47, 0.47, 1.00, 10), bevel=0.02)
    # The rim, from pieces, so that the bowl is open.
    for k in range(10):
        corners = []
        for turn in (k, k + 1):
            angle = turn * math.tau / 10
            out = Vector((math.cos(angle), math.sin(angle), 0))
            for wide, height in ((0.46, 0.98), (0.36, 0.98), (0.52, 1.14), (0.41, 1.14)):
                corners.append(UP * height + out * wide)
        rock.shape(corners, bevel=0)


def horse_rail(p):
    """A rail to tie horses to, with water, hay and a saddle."""
    for x in (-1.6, 0.0, 1.6):
        p.pole((x, 0, -0.7), (x, 0, 1.18), 0.085, 0.075, sides=8, wrap=0.6, moss=0.2)
    p.pole((-1.85, 0, 1.02), (1.85, 0, 1.02), 0.062, sides=8, wrap=0.6, tint=WEATHERED)
    p.pole((-1.72, 0.02, 0.52), (1.72, 0.02, 0.52), 0.048, sides=7, wrap=0.6, tint=WEATHERED)
    # A rope that waits for a horse.
    p.tube((-0.62, 0, 0.98), (-0.62, 0, 1.06), 0.072, sides=8)
    for a, b in (((-0.62, -0.07, 1.00), (-0.60, -0.12, 0.62)), ((-0.60, -0.12, 0.62), (-0.42, -0.13, 0.50)), ((-0.42, -0.13, 0.50), (-0.30, -0.11, 0.66))):
        p.tube(a, b, 0.016, sides=5)
    # The trough: boards around water.
    for y in (-0.92, -0.42):
        p.plank((-0.95, y, 0.28), (0.05, 1.50, 0.46), ACROSS, scaled(WEATHERED, 0.92))
    for x in (-1.68, -0.22):
        p.plank((x, -0.67, 0.28), (0.05, 0.50, 0.46), Matrix.Identity(3), scaled(WEATHERED, 0.84))
        p.pole((x + (0.16 if x < -1 else -0.16), -0.98, 0.02), (x + (0.16 if x < -1 else -0.16), -0.36, 0.02), 0.06, sides=6, wrap=0.4)
    p.box((-0.95, -0.67, 0.24), (1.42, 0.46, 0.32), WATER)
    # Hay.
    for k in range(3):
        x, y, wide, high = ((1.05, -0.70, 0.50, 0.42), (0.62, -0.78, 0.34, 0.26), (1.42, -0.86, 0.32, 0.24))[k]
        p.tube((x, y, -0.12), (x, y, high * 0.55), wide, wide * 0.80, 9, scaled(STRAW, 0.78), STRAW)
        p.tube((x, y, high * 0.55), (x, y, high), wide * 0.80, wide * 0.25, 9, STRAW, scaled(STRAW, 1.05))
    # A saddle on a blanket in the colors of the kingdom, over the rail.
    x, top = 0.80, 1.09
    for side in (-1, 1):
        p.prism([(x - 0.34, 0, top), (x + 0.34, 0, top), (x + 0.34, side * 0.19, top - 0.50), (x - 0.34, side * 0.19, top - 0.50)], (0, side * 0.02, 0.02), BLUE)
        p.prism([(x - 0.35, side * 0.19, top - 0.50), (x + 0.35, side * 0.19, top - 0.50), (x + 0.35, side * 0.21, top - 0.57), (x - 0.35, side * 0.21, top - 0.57)], (0, side * 0.025, 0.01), GOLD)
        p.prism([(x - 0.23, 0, top + 0.05), (x + 0.23, 0, top + 0.05), (x + 0.17, side * 0.17, top - 0.28), (x - 0.17, side * 0.17, top - 0.28)], (0, side * 0.05, 0.02), LEATHER)
        p.box((x, side * 0.215, top - 0.40), (0.035, 0.015, 0.24), scaled(LEATHER, 0.6))
        p.tube((x - 0.07, side * 0.22, top - 0.54), (x + 0.07, side * 0.22, top - 0.54), 0.022, sides=5, color=IRON)
    p.prism([(x - 0.25, -0.10, top + 0.04), (x + 0.25, -0.10, top + 0.04), (x + 0.25, 0.10, top + 0.04), (x - 0.25, 0.10, top + 0.04)], (0, 0, 0.06), scaled(LEATHER, 1.2))
    p.prism([(x - 0.27, -0.12, top + 0.06), (x - 0.27, 0.12, top + 0.06), (x - 0.30, 0.07, top + 0.22), (x - 0.30, -0.07, top + 0.22)], (0.05, 0, 0), LEATHER)
    p.prism([(x + 0.24, -0.06, top + 0.06), (x + 0.24, 0.06, top + 0.06), (x + 0.28, 0.035, top + 0.20), (x + 0.28, -0.035, top + 0.20)], (0.05, 0, 0), LEATHER)
    bucket(p, (0.05, -0.62, -0.02))


def bedroll(p, foot, way, color):
    """A mat with a blanket and a rolled up pillow. way points to the head."""
    foot, way = Vector(foot), Vector(way).normalized()
    side = way.cross(UP)
    def flat(a, b, wide, low, high, tint):
        p.prism([foot + way * a - side * wide + UP * low, foot + way * a + side * wide + UP * low, foot + way * b + side * wide + UP * low, foot + way * b - side * wide + UP * low], UP * (high - low), tint)
    flat(0, 1.85, 0.40, -0.06, 0.07, scaled(BURLAP, 0.85))
    flat(0.06, 1.25, 0.37, 0.07, 0.15, color)
    flat(1.16, 1.32, 0.38, 0.07, 0.18, CANVAS)
    p.tube(foot + way * 1.62 - side * 0.32 + UP * 0.15, foot + way * 1.62 + side * 0.32 + UP * 0.15, 0.10, sides=8, color=scaled(BURLAP, 1.1))


def cave_camp(p):
    """A cooking fire with beds and a place to sit. The stones around the fire are fire_ring."""
    for k in range(6):
        angle = k * math.tau / 6 + 0.2
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(out * 0.40 + UP * 0.02, -out * 0.03 + UP * 0.30, 0.055, 0.045, sides=6, wrap=0.4, tint=(0.42, 0.36, 0.33))
    p.tube((0, 0, -0.05), (0, 0, 0.05), 0.42, 0.36, 9, SOOT, EMBERS)
    # A pot on a pole between two forked sticks.
    for x in (-0.98, 0.98):
        p.pole((x, 0, -0.2), (x, 0, 1.10), 0.038, sides=6, wrap=0.4, tint=WEATHERED)
        for way in (-1, 1):
            p.pole((x, 0, 1.06), (x, way * 0.10, 1.24), 0.024, sides=5, wrap=0.2, tint=WEATHERED)
    p.pole((-1.15, 0, 1.15), (1.15, 0, 1.15), 0.030, sides=6, wrap=0.5)
    p.tube((0.10, 0, 1.14), (0.10, 0, 0.92), 0.012, sides=4, color=IRON)
    p.tube((0.10, 0, 0.58), (0.10, 0, 0.68), 0.14, 0.22, 10, SOOT, IRON)
    p.tube((0.10, 0, 0.68), (0.10, 0, 0.88), 0.22, 0.20, 10, IRON)
    p.tube((0.10, 0, 0.88), (0.10, 0, 0.92), 0.225, sides=10, color=scaled(IRON, 1.25))
    bedroll(p, (-1.25, -0.55, 0), (-1.0, -0.10, 0), BLUE)
    bedroll(p, (-1.05, 0.95, 0), (-0.85, 0.55, 0), (0.62, 0.30, 0.26))
    bedroll(p, (1.35, 0.60, 0), (1.0, 0.22, 0), scaled(GOLD, 0.85))
    # A log to sit on, and a lute that leans on it.
    p.pole((-0.35, 1.72, 0.17), (1.30, 1.60, 0.17), 0.21, 0.20, sides=10, tint=WEATHERED)
    base, lean = Vector((0.55, 1.36, 0.02)), Vector((0.10, 0.22, 0.95)).normalized()
    side = Vector((1, 0, 0))
    out = side.cross(lean).normalized()
    outline = [base + lean * (0.24 + math.sin(a) * (0.24 if math.sin(a) < 0 else 0.34)) + side * math.cos(a) * 0.19 for a in (k * math.tau / 10 for k in range(10))]
    p.prism(outline, out * -0.12, (0.60, 0.36, 0.18))
    p.prism([base + (q - base) * 0.97 + lean * 0.008 for q in outline], out * 0.015, (0.88, 0.62, 0.34))
    p.tube(base + lean * 0.50 + out * 0.01, base + lean * 1.02 + out * 0.01, 0.024, sides=6, color=scaled(LEATHER, 0.7))
    p.tube(base + lean * 1.02 + out * 0.01, base + lean * 1.14 - out * 0.06, 0.034, 0.02, 6, scaled(LEATHER, 0.7))
    p.box(base + lean * 0.12 + out * 0.025, (0.12, 0.02, 0.025), scaled(LEATHER, 0.6))
    # Packs, bowls and a barrel to eat from.
    p.barrel((1.75, 1.75, -0.03), 0.90)
    p.tube((1.70, 1.72, 0.69), (1.70, 1.72, 0.76), 0.06, 0.11, 8, SAWN)
    p.tube((1.88, 1.82, 0.69), (1.88, 1.82, 0.81), 0.045, sides=8, color=(0.62, 0.38, 0.26))
    p.sack((-1.30, 2.05, -0.02), 0.95)
    p.tube((-0.80, 1.95, 0), (-0.80, 1.95, 0.42), 0.20, 0.16, 8, scaled(LEATHER, 0.8), LEATHER)
    p.tube((-1.04, 1.95, 0.50), (-0.56, 1.95, 0.50), 0.085, sides=8, color=BLUE)


def cave_stores(p):
    """Firewood, barrels and a chest that travelers fill up for each other."""
    for y in (-0.42, 0.42):
        p.pole((-1.55, y, 0.05), (0.15, y, 0.05), 0.05, sides=6, wrap=0.5)
    for x in (-1.58, 0.18):
        p.pole((x, 0, -0.3), (x, 0, 1.24), 0.05, sides=6, wrap=0.4, tint=WEATHERED)
    height = 0.20
    for row, count in enumerate((6, 5, 6, 5)):
        for i in range(count):
            x = -0.70 + (i - (count - 1) / 2) * 0.270
            size, shift = p.rng.uniform(0.120, 0.135), p.rng.uniform(-0.05, 0.05)
            p.pole((x, -0.60 + shift, height), (x, 0.60 + shift, height), size, size * 0.96, sides=8, tint=scaled(FRESH if (row + i) % 3 == 0 else WEATHERED, 0.95))
        height += 0.228
    p.barrel((0.66, 0.25, -0.03), 1.0)
    p.barrel((1.28, 0.32, -0.03), 0.92)
    p.barrel((0.95, 0.28, 0.76), 0.80)
    # The chest has a crown.
    p.box((1.12, -0.52, 0.22), (0.80, 0.46, 0.44), scaled(SAWN, 0.85))
    p.prism([(1.52, -0.52 + y, z) for y, z in ((-0.23, 0.44), (0.23, 0.44), (0.17, 0.58), (-0.17, 0.58))], (-0.80, 0, 0), BLUE)
    for x in (0.80, 1.44):
        p.box((x, -0.52, 0.23), (0.05, 0.49, 0.48), GOLD)
    for outline, color in SYMBOLS["crown"]:
        p.prism([(1.12 + x * 0.13, -0.75, 0.24 + y * 0.12) for x, y in outline], (0, -0.02, 0), color)
    p.lantern((0.95, 0.28, 1.89))
    p.pole((0.95, 0.62, -0.2), (0.95, 0.62, 2.02), 0.045, sides=6, wrap=0.5, tint=WEATHERED)
    p.pole((0.95, 0.70, 1.92), (0.95, 0.20, 1.92), 0.035, sides=6, wrap=0.3, tint=WEATHERED)
    # Rope on the wood.
    for k in range(3):
        p.tube((-0.35, 0, 1.06 + k * 0.05), (-0.35, 0, 1.11 + k * 0.05), 0.20 - k * 0.012, sides=10, color=scaled(ROPE, 1.0 - 0.08 * (k % 2)))


def basin(rock):
    """Water from the hill collects in it. Eight sides, on one step."""
    rock.shape(ring((0, 0), 1.02, 1.02, -0.7, 8, 0.39) + ring((0, 0), 1.00, 1.00, 0.17, 8, 0.39), bevel=0.04)
    rock.shape(ring((0, 0), 0.50, 0.50, 0.15, 8, 0.39) + ring((0, 0), 0.44, 0.44, 0.52, 8, 0.39), bevel=0.03)
    rock.shape(ring((0, 0), 0.48, 0.48, 0.50, 8, 0.39) + ring((0, 0), 0.74, 0.74, 0.70, 8, 0.39), bevel=0.02)
    for k in range(8):
        corners = []
        for turn in (k, k + 1):
            angle = turn * math.tau / 8 + 0.39
            out = Vector((math.cos(angle), math.sin(angle), 0))
            for wide, height in ((0.75, 0.68), (0.58, 0.68), (0.78, 0.88), (0.62, 0.88)):
                corners.append(UP * height + out * wide)
        rock.shape(corners, bevel=0)


def basin_flowers(p):
    """The water of the basin, and the flowers around it."""
    p.tube((0, 0, 0.66), (0, 0, 0.80), 0.58, 0.62, 8, scaled(WATER, 0.8), WATER)
    petals = (GOLD, CANVAS, (0.50, 0.58, 0.95), (0.95, 0.60, 0.68))
    for k in range(9):
        angle = k * math.tau / 9 + p.rng.uniform(-0.12, 0.12) + 0.3
        foot = Vector((math.cos(angle) * 0.88, math.sin(angle) * 0.80, 0.16))
        if k % 3 == 0:
            p.tube(foot, foot + UP * 0.15, 0.09, 0.12, 8, (0.50, 0.31, 0.22), (0.66, 0.42, 0.30))
            foot += UP * 0.14
        for j in range(4):
            turn = j * math.tau / 4 + k
            top = foot + Vector((math.cos(turn) * 0.10, math.sin(turn) * 0.10, 0.20 + 0.06 * (j % 3)))
            p.tube(foot + Vector((math.cos(turn) * 0.03, math.sin(turn) * 0.03, 0)), top, 0.010, sides=4, color=(0.34, 0.54, 0.24))
            color = petals[(k + j // 2) % 4]
            p.tube(top, top + UP * 0.045, 0.018, 0.060, 6, scaled(color, 0.80), color)
    for k in range(3):
        angle = k * 2.1 + 0.5
        at = Vector((math.cos(angle) * 0.33, math.sin(angle) * 0.33, 0.80))
        p.tube(at, at + UP * 0.035, 0.035, 0.085, 6, scaled(petals[(k + 1) % 4], 0.85), petals[(k + 1) % 4])


def wall_drawings(p):
    """What travelers painted over the years: where they came from and what they saw. Flat, 4.6 m wide, to go
    onto a wall. Its middle is at height 0."""
    def paint(outline, color, x=0.0, z=0.0, size=1.0):
        p.prism([((x + a * size) * DRAWN, 0.01, (z + b * size) * DRAWN) for a, b in outline], (0, -0.02, 0), color)
    def line(a, b, wide, color, x=0.0, z=0.0, size=1.0):
        a, b = Vector(a), Vector(b)
        side = Vector((-(b - a).y, (b - a).x)).normalized() * wide / 2
        paint([a - side, b - side, b + side, a + side], color, x, z, size)
    def blob(cx, cz, wide, high, color, x=0.0, z=0.0, size=1.0):
        paint([(cx + math.cos(k * math.tau / 7) * wide, cz + math.sin(k * math.tau / 7) * high) for k in range(7)], color, x, z, size)
    def person(x, z, size, color, staff=True):
        blob(0, 0.86, 0.10, 0.12, color, x, z, size)
        paint([(-0.10, 0.72), (0.10, 0.72), (0.17, 0.28), (-0.17, 0.28)], color, x, z, size)
        line((-0.07, 0.30), (-0.13, 0), 0.07, color, x, z, size)
        line((0.07, 0.30), (0.15, 0.02), 0.07, color, x, z, size)
        line((0.06, 0.66), (0.32, 0.50), 0.055, color, x, z, size)
        if staff:
            line((0.33, 0.02), (0.31, 0.92), 0.04, color, x, z, size)
    def beast(x, z, size, color, horns=False):
        paint([(-0.42, 0.44), (0.34, 0.42), (0.40, 0.66), (0.10, 0.70), (-0.40, 0.68)], color, x, z, size)
        for a, b in ((-0.36, -0.46), (-0.26, -0.20), (0.22, 0.14), (0.32, 0.42)):
            line((a, 0.48), (b, 0.0), 0.065, color, x, z, size)
        line((0.34, 0.60), (0.56, 0.90), 0.14, color, x, z, size)
        paint([(0.50, 0.98), (0.48, 0.84), (0.76, 0.74), (0.78, 0.82)], color, x, z, size)
        if horns:
            for a, b, c, d in ((0.54, 0.96, 0.48, 1.24), (0.50, 1.10, 0.36, 1.20), (0.60, 0.96, 0.68, 1.24), (0.64, 1.10, 0.78, 1.18)):
                line((a, b), (c, d), 0.035, color, x, z, size)
        else:
            line((-0.40, 0.64), (-0.60, 0.34), 0.06, color, x, z, size)
    def hand(x, z, size, color):
        paint([(-0.30, 0), (0.30, 0), (0.36, 0.50), (-0.34, 0.50)], color, x, z, size)
        for a, b, high in ((-0.26, -0.36, 0.95), (-0.08, -0.10, 1.10), (0.10, 0.14, 1.06), (0.28, 0.38, 0.90)):
            line((a, 0.45), (b, high), 0.13, color, x, z, size)
        line((0.28, 0.16), (0.62, 0.46), 0.14, color, x, z, size)
    # The mountains, with the way through them.
    for a, b, c, high in ((-1.45, -1.10, -0.72, 0.62), (-1.05, -0.66, -0.26, 0.48)):
        line((a, 0.12), (b, high), 0.055, OCHRE)
        line((b, high), (c, 0.12), 0.055, OCHRE)
    for x in (-0.40, -0.14, 0.12):
        person(x, 0.06, 0.40, RED)
    beast(0.62, 0.06, 0.48, RED)
    # A house of the king, and a crown above it.
    for x, high in ((1.16, 0.40), (1.28, 0.28), (1.40, 0.40)):
        paint([(x - 0.055, 0.06), (x + 0.055, 0.06), (x + 0.055, high), (x - 0.055, high)], OCHRE)
    for outline, _ in SYMBOLS["crown"]:
        paint(outline, OCHRE, 1.28, 0.58, 0.13)
    # Below: a hunt, a boat on the lake and hands.
    beast(-1.12, -0.62, 0.46, COAL, True)
    person(-0.42, -0.60, 0.44, COAL, False)
    points = [(0.02, 0.34), (0.12, 0.62), (0.02, 0.90)]
    for a, b in zip(points, points[1:]):
        line(a, b, 0.035, COAL, -0.30, -0.66, 0.44)
    paint([(-0.30, 0.0), (0.24, 0.0), (0.38, 0.15), (-0.40, 0.15)], CHALK, 0.36, -0.56)
    line((0.0, 0.15), (0.0, 0.52), 0.035, CHALK, 0.36, -0.56)
    paint([(0.03, 0.20), (0.27, 0.22), (0.03, 0.50)], CHALK, 0.36, -0.56)
    for k in range(3):
        line((-0.44 + k * 0.32, -0.08), (-0.26 + k * 0.32, -0.04), 0.03, BLUE, 0.36, -0.56)
    hand(0.95, -0.58, 0.23, CHALK)
    hand(1.20, -0.42, 0.21, RED)
    hand(1.40, -0.62, 0.22, OCHRE)


def signal_fire(p):
    """A fire that people far away can see, on a tower of logs. Its flame goes at a height of 1.5 m."""
    height = -0.10
    for layer in range(6):
        wide = 0.86 - layer * 0.055
        for way in (-1, 1):
            a, b = Vector((-wide, way * wide * 0.72, height)), Vector((wide, way * wide * 0.72, height))
            if layer % 2:
                a, b = Vector((a.y, a.x, a.z)), Vector((b.y, b.x, b.z))
            p.pole(a, b, 0.125, 0.115, sides=8, wrap=0.8, moss=0.15 if layer < 2 else 0.0, tint=scaled(WEATHERED, p.rng.uniform(0.85, 1.0)))
        height += 0.215
    top = height - 0.06
    for i in range(5):
        p.plank((-0.52 + i * 0.26, 0, top), (0.24, 1.26, 0.07), Matrix.Identity(3), scaled(WEATHERED, 0.8))
    # An iron pan with burning wood.
    count = 9
    p.tube((0, 0, top + 0.04), (0, 0, top + 0.26), 0.38, 0.56, count, IRON, scaled(IRON, 1.2))
    p.tube((0, 0, top + 0.255), (0, 0, top + 0.30), 0.50, 0.40, count, SOOT, EMBERS)
    for k in range(6):
        out = Vector((math.cos(k * math.tau / 6), math.sin(k * math.tau / 6), 0))
        p.pole(out * 0.40 + UP * (top + 0.28), -out * 0.05 + UP * (top + 0.80), 0.065, 0.050, sides=6, wrap=0.3, tint=(0.45, 0.38, 0.34))
    # Wood for many nights, under a small roof.
    for x in (-0.62, 0.62):
        for y, high in ((1.30, 1.18), (2.18, 0.92)):
            p.pole((x, y, -0.7), (x, y, high), 0.05, sides=6, wrap=0.4, tint=WEATHERED)
    for i in range(4):
        y = 1.12 + i * 0.32
        p.plank((0, y + 0.10, 1.29 - i * 0.092), (0.36, 1.62, 0.045), Matrix.Rotation(math.radians(-16), 3, "X") @ ACROSS, scaled(WEATHERED, p.rng.uniform(0.82, 1.0)))
    height = 0.10
    for row, count in enumerate((5, 4, 5, 4)):
        for i in range(count):
            x = (i - (count - 1) / 2) * 0.232
            p.pole((x, 1.22 + p.rng.uniform(-0.04, 0.04), height), (x, 2.22 + p.rng.uniform(-0.04, 0.04), height), 0.112, sides=8, tint=scaled(FRESH if (row + 2 * i) % 3 == 0 else WEATHERED, 0.95))
        height += 0.200
    bucket(p, (1.02, 0.62, -0.04))


def finish(name, thing):
    """Darkens what stands in the cave, and leaves little moss on the basin, which people keep clean."""
    if name == "basin":
        for color in thing.data.color_attributes["Color"].data:
            color.color = (*color.color[:3], color.color[3] * 0.45)
    dark = IN_CAVE.get(name)
    if dark is None:
        return
    for point, color in zip(thing.data.vertices, thing.data.color_attributes["Color"].data):
        light = Vector((dark, dark, dark * 1.04))
        if name == "cave_camp":
            near = max(1 - (point.co - Vector((0, 0, 0.4))).length / 2.6, 0)
            light += Vector((0.50, 0.32, 0.12)) * near
        color.color = (*(min(c * l, 1.0) for c, l in zip(color.color[:3], light)), color.color[3])


PROPS = {f.__name__: f for f in (horse_rail, cave_camp, cave_stores, basin_flowers, wall_drawings, signal_fire)}
STONE = {f.__name__: f for f in (fire_bowl, basin)}

if __name__ == "__main__":
    make(PROPS, STONE, "cave_props.blend", finish)
