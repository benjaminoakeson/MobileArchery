"""Builds what people left in the highlands and exports it to ../props/<name>.glb: a watchtower, a fire
basket, two stone archers, a shrine and a bench.

Run: blender --background --python <full path to>/highland_props.py                everything
     blender --background --python <full path to>/highland_props.py -- shrine bench  only these

Works like props.py, and uses its tools, so read that first. Things in STONE are made of rock.
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plants import BARK
from props import BLUE, BURLAP, CANVAS, GLOW, GOLD, IRON, ROPE, SAWN, SOOT, SYMBOLS, fade, make
from trees import UP, scaled
from wood import WEATHERED

ACROSS = Matrix.Rotation(math.pi / 2, 3, "Z")
WAX = (0.98, 0.93, 0.80)
RIBBONS = (BLUE, GOLD, CANVAS)


def banner(p, top, wide, long, out=-1):
    """Hangs from a pole along X, with a gold crown on both sides. Its lower end moves in the wind."""
    top = Vector(top)
    def wind(q):
        return min(max((top.z - q.z) / long - 0.15, 0), 1) * 0.6
    thick = Vector((0, 0.02, 0))
    half = wide / 2
    corners = [(-half, 0), (half, 0), (half, -long), (0, -long * 1.18), (-half, -long)]
    p.prism([top + Vector((x, 0, z)) - thick / 2 for x, z in corners], thick, BLUE, flutter=wind)
    for side in (-1, 1):
        p.prism([top + Vector((x * (half + 0.02), side * 0.004, z)) - thick / 2 for x, z in ((-1, 0), (1, 0), (1, -0.09), (-1, -0.09))], thick, GOLD, flutter=wind)
        middle = top + Vector((0, side * 0.010, -long * 0.50))
        for outline, color in SYMBOLS["crown"]:
            p.prism([middle + Vector((x * wide * 0.30, 0, y * wide * 0.27)) for x, y in outline], Vector((0, side * 0.012, 0)), color, flutter=wind)
    p.pole(top + Vector((-half - 0.12, 0, 0.03)), top + Vector((half + 0.12, 0, 0.03)), 0.035, sides=6, wrap=0.4, tint=WEATHERED)


def watchtower(p):
    """The rangers' tower. Its ladder is at the back, the banner at the front. Reaches deep, for standing on
    a slope."""
    floor, eaves, foot, top = 4.6, 7.0, 1.75, 1.18
    def leg(x, y, z):
        t = z / eaves
        wide = foot + (top - foot) * t
        return Vector((x * wide, y * wide, z))
    for x in (-1, 1):
        for y in (-1, 1):
            p.pole(leg(x, y, -1.2), leg(x, y, eaves), 0.14, 0.10, sides=8, wrap=0.8, moss=0.25)
    # Braces on all four sides.
    for low, high in ((0.35, 2.30), (2.50, 4.35)):
        for side in (-1, 1):
            p.pole(leg(-1, side, low), leg(1, side, high), 0.055, sides=6, wrap=0.5, tint=WEATHERED)
            p.pole(leg(side, 1, low), leg(side, -1, high), 0.055, sides=6, wrap=0.5, tint=WEATHERED)
    for z in (2.40, floor - 0.16):
        reach = 0.16 if z < 3 else 0.34
        for side in (-1, 1):
            a, b = leg(-1, side, z), leg(1, side, z)
            p.pole(a - Vector((reach, 0, 0)), b + Vector((reach, 0, 0)), 0.075, sides=7, wrap=0.6)
            a, b = leg(side, -1, z - 0.12), leg(side, 1, z - 0.12)
            p.pole(a - Vector((0, reach, 0)), b + Vector((0, reach, 0)), 0.075, sides=7, wrap=0.6)
    # The deck, with a gap for the ladder.
    deck = 1.72
    for i in range(12):
        y = -deck + (i + 0.5) * deck * 2 / 12
        tint = scaled(WEATHERED, p.rng.uniform(0.80, 1.0))
        if y > deck - 0.80:
            for x in (-1, 1):
                p.plank((x * (deck + 0.42) / 2, y, floor - 0.03), (deck * 2 / 12 - 0.02, deck - 0.42, 0.06), ACROSS, tint)
        else:
            p.plank((0, y, floor - 0.03), (deck * 2 / 12 - 0.02, deck * 2, 0.06), ACROSS, tint)
    # Walls of boards up to the chest, open at the back.
    rail = floor + 1.02
    for x in (-1, 1):
        for y in (-1, 1):
            p.pole((x * 1.62, y * 1.62, floor - 0.25), (x * 1.62, y * 1.62, rail + 0.05), 0.055, sides=6, wrap=0.4)
        p.pole((x * 1.62, -1.78, rail), (x * 1.62, 1.78, rail), 0.05, sides=6, wrap=0.5, tint=WEATHERED)
        p.pole((x * 1.62, 1.62, rail - 0.50), (x * 0.50, 1.62, rail - 0.50), 0.04, sides=6, wrap=0.4, tint=WEATHERED)
        p.pole((x * 1.70, 1.62, rail), (x * 0.44, 1.62, rail), 0.05, sides=6, wrap=0.4, tint=WEATHERED)
        for i in range(3):
            p.plank((x * 1.66, 0, floor + 0.16 + i * 0.29), (0.04, 3.30, 0.26), Matrix.Identity(3), scaled(WEATHERED, p.rng.uniform(0.76, 0.96)))
    p.pole((-1.78, -1.62, rail), (1.78, -1.62, rail), 0.05, sides=6, wrap=0.5, tint=WEATHERED)
    for i in range(3):
        p.plank((0, -1.66, floor + 0.16 + i * 0.29), (0.04, 3.30, 0.26), ACROSS, scaled(WEATHERED, p.rng.uniform(0.76, 0.96)))
    # The roof: two layers of shingles on four sides.
    for side in (-1, 1):
        p.pole((-1.45, side * top, eaves), (1.45, side * top, eaves), 0.08, sides=7, wrap=0.6)
        p.pole((side * top, -1.45, eaves + 0.05), (side * top, 1.45, eaves + 0.05), 0.08, sides=7, wrap=0.6)
    tip = Vector((0, 0, eaves + 1.72))
    for k in range(4):
        turn = Matrix.Rotation(k * math.pi / 2, 3, "Z")
        for low, high, lift, tint in ((1.98, 1.24, 0.0, 0.80), (1.34, 0.62, 0.06, 0.90), (0.72, 0.0, 0.12, 0.98)):
            def at(x, wide):
                return turn @ Vector((x * wide, -wide, tip.z + 0.02 - wide * 0.86 + lift))
            outline = [at(-1, low), at(1, low), at(1, high), at(-1, high)] if high > 0 else [at(-1, low), at(1, low), at(0, 0)]
            # A lighter lower edge shows the layers.
            p.prism(outline, UP * 0.075, scaled(WEATHERED, tint * (1.0 if k % 2 else 0.92)), BARK)
    p.pole(tip - UP * 0.10, tip + UP * 1.55, 0.05, 0.035, sides=7, wrap=0.4, tint=WEATHERED)
    p.tube(tip + UP * 1.55, tip + UP * 1.70, 0.065, 0.02, 8, GOLD)
    p.prism([tip + Vector((0.03, 0, 1.48)), tip + Vector((0.03, 0, 0.86)), tip + Vector((1.25, 0, 1.17))], (0, 0.014, 0), BLUE, flutter=lambda q: min(max(q.x, 0) * 1.2, 1.0))
    # The ladder leans against the deck from behind.
    for x in (-0.27, 0.27):
        p.pole((x, 3.05, -0.9), (x, 1.66, floor + 0.85), 0.05, 0.042, sides=6, wrap=0.6, tint=WEATHERED)
    count = 15
    for i in range(count):
        t = 0.19 + i * 0.045
        p.pole((-0.33, 3.05 - 1.39 * t, -0.9 + (floor + 1.75) * t), (0.33, 3.05 - 1.39 * t, -0.9 + (floor + 1.75) * t), 0.028, sides=6, wrap=0.3, tint=WEATHERED)
    # A bell to warn travelers, a lantern, and a barrel of water.
    p.tube((0.62, -0.95, eaves), (0.62, -0.95, eaves - 0.20), 0.014, sides=4)
    p.tube((0.62, -0.95, eaves - 0.20), (0.62, -0.95, eaves - 0.34), 0.07, 0.13, 9, GOLD)
    p.tube((0.62, -0.95, eaves - 0.34), (0.62, -0.95, eaves - 0.50), 0.13, 0.20, 9, GOLD, scaled(GOLD, 0.82))
    p.tube((0.62, -0.95, eaves - 0.48), (0.62, -0.95, eaves - 0.58), 0.035, sides=6, color=IRON)
    p.lantern((-1.30, -1.30, eaves - 0.06))
    p.barrel((-1.15, 0.85, floor), 0.95)
    banner(p, (0, -1.80, floor + 0.86), 0.95, 1.55)


def fire_basket(p):
    """An iron basket on a post. The fire goes at a height of 1.45 m."""
    p.pole((0, 0, -0.6), (0, 0, 1.08), 0.07, 0.06, sides=8, wrap=0.6)
    for k in range(3):
        angle = k * math.tau / 3 + 0.4
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(out * 0.46 - UP * 0.35, out * 0.04 + UP * 0.62, 0.04, sides=6, wrap=0.3, tint=WEATHERED)
    p.tube((0, 0, 1.06), (0, 0, 1.13), 0.10, 0.20, 10, IRON)
    count = 9
    for k in range(count):
        angle = k * math.tau / count
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.tube(out * 0.19 + UP * 1.10, out * 0.33 + UP * 1.56, 0.014, sides=4, color=IRON)
        n = Vector((math.cos(angle + math.tau / count), math.sin(angle + math.tau / count), 0))
        for wide, height in ((0.245, 1.28), (0.325, 1.545)):
            p.tube(out * wide + UP * height, n * wide + UP * height, 0.016, sides=4, color=IRON)
    p.tube((0, 0, 1.12), (0, 0, 1.24), 0.17, 0.21, 9, SOOT, (0.62, 0.26, 0.12))
    for k in range(5):
        angle = k * math.tau / 5
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(out * 0.20 + UP * 1.18, -out * 0.05 + UP * 1.58, 0.045, 0.038, sides=6, wrap=0.3, tint=(0.45, 0.38, 0.34))


def bench(p):
    """Half a log on two stumps, with what a traveler put down: a pack with a blanket, and a staff."""
    for x in (-0.62, 0.62):
        p.pole((x, 0, -0.35), (x, 0, 0.36), 0.17, 0.155, sides=9, moss=0.3)
    # Flat on top.
    half = [Vector((-1.05, math.cos(a) * 0.23, 0.50 - math.sin(a) * 0.17)) for a in (math.pi * k / 6 for k in range(7))]
    p.prism(half, (2.10, 0, 0), WEATHERED, BARK)
    p.tube((0.50, 0.02, 0.50), (0.50, 0.02, 0.86), 0.17, 0.145, 8, scaled(BURLAP, 0.80), BURLAP)
    p.tube((0.50, 0.02, 0.86), (0.50, 0.02, 0.93), 0.17, 0.10, 8, scaled(BURLAP, 0.70))
    p.tube((0.28, 0.02, 1.00), (0.72, 0.02, 1.00), 0.085, sides=8, color=BLUE)
    for x in (0.38, 0.62):
        p.tube((x - 0.02, 0.02, 1.00), (x + 0.02, 0.02, 1.00), 0.095, sides=8, color=ROPE)
        p.box((x, -0.155, 0.70), (0.035, 0.03, 0.34), scaled(BURLAP, 0.55))
    p.pole((-0.90, -0.48, -0.05), (-0.66, 0.24, 1.42), 0.022, 0.026, sides=6, wrap=0.4, tint=WEATHERED)
    p.tube((-0.68, 0.18, 1.28), (-0.665, 0.225, 1.36), 0.034, sides=6, color=GOLD)


def shrine_gifts(p):
    """What travelers leave at the shrine: candles, coins, flowers, and ribbons for a good journey."""
    # On the two steps and beside them.
    for x, y, z, tall, wide in ((-0.52, -0.46, 0.44, 0.20, 0.050), (-0.38, -0.50, 0.44, 0.13, 0.045), (0.50, -0.47, 0.44, 0.24, 0.050), (0.36, -0.52, 0.44, 0.11, 0.045),
                             (-0.74, -0.86, 0.22, 0.17, 0.050), (-0.60, -0.92, 0.22, 0.10, 0.045), (0.72, -0.88, 0.22, 0.14, 0.050), (0.22, -0.10, 0.72, 0.15, 0.040), (-0.20, -0.12, 0.72, 0.10, 0.040)):
        p.tube((x, y, z - 0.01), (x, y, z + tall), wide, wide * 0.92, 7, scaled(WAX, 0.86), WAX)
        p.tube((x, y, z + tall), (x, y, z + tall + 0.035), 0.016, 0.026, 5, GLOW)
        p.tube((x, y, z + tall + 0.035), (x, y, z + tall + 0.10), 0.026, 0.004, 5, GLOW, (1.0, 0.72, 0.25))
    for k in range(13):
        x, y = -0.12 + p.rng.uniform(-0.20, 0.42), -0.90 + p.rng.uniform(-0.12, 0.12)
        p.tube((x, y, 0.215 + 0.012 * (k % 3)), (x, y, 0.232 + 0.012 * (k % 3)), 0.040, sides=8, color=scaled(GOLD, p.rng.uniform(0.85, 1.0)))
    # The lantern that always burns.
    p.lantern((0, 0.02, 1.58))
    # Flowers in a jug.
    p.tube((0.98, -0.62, -0.05), (0.98, -0.62, 0.14), 0.10, 0.13, 9, (0.55, 0.34, 0.24))
    p.tube((0.98, -0.62, 0.14), (0.98, -0.62, 0.26), 0.13, 0.075, 9, (0.62, 0.40, 0.28))
    for k in range(6):
        angle = k * math.tau / 6
        a, b = Vector((0.98, -0.62, 0.24)), Vector((0.98 + math.cos(angle) * 0.14, -0.62 + math.sin(angle) * 0.14, 0.50 + 0.05 * (k % 3)))
        p.tube(a, b, 0.009, sides=4, color=(0.35, 0.52, 0.22))
        p.tube(b, b + UP * 0.05, 0.022, 0.065, 6, scaled((GOLD, CANVAS, (0.45, 0.55, 0.90))[k % 3], 0.85), (GOLD, CANVAS, (0.45, 0.55, 0.90))[k % 3])
    # Ribbons on a line between the shrine and a pole on both sides.
    for side in (-1, 1):
        pole = Vector((side * 2.05, 0.10, 0))
        p.pole(pole - UP * 0.5, pole + UP * 2.35, 0.055, 0.042, sides=7, wrap=0.5, tint=WEATHERED)
        p.tube(pole + UP * 2.35, pole + UP * 2.45, 0.06, 0.02, 7, GOLD)
        start, end = pole + UP * 2.24, Vector((side * 0.70, 0.10, 2.02))
        stops = [start.lerp(end, k / 6) - UP * 0.16 * math.sin(k / 6 * math.pi) for k in range(7)]
        for a, b in zip(stops, stops[1:]):
            p.tube(a, b, 0.012, sides=4)
        for k in range(1, 7):
            at = stops[k - 1].lerp(stops[k], 0.5)
            long = p.rng.uniform(0.55, 0.85)
            wide = 0.045
            def wind(q, at=at, long=long):
                return min(max((at.z - q.z) / long, 0), 1)
            color = RIBBONS[(k + (side > 0)) % 3]
            for low, high in ((0.0, 0.5), (0.5, 1.0)):
                p.prism([at + Vector((-wide, 0, -long * low)), at + Vector((wide, 0, -long * low)), at + Vector((wide, 0, -long * high)), at + Vector((-wide, 0, -long * high))], (0, 0.010, 0), color, flutter=wind)


def ring(middle, wide, deep, height, count=10, turn=0.0):
    return [Vector((middle[0] + math.cos(turn + k / count * math.tau) * wide, middle[1] + math.sin(turn + k / count * math.tau) * deep, height)) for k in range(count)]


def shrine(rock):
    """A small house of stone on two steps, open to the front."""
    def box(x, y, z, bevel=0.03):
        rock.shape([Vector((a, b, c)) for a in x for b in y for c in z], bevel=bevel)
    box((-1.02, 1.02), (-1.12, 0.72), (-0.7, 0.215), 0.045)
    box((-0.78, 0.78), (-0.70, 0.60), (0.215, 0.435), 0.04)
    # The back, the sides and a ledge inside.
    box((-0.62, 0.62), (0.26, 0.50), (0.435, 1.66), 0.03)
    for side in (-1, 1):
        box((side * 0.40, side * 0.64), (-0.36, 0.30), (0.435, 0.62), 0.03)
        box((side * 0.43, side * 0.61), (-0.32, 0.30), (0.62, 1.52), 0.03)
        box((side * 0.38, side * 0.66), (-0.38, 0.30), (1.52, 1.68), 0.03)
    box((-0.42, 0.42), (-0.24, 0.28), (0.435, 0.71), 0.025)
    # The gable, a roof of two slabs, and the ridge.
    rock.shape([Vector((x, y, z)) for x, z in ((-0.62, 1.68), (0.62, 1.68), (0, 2.16)) for y in (-0.30, 0.48)], bevel=0.02)
    for side in (-1, 1):
        rock.shape([Vector((x, y, z)) for x, z in ((side * 0.90, 1.56), (side * 0.90, 1.70), (0, 2.38), (0, 2.22)) for y in (-0.50, 0.62)], bevel=0.035)
    rock.shape([Vector((x, y, z)) for x, z in ((-0.13, 2.26), (0.13, 2.26), (0.09, 2.47), (-0.09, 2.47)) for y in (-0.56, 0.68)], bevel=0.03)


def archer(rock, side):
    """A hooded archer at rest, twice as tall as a person with the base. The bow is in the hand on this side,
    the other hand rests on the chest."""
    def box(x, y, z, bevel=0.05):
        rock.shape([Vector((a, b, c)) for a in x for b in y for c in z], bevel=bevel)
    def limb(a, b, wide, narrow):
        a, b = Vector(a), Vector(b)
        points = []
        for middle, size in ((a, wide), (b, narrow)):
            points += [middle + Vector((x, y, z)) * size for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        rock.shape(points, bevel=0.03)
    box((-0.92, 0.92), (-0.86, 0.86), (-1.0, 0.24), 0.06)
    box((-0.74, 0.74), (-0.68, 0.68), (0.24, 1.02), 0.05)
    box((-0.84, 0.84), (-0.78, 0.78), (1.02, 1.20), 0.05)
    # A crown on the front of the base, like on the milestones.
    for outline in ([(-0.42, 0.34), (0.42, 0.34), (0.42, 0.50), (-0.42, 0.50)], [(-0.42, 0.50), (-0.12, 0.50), (-0.46, 0.90)], [(-0.22, 0.50), (0.22, 0.50), (0.0, 0.95)], [(0.12, 0.50), (0.42, 0.50), (0.46, 0.90)]):
        rock.shape([Vector((x, y, z)) for x, z in outline for y in (-0.76, -0.66)], bevel=0)
    # The robe falls in folds: a body and three pleats.
    rock.shape(ring((0, 0.02), 0.50, 0.40, 1.18) + ring((0, 0.02), 0.33, 0.25, 2.34), bevel=0.04)
    for x, wide in ((-0.26, 0.13), (0.02, 0.12), (0.28, 0.13)):
        rock.shape([Vector((x + a, y, 1.18)) for a in (-wide, wide) for y in (-0.47, -0.10)] + [Vector((x * 0.62 + a * 0.5, y, 2.26)) for a in (-wide, wide) for y in (-0.265, -0.05)], bevel=0.02)
    # Feet.
    for x in (-0.20, 0.20):
        rock.shape([Vector((x + a, y, z)) for a, y, z in ((-0.10, -0.62, 1.19), (0.10, -0.62, 1.19), (-0.11, -0.30, 1.19), (0.11, -0.30, 1.19), (-0.08, -0.58, 1.27), (0.08, -0.58, 1.27), (-0.10, -0.32, 1.36), (0.10, -0.32, 1.36))], bevel=0.02)
    rock.shape(ring((0, 0.02), 0.355, 0.275, 2.28) + ring((0, 0.02), 0.355, 0.275, 2.42), bevel=0.02)
    rock.shape(ring((0, 0.02), 0.32, 0.24, 2.38) + ring((0, 0.03), 0.47, 0.27, 2.96) + ring((0, 0.03), 0.30, 0.20, 3.12), bevel=0.04)
    # The cloak on the back.
    rock.shape([Vector((x, y, z)) for x, y, z in ((-0.60, 0.20, 1.22), (0.60, 0.20, 1.22), (-0.56, 0.56, 1.22), (0.56, 0.56, 1.22), (-0.50, 0.10, 3.02), (0.50, 0.10, 3.02), (-0.36, 0.36, 3.04), (0.36, 0.36, 3.04))], bevel=0.05)
    # The head: face, hood and its point.
    rock.shape(ring((0, -0.02), 0.150, 0.165, 3.06, 8, 0.39) + ring((0, -0.02), 0.185, 0.215, 3.30, 8, 0.39) + ring((0, 0.0), 0.150, 0.16, 3.48, 8, 0.39), bevel=0.02)
    rock.shape([Vector((x, -0.17, z)) for x in (-0.055, 0.055) for z in (3.19, 3.36)] + [Vector((x, -0.222, 3.215)) for x in (-0.03, 0.03)], bevel=0)
    for x in (-1, 1):
        rock.shape([Vector((x * a, y, z)) for a, y, z in ((0.17, -0.20, 3.06), (0.25, 0.10, 3.02), (0.19, -0.225, 3.36), (0.265, 0.08, 3.38), (0.10, -0.22, 3.55), (0.15, 0.10, 3.62), (0.13, 0.16, 3.02))], bevel=0.02)
    rock.shape(ring((0, 0.11), 0.27, 0.17, 3.02, 8, 0.39) + ring((0, 0.12), 0.27, 0.18, 3.40, 8, 0.39) + [Vector((x, y, z)) for x, y, z in ((-0.12, -0.20, 3.56), (0.12, -0.20, 3.56), (0, 0.02, 3.70), (0, 0.32, 3.56))], bevel=0.03)
    # The arm that holds the bow.
    limb((side * 0.47, 0.02, 2.86), (side * 0.62, -0.10, 2.42), 0.135, 0.115)
    limb((side * 0.62, -0.12, 2.42), (side * 0.68, -0.46, 2.36), 0.110, 0.085)
    limb((side * 0.68, -0.50, 2.37), (side * 0.68, -0.58, 2.37), 0.085, 0.080)
    # The arm on the chest.
    limb((-side * 0.47, 0.02, 2.86), (-side * 0.56, -0.12, 2.44), 0.135, 0.115)
    limb((-side * 0.55, -0.16, 2.44), (-side * 0.14, -0.36, 2.66), 0.105, 0.080)
    # The bow stands on the base.
    points = []
    for k in range(9):
        t = k / 8
        points.append(Vector((side * 0.68, -0.54 - 0.20 * math.sin(math.pi * t) + 0.20, 1.20 + 2.42 * t)))
    for a, b in zip(points, points[1:]):
        rock.shape([p + Vector((x, y, 0)) for p in (a, b) for x in (-0.045, 0.045) for y in (-0.055, 0.055)], bevel=0)
    rock.shape([p + Vector((x, y, 0)) for p in (points[0], points[-1]) for x in (-0.014, 0.014) for y in (0.040, 0.068)], bevel=0)
    # The quiver behind the shoulder, with three arrows.
    a, b = Vector((-side * 0.16, 0.50, 2.20)), Vector((-side * 0.40, 0.42, 3.10))
    limb(a, b, 0.10, 0.125)
    way = (b - a).normalized()
    for x, y in ((-0.05, 0.03), (0.05, 0.04), (0.0, -0.05)):
        foot = b + Vector((x, y, 0))
        rock.shape([q + Vector((c, d, 0)) for q in (foot, foot + way * 0.42) for c in (-0.022, 0.022) for d in (-0.022, 0.022)], bevel=0)
        rock.shape([foot + way * t + Vector((c, d, 0)) for t in (0.24, 0.40) for c in (-0.055, 0.055) for d in (-0.012, 0.012)], bevel=0)


def archer_1(rock):
    archer(rock, -1)


def archer_2(rock):
    archer(rock, 1)


PROPS = {f.__name__: f for f in (watchtower, fire_basket, bench, shrine_gifts)}
STONE = {f.__name__: f for f in (shrine, archer_1, archer_2)}

def finish(name, thing):
    """Darker around the crowns of the archers, or they don't show, and little moss where people still come."""
    archer = name.startswith("archer")
    if not archer and name != "shrine":
        return
    for point, color in zip(thing.data.vertices, thing.data.color_attributes["Color"].data):
        around = archer and abs(point.co.y + 0.68) < 0.001 and point.co.z < 1.05
        *light, moss = color.color
        color.color = (*(c * (0.62 if around else 1) for c in light), moss * (0.75 if archer else 0.45))


if __name__ == "__main__":
    make(PROPS, STONE, "highland_props.blend", finish)
