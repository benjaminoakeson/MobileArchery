"""Builds what people left along the river and exports it to ../props/<name>.glb: a watermill with its
wheel, a jetty, a rowboat, and things for fishing.

Run: blender --background --python <full path to>/river_props.py               everything
     blender --background --python <full path to>/river_props.py -- mill jetty  only these

Works like props.py, and uses its tools, so read that first. Things in STONE are made of rock. The wheel
has a model of its own, since it turns.
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plants import BARK
from props import BLUE, CANVAS, FRESH, GOLD, IRON, ROPE, SAWN, STRAW, cart, circle, fade, make
from trees import UP, scaled
from wood import WEATHERED

PLASTER = (0.98, 0.91, 0.76)
FLOUR = (0.93, 0.83, 0.66)
FISH, FISH_BACK = (0.78, 0.84, 0.88), (0.36, 0.48, 0.56)
WICKER = (0.78, 0.60, 0.36)
ACROSS = Matrix.Rotation(math.pi / 2, 3, "Z")

# The mill. Height 0 is the water. Its wheel is in front of it, the door on its right.
BASE_X, BASE_Y, BASE_TOP = 2.1, 1.8, 1.55
WALL_X, WALL_Y, EAVES, RIDGE = 2.22, 1.92, 3.75, 5.75
AXLE, WHEEL_Y, WHEEL_RADIUS = 1.40, -2.42, 1.70


def beam(p, a, b, wide=0.16, out=Vector((0, 0, 0)), thick=0.07):
    """A flat piece of timber on a wall that faces the way of out."""
    a, b = Vector(a), Vector(b)
    side = (b - a).cross(out).normalized() * wide / 2
    p.prism([a - side, b - side, b + side, a + side], out * thick, WEATHERED, BARK)


def window(p, middle, out, size=(0.52, 0.62)):
    """With blue shutters, folded open."""
    middle = Vector(middle)
    side = UP.cross(out)
    def flat(center, wide, high, thick, color):
        p.prism([center - side * wide / 2 - UP * high / 2, center + side * wide / 2 - UP * high / 2, center + side * wide / 2 + UP * high / 2, center - side * wide / 2 + UP * high / 2], out * thick, color)
    flat(middle, size[0] + 0.14, size[1] + 0.14, 0.05, SAWN)
    flat(middle, size[0], size[1], 0.06, (0.20, 0.17, 0.16))
    flat(middle, 0.045, size[1], 0.075, SAWN)
    for way in (-1, 1):
        flat(middle + side * way * (size[0] * 0.5 + 0.24), 0.30, size[1] + 0.08, 0.06, BLUE)
        for height in (-0.2, 0.2):
            flat(middle + side * way * (size[0] * 0.5 + 0.24) + UP * height, 0.30, 0.05, 0.075, scaled(BLUE, 0.7))


def mill(p):
    """The timber upper floor and the roof. The stone below it is mill_base."""
    front, back, right, left = (Vector(v) for v in ((0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)))
    walls = fade(scaled(PLASTER, 0.86), PLASTER, BASE_TOP, EAVES)
    p.box((0, 0, (BASE_TOP + EAVES) / 2), (WALL_X * 2, WALL_Y * 2, EAVES - BASE_TOP), walls)
    # The gables, as deep as the house.
    p.prism([(-WALL_X, -WALL_Y, EAVES), (WALL_X, -WALL_Y, EAVES), (0, -WALL_Y, RIDGE - 0.02)], (0, WALL_Y * 2, 0), PLASTER)
    # The timber frame.
    for y, out in ((-WALL_Y, front), (WALL_Y, back)):
        for x in (-WALL_X + 0.09, WALL_X - 0.09, -0.62, 0.62):
            beam(p, (x, y, BASE_TOP), (x, y, EAVES), out=out)
        for height in (BASE_TOP + 0.09, EAVES):
            beam(p, (-WALL_X, y, height), (WALL_X, y, height), 0.18, out, 0.085)
        for x in (-1, 1):
            beam(p, (x * 2.05, y, BASE_TOP + 0.2), (x * 0.72, y, EAVES - 0.1), 0.12, out, 0.055)
            beam(p, (x * 1.12, y, EAVES), (x * 0.30, y, RIDGE - 0.42), 0.12, out, 0.055)
    for x, out in ((-WALL_X, left), (WALL_X, right)):
        for y in (-WALL_Y + 0.09, 0.0, WALL_Y - 0.09):
            beam(p, (x, y, BASE_TOP), (x, y, EAVES), out=out)
        for height in (BASE_TOP + 0.09, EAVES - 0.05):
            beam(p, (x, -WALL_Y, height), (x, WALL_Y, height), 0.18, out, 0.085)
    window(p, (0, -WALL_Y, 2.75), front)
    window(p, (WALL_X, -0.98, 2.80), right, (0.42, 0.55))
    window(p, (-WALL_X, -0.98, 2.80), left, (0.42, 0.55))
    # The hatch under the roof, with a beam for pulling up sacks.
    p.prism([(-0.30, -WALL_Y, 4.02), (0.30, -WALL_Y, 4.02), (0.30, -WALL_Y, 4.78), (-0.30, -WALL_Y, 4.78)], (0, -0.06, 0), SAWN)
    for height in (4.18, 4.62):
        p.box((0, -WALL_Y - 0.065, height), (0.60, 0.03, 0.07), scaled(SAWN, 0.7))
    p.pole((0, -WALL_Y + 0.2, 5.08), (0, -WALL_Y - 0.78, 5.08), 0.06, sides=6, wrap=0.4)
    p.tube((0, -WALL_Y - 0.66, 5.02), (0, -WALL_Y - 0.66, 4.72), 0.014, sides=4)
    p.tube((0, -WALL_Y - 0.66, 4.72), (0, -WALL_Y - 0.66, 4.60), 0.04, 0.02, 6, IRON)
    # Straw in three layers on each side, longer at the bottom.
    slope = (RIDGE - EAVES) / WALL_X
    for x in (-1, 1):
        normal = Vector((x * slope, 0, 1)).normalized()
        for low, high, lift in ((1.62, 2.72, 0.0), (0.80, 1.86, 0.07), (0.0, 1.02, 0.14)):
            a, b = (Vector((x * t, 0, RIDGE - slope * t)) + normal * lift for t in (low, high))
            half = Vector((0, WALL_Y + 0.38, 0))
            p.prism([a - half, a + half, b + half, b - half], normal * 0.17, fade(scaled(STRAW, 0.62), scaled(STRAW, 0.98), b.z, a.z + 0.15))
        for y in (-WALL_Y - 0.41, WALL_Y + 0.41):
            p.pole((x * 2.70, y, RIDGE - slope * 2.70 - 0.05), (-x * 0.10, y, RIDGE + 0.02), 0.055, sides=6, wrap=0.6)
    p.tube((0, -WALL_Y - 0.46, RIDGE + 0.27), (0, WALL_Y + 0.46, RIDGE + 0.27), 0.15, sides=8, color=scaled(STRAW, 0.80))
    for y in (-1.6, -0.55, 0.55, 1.6):
        p.tube((0, y - 0.04, RIDGE + 0.27), (0, y + 0.04, RIDGE + 0.27), 0.165, sides=8, color=ROPE)
    # The colors of the kingdom.
    top = Vector((0, WALL_Y + 0.30, RIDGE + 0.35))
    p.pole(top, top + UP * 1.15, 0.035, 0.028, sides=6, wrap=0.3, tint=WEATHERED)
    p.tube(top + UP * 1.15, top + UP * 1.25, 0.05, 0.02, 7, GOLD)
    p.prism([top + Vector((0.03, 0, 1.10)), top + Vector((0.03, 0, 0.62)), top + Vector((0.95, 0, 0.86))], (0, 0.012, 0), BLUE, flutter=lambda q: min(max(q.x, 0) * 1.5, 1.0))
    # The door, with a lantern.
    y, x = 0.85, BASE_X
    p.box((x + 0.09, y, 1.42), (0.24, 1.14, 2.04), scaled(WEATHERED, 0.9), BARK)
    for k in range(4):
        p.box((x + 0.13, y - 0.345 + k * 0.23, 1.36), (0.22, 0.215, 1.80), scaled(BLUE, 0.92 if k % 2 else 0.80))
    for height in (0.85, 1.85):
        p.box((x + 0.135, y, height), (0.24, 0.86, 0.08), IRON)
    p.pole((WALL_X, y - 0.78, 2.62), (WALL_X + 0.42, y - 0.78, 2.62), 0.03, sides=6, wrap=0.3)
    p.lantern((WALL_X + 0.36, y - 0.78, 2.60))
    # What the wheel turns in: a block on the wall, and a trestle in the river.
    p.box((0, -BASE_Y - 0.06, AXLE), (0.50, 0.20, 0.44), WEATHERED, BARK)
    for side in (-1, 1):
        p.pole((side * 0.62, WHEEL_Y - 0.62, -1.4), (side * 0.10, WHEEL_Y - 0.62, AXLE + 0.12), 0.085, 0.075, sides=7, wrap=0.6, moss=0.4)
    p.pole((-0.44, WHEEL_Y - 0.62, 0.45), (0.44, WHEEL_Y - 0.62, 0.45), 0.055, sides=6, wrap=0.4)
    p.box((0, WHEEL_Y - 0.62, AXLE - 0.02), (0.40, 0.18, 0.30), WEATHERED, BARK)


def mill_wheel(p):
    """Turns around the middle, on an axle from front to back. The river pushes it from below."""
    count = 12
    rim = circle(count, WHEEL_RADIUS)
    rim = [Vector((v.x, 0, v.y)) for v in rim]
    for y in (-0.33, 0.33):
        for k in range(count):
            a, b = rim[k - 1], rim[k]
            p.prism([v + Vector((0, y - 0.035, 0)) for v in (a * 0.98, b * 0.98, b * 0.84, a * 0.84)], (0, 0.07, 0), scaled(WEATHERED, 0.90 if k % 2 else 1.0), BARK)
        for k in range(0, count, 2):
            p.pole((0, y, 0), rim[k] * 0.86 + Vector((0, y, 0)), 0.05, 0.042, sides=6, wrap=0.5, tint=WEATHERED)
    for k in range(count):
        out = rim[k].normalized()
        side = Vector((-out.z, 0, out.x))
        a, b = out * WHEEL_RADIUS * 0.74, out * WHEEL_RADIUS * 1.0
        # The ends show the wet side of the wood.
        p.prism([a - side * 0.025 - Vector((0, 0.36, 0)), b - side * 0.025 - Vector((0, 0.36, 0)), b - side * 0.025 + Vector((0, 0.36, 0)), a - side * 0.025 + Vector((0, 0.36, 0))], side * 0.05, scaled(WEATHERED, 0.80), BARK)
    p.pole((0, -0.72, 0), (0, 0.72, 0), 0.11, sides=8, wrap=0.6)
    for y in (-0.42, 0.42):
        p.tube((0, y - 0.05, 0), (0, y + 0.05, 0), 0.16, sides=8, color=IRON)


def mill_base(rock):
    """Courses of cut stone, with steps up to the door. Reaches into the river."""
    for course, (low, high) in enumerate(((-1.6, 0.42), (0.42, 0.99), (0.99, BASE_TOP))):
        for along, half, other in ((0, BASE_X, BASE_Y), (1, BASE_Y, BASE_X)):
            for side in (-1, 1):
                # The corners take turns between both walls.
                end = half if (course + along) % 2 else half - 0.42
                count = 5 if (course + along) % 2 else 4
                cuts = [-end + 2 * end * (k + (rock.rng.uniform(-0.14, 0.14) if 0 < k < count else 0)) / count for k in range(count + 1)]
                for a, b in zip(cuts, cuts[1:]):
                    out = other + rock.rng.uniform(-0.03, 0.03)
                    corners = [(t, side * d, z) for t in (a + 0.008, b - 0.008) for d in (out - 0.42, out) for z in (low, high - 0.012)]
                    rock.shape([Vector((t, d, z)) if along == 0 else Vector((d, t, z)) for t, d, z in corners], bevel=0.045)
    # So that nothing shows through the joints.
    rock.shape([Vector((x * (BASE_X - 0.09), y * (BASE_Y - 0.09), z)) for x in (-1, 1) for y in (-1, 1) for z in (-1.5, BASE_TOP - 0.02)], bevel=0)
    for out, top in ((0.50, 0.42), (0.90, 0.20)):
        rock.shape([Vector((x, 0.85 + y * 0.66, z)) for x in (BASE_X - 0.1, BASE_X + out) for y in (-1, 1) for z in (-0.9, top)], bevel=0.05)


def mill_goods(p):
    """Flour, ready to go."""
    p.barrel((-0.95, 0.25, -0.04), 1.05)
    p.sack((0.0, 0.28, -0.04), 1.1, FLOUR)
    p.sack((0.52, 0.20, -0.04), 1.0, scaled(FLOUR, 0.94))
    p.sack((0.98, 0.36, -0.04), 1.1, FLOUR)
    p.sack((0.30, -0.28, -0.04), 1.0, FLOUR)
    p.sack((-0.40, -0.22, -0.04), 0.85, scaled(FLOUR, 0.92))


def flour_cart(p):
    floor = cart(p)
    for x, y, size in ((-0.24, 0.76, 0.95), (0.24, 0.72, 1.0), (-0.23, 0.24, 1.0), (0.25, 0.20, 0.92), (0.0, -0.28, 0.95)):
        p.sack((x, y, floor), size, scaled(FLOUR, p.rng.uniform(0.92, 1.0)))


JETTY_LONG = 5.2


def jetty(p):
    """Starts on the shore and reaches out to the front. Height 0 is the top of its deck."""
    for x in (-0.46, 0.46):
        p.pole((x, 0.35, -0.14), (x, -JETTY_LONG + 0.05, -0.14), 0.085, sides=7, wrap=0.8, tint=(0.85, 0.82, 0.8))
    count = 20
    for k in range(count):
        y = 0.25 - (k + 0.5) * (JETTY_LONG + 0.25) / count
        p.plank((p.rng.uniform(-0.03, 0.03), y, -0.03), ((JETTY_LONG + 0.25) / count - 0.03, 1.24 + p.rng.uniform(-0.06, 0.06), 0.055), Matrix.Rotation(math.pi / 2 + p.rng.uniform(-0.02, 0.02), 3, "Z"), scaled(WEATHERED, p.rng.uniform(0.80, 1.0)))
    for y, top in ((-1.35, -0.08), (-3.2, 0.42), (-JETTY_LONG + 0.12, 0.55)):
        for x in (-0.66, 0.66):
            p.pole((x * 1.06, y, -2.4), (x, y, top), 0.085, 0.075, sides=7, wrap=0.6, moss=0.3)
        p.pole((-0.80, y, -0.29), (0.80, y, -0.29), 0.06, sides=6, wrap=0.5)
    # Rope around two of the posts, and a coil on the deck.
    for y, height in ((-3.2, 0.22), (-JETTY_LONG + 0.12, 0.33)):
        p.tube((-0.66, y, height), (-0.66, y, height + 0.10), 0.10, sides=8, color=ROPE)
    p.tube((0.34, -1.9, 0.0), (0.34, -1.9, 0.07), 0.20, sides=10, color=ROPE)
    p.tube((0.34, -1.9, 0.07), (0.34, -1.9, 0.13), 0.16, sides=10, color=scaled(ROPE, 0.9))
    p.sack((0.32, -4.10, 0.0), 0.95, FLOUR)
    p.sack((0.28, -4.62, 0.0), 0.90, scaled(FLOUR, 0.93))
    # Holds the boat, which lies on the left.
    p.tube((-0.70, -JETTY_LONG + 0.12, 0.38), (-1.48, -JETTY_LONG - 0.38, -0.14), 0.016, sides=5, color=ROPE)


def rowboat(p):
    """Its bow is at the front. Height 0 is the water, which stays out, since the floor is above it."""
    half = [(0.44, 1.62), (0.64, 0.75), (0.66, -0.25), (0.46, -1.15), (0.05, -1.85)]
    outline = [Vector((x, y, 0)) for x, y in half] + [Vector((-x, y, 0)) for x, y in reversed(half)]
    high, deep, narrow = 0.47, -0.16, 0.76
    top, foot = [v + UP * high for v in outline], [v * narrow + UP * deep for v in outline]
    middle = Vector((0, -0.1, 0))
    for k in range(len(outline)):
        n = (k + 1) % len(outline)
        normal = (top[n] - top[k]).cross(foot[k] - top[k]).normalized()
        if normal.dot((top[k] + top[n]) / 2 - middle) < 0:
            normal = -normal
        # Three boards, the highest one in blue.
        for low, up, color in ((0.0, 0.36, scaled(SAWN, 0.72)), (0.36, 0.72, scaled(SAWN, 0.88)), (0.72, 1.0, BLUE)):
            p.prism([foot[k].lerp(top[k], low), foot[n].lerp(top[n], low), foot[n].lerp(top[n], up), foot[k].lerp(top[k], up)], -normal * 0.035, color)
        p.tube(top[k], top[n], 0.032, sides=6, color=SAWN)
    p.prism([v * 0.99 for v in foot], UP * 0.24, fade(scaled(SAWN, 0.5), scaled(SAWN, 0.62), deep, 0.08))
    for y, wide in ((0.95, 1.10), (-0.20, 1.24)):
        p.plank((0, y, 0.34), (0.26, wide, 0.045), ACROSS, WEATHERED)
    # The oars lie inside.
    for x, turn in ((-0.20, 0.05), (0.12, -0.04)):
        a, b = Vector((x, 1.50, 0.42)), Vector((x + turn * 4, -1.10, 0.42))
        p.tube(a, b, 0.024, sides=6, color=FRESH)
        way = (b - a).normalized()
        side = way.cross(UP).normalized() * 0.085
        p.prism([b - side * 0.5, b + side * 0.5, b + way * 0.12 + side, b + way * 0.46 + side, b + way * 0.46 - side, b + way * 0.12 - side], UP * 0.022, FRESH)
    p.tube((0, -1.78, high + 0.01), (0, -1.70, high + 0.07), 0.045, sides=6, color=IRON)


def net_rack(p):
    """A fishing net, hung up to dry."""
    wide, high = 1.75, 1.75
    for x in (-wide, wide):
        for side in (-1, 1):
            p.pole((x, side * 0.48, -0.35), (x, -side * 0.10, high + 0.18), 0.045, 0.038, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-wide - 0.22, 0, high), (wide + 0.22, 0, high), 0.045, sides=7, wrap=0.6, tint=WEATHERED)
    columns, rows = 12, 6
    def knot(i, j):
        t = i / columns * 2 - 1
        sag = 0.16 * math.sin(i / columns * math.pi * 3) ** 2
        fall = j / rows
        return Vector((t * (wide - 0.12) * (1 - 0.06 * fall), -0.07 - 0.16 * fall * math.sin(i * 1.3) ** 2, high - 0.05 - fall * 1.22 - sag * fall))
    for i in range(columns + 1):
        for j in range(rows):
            p.tube(knot(i, j), knot(i, j + 1), 0.012, sides=4, color=ROPE)
            if i < columns:
                p.tube(knot(i, j + 1), knot(i + 1, j + 1), 0.012, sides=4, color=ROPE)
    # Floats along the lower edge.
    for i in range(0, columns + 1, 2):
        a = knot(i, rows)
        p.tube(a - UP * 0.07, a + UP * 0.07, 0.055, sides=7, color=BLUE if i % 4 else GOLD)
    trap(p, (wide - 0.35, -0.72, 0.0), (0, 0, 1), 0.85)


def fish(p, top, long, turn):
    """Hangs with its head down."""
    top = Vector(top)
    side = Vector((math.cos(turn), math.sin(turn), 0))
    thick = Vector((-side.y, side.x, 0)) * 0.05
    p.prism([top + side * a * long + UP * b * long - thick / 2 for a, b in ((-0.03, -0.20), (0.03, -0.20), (0.15, -0.50), (0.12, -0.78), (0.0, -1.0), (-0.12, -0.80), (-0.12, -0.50))], thick, lambda q: FISH_BACK if (q - top).dot(side) > 0.1 * long else FISH)
    p.prism([top + side * a * long + UP * b * long - thick / 4 for a, b in ((-0.12, 0.0), (0.12, 0.0), (0.03, -0.22), (-0.03, -0.22))], thick / 2, FISH_BACK)


def bucket(p, foot, size=1.0, inside=(0.30, 0.50, 0.62)):
    foot = Vector(foot)
    p.tube(foot, foot + UP * 0.32 * size, 0.13 * size, 0.17 * size, 10, scaled(SAWN, 0.72), SAWN)
    p.tube(foot + UP * 0.322 * size, foot + UP * 0.327 * size, 0.145 * size, sides=10, color=inside)
    for height, wide in ((0.06, 0.142), (0.24, 0.166)):
        p.tube(foot + UP * height * size, foot + UP * (height + 0.035) * size, wide * size, sides=10, color=IRON)


def trap(p, foot, way, size=1.0):
    """A basket that fish swim into and can't leave."""
    foot, way = Vector(foot), Vector(way).normalized()
    for low, high, a, b in ((0.0, 0.42, 0.24, 0.22), (0.42, 0.68, 0.22, 0.10)):
        p.tube(foot + way * low * size, foot + way * high * size, a * size, b * size, 10, scaled(WICKER, 0.72), scaled(WICKER, 0.86))
    for along, wide in ((0.02, 0.262), (0.16, 0.25), (0.30, 0.245), (0.43, 0.238), (0.56, 0.18), (0.66, 0.125)):
        p.tube(foot + way * (along - 0.018) * size, foot + way * (along + 0.018) * size, wide * size, sides=10, color=WICKER)


def fish_rack(p):
    """The catch, hung up to dry, and a bucket below."""
    wide = 1.15
    for x in (-wide, wide):
        for side in (-1, 1):
            p.pole((x, side * 0.42, -0.35), (x, -side * 0.09, 1.66), 0.04, 0.034, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-wide - 0.2, 0, 1.52), (wide + 0.2, 0, 1.52), 0.038, sides=7, wrap=0.5, tint=WEATHERED)
    for k in range(8):
        x = -0.92 + k * 0.262
        long = p.rng.uniform(0.44, 0.58)
        p.tube((x, 0, 1.56), (x, 0, 1.38), 0.008, sides=4, color=ROPE)
        fish(p, (x, 0, 1.40), long, p.rng.uniform(-0.5, 0.5))
    bucket(p, (0.55, -0.50, -0.03), 1.05)
    p.crate((-0.62, -0.55, -0.04), 0.42, 0.3)


def fishing_place(p):
    """A rod on a forked stick, a stool, and traps. The river is to the front."""
    a, b = Vector((0.0, 0.62, 0.05)), Vector((0.10, -2.35, 1.62))
    hold = a.lerp(b, 0.30)
    p.pole(hold * 1 - UP * 0.95, hold - UP * 0.02, 0.028, sides=6, wrap=0.3)
    for side in (-1, 1):
        p.pole(hold - UP * 0.06, hold + Vector((side * 0.10, 0, 0.12)), 0.018, 0.014, sides=5, wrap=0.2)
    p.tube(a, a.lerp(b, 0.35), 0.024, 0.018, 6, (0.62, 0.40, 0.22), WICKER)
    p.tube(a.lerp(b, 0.35), b, 0.018, 0.008, 6, WICKER)
    line = b + Vector((0.05, -0.12, -2.25))
    p.tube(b, line, 0.005, sides=4, color=CANVAS)
    p.tube(line - UP * 0.02, line + UP * 0.10, 0.035, sides=7, color=GOLD)
    # A stool with three legs.
    for k in range(3):
        angle = k * math.tau / 3
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(Vector((0.62, 0.55, -0.12)) + out * 0.20, Vector((0.62, 0.55, 0.36)) + out * 0.10, 0.024, sides=5, wrap=0.3)
    p.pole((0.62, 0.55, 0.35), (0.62, 0.55, 0.41), 0.20, sides=10, tint=WEATHERED)
    bucket(p, (1.05, 0.15, -0.04))
    trap(p, (-0.62, 0.42, 0.0), (0, 0, 1))
    trap(p, (-1.16, 0.14, 0.21), (0.35, 1.0, 0.0), 0.95)


PROPS = {f.__name__: f for f in (mill, mill_wheel, mill_goods, flour_cart, jetty, rowboat, net_rack, fish_rack, fishing_place)}
STONE = {f.__name__: f for f in (mill_base,)}

if __name__ == "__main__":
    make(PROPS, STONE, "river_props.blend")
