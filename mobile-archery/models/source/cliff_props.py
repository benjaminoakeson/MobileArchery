"""Builds what people left at the cliffs and exports it to ../props/<name>.glb: a rope bridge, a crane, a
merchant's wagon, the gate of the kingdom, a guard's booth and a pole with a banner.

Run: blender --background --python <full path to>/cliff_props.py               everything
     blender --background --python <full path to>/cliff_props.py -- gate crane  only these

Works like props.py, and uses its tools, so read that first.
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from highland_props import banner
from plants import BARK
from props import BLUE, BURLAP, CANVAS, CANVAS_LOW, GOLD, IRON, ROPE, SAWN, SYMBOLS, fade, make
from trees import UP, scaled
from wood import WEATHERED

ACROSS = Matrix.Rotation(math.pi / 2, 3, "Z")
# Between the posts at both ends of the rope bridge.
BRIDGE_REACH, BRIDGE_SAG = 14.75, 1.5
CLAY = (0.66, 0.40, 0.28)


def rope_bridge(p):
    """Reaches along X. The deck starts and ends at height 0 and hangs lower in the middle."""
    end = BRIDGE_REACH - 0.25

    def deck(x):
        return 0.05 - BRIDGE_SAG * (1 - (x / end) ** 2)

    def rail(x):
        return 1.18 - (BRIDGE_SAG + 0.12) * (1 - (x / BRIDGE_REACH) ** 2)

    count = 54
    pitch = 2 * end / count
    for i in range(count):
        x = -end + (i + 0.5) * pitch
        slope = math.atan(2 * BRIDGE_SAG * x / end ** 2)
        turn = Matrix.Rotation(p.rng.uniform(-0.03, 0.03), 3, "Z") @ Matrix.Rotation(-slope, 3, "Y")
        p.plank((x, p.rng.uniform(-0.04, 0.04), deck(x) - 0.03), (pitch - 0.09, 1.42 + p.rng.uniform(-0.08, 0.08), 0.06), turn, scaled(WEATHERED, p.rng.uniform(0.80, 1.04)))
    pieces = 10
    for y in (-1, 1):
        for i in range(pieces):
            a, b = (-end + 2 * end * k / pieces for k in (i, i + 1))
            p.tube((a, y * 0.55, deck(a) - 0.10), (b, y * 0.55, deck(b) - 0.10), 0.055, sides=5)
            a, b = (-BRIDGE_REACH + 2 * BRIDGE_REACH * k / pieces for k in (i, i + 1))
            p.tube((a, y * 0.82, rail(a)), (b, y * 0.82, rail(b)), 0.050, sides=5)
        for i in range(1, 15):
            x = -end + 2 * end * i / 15
            p.tube((x, y * 0.82, rail(x)), (x, y * 0.62, deck(x) - 0.08), 0.018, sides=4)
        # Small flags, so that it shows from afar.
        for i in range(16):
            x = -end + 2 * end * (i + 0.5) / 16
            top = rail(x) - 0.03
            p.prism([(x - 0.19, y * 0.82, top), (x + 0.19, y * 0.82, top), (x, y * 0.83, top - 0.46)], (0, 0.012, 0), (BLUE, GOLD)[(i + (y > 0)) % 2], flutter=lambda q, top=top: min(max((top - q.z) * 1.6, 0), 0.7))
        for x in (-1, 1):
            foot = Vector((x * BRIDGE_REACH, y * 0.86, 0))
            p.pole(foot - UP * 1.0, foot + UP * 1.50, 0.13, 0.11, sides=8, wrap=0.8, moss=0.2)
            for height in (1.14, 1.20):
                p.tube(foot + UP * height, foot + UP * (height + 0.05), 0.145, sides=8)
            # Tied to a stake in the ground.
            p.tube(foot + UP * 1.18, foot + Vector((x * 1.15, y * 0.12, 0.02)), 0.028, sides=5)
            p.pole(foot + Vector((x * 1.02, y * 0.12, -0.5)), foot + Vector((x * 1.22, y * 0.12, 0.22)), 0.055, sides=6, wrap=0.4)
    for x in (-1, 1):
        p.pole((x * BRIDGE_REACH, -1.0, -0.06), (x * BRIDGE_REACH, 1.0, -0.06), 0.09, sides=7, wrap=0.6)


def crane(p):
    """Reaches over the edge at the front, with a crate on its rope."""
    for x in (-0.42, 0.42):
        p.pole((x, -0.70, 0.02), (x, 0.95, 0.02), 0.10, sides=7, wrap=0.6)
        # A stand for the winch.
        p.pole((x, 0.85, -0.1), (x, 0.42, 1.12), 0.06, sides=6, wrap=0.5, tint=WEATHERED)
        p.pole((x, 0.72, 0.10), (x * 0.18, 0.04, 2.35), 0.055, sides=6, wrap=0.5, tint=WEATHERED)
        p.pole((x, -0.62, 0.10), (x * 0.18, -0.04, 1.70), 0.055, sides=6, wrap=0.5, tint=WEATHERED)
    for y in (-0.55, 0.45):
        p.pole((-0.72, y, 0.08), (0.72, y, 0.08), 0.085, sides=7, wrap=0.6)
    p.pole((0, 0, -0.6), (0, 0, 3.50), 0.13, 0.11, sides=8, wrap=0.8)
    tail, tip = Vector((0, 1.05, 2.78)), Vector((0, -3.95, 4.28))
    p.pole(tail, tip, 0.10, 0.075, sides=8, wrap=0.8, tint=WEATHERED)
    p.pole((0, -0.06, 1.85), tail.lerp(tip, 0.62), 0.065, sides=6, wrap=0.5, tint=WEATHERED)
    for height in (3.02, 3.09, 3.16):
        p.tube((0, 0, height), (0, 0, height + 0.05), 0.145, sides=8)
    # The winch, with a crank on both sides.
    p.pole((-0.62, 0.45, 1.05), (0.62, 0.45, 1.05), 0.045, sides=7, wrap=0.4)
    p.tube((-0.24, 0.45, 1.05), (0.24, 0.45, 1.05), 0.14, sides=9)
    for x in (-1, 1):
        a = Vector((x * 0.60, 0.45, 1.05))
        b = a + Vector((0, -0.20, 0.28)) * x
        p.pole(a, b, 0.026, sides=5, wrap=0.3, tint=SAWN)
        p.pole(b, b + Vector((x * 0.24, 0, 0)), 0.024, sides=5, wrap=0.3, tint=SAWN)
    # Two wheels lead the rope to the hook.
    low, high = tail.lerp(tip, 0.10) + UP * 0.20, tip + Vector((0, 0.10, -0.16))
    for middle in (low, high):
        p.tube(middle - Vector((0.04, 0, 0)), middle + Vector((0.04, 0, 0)), 0.13, sides=10, color=IRON)
    p.tube((0, 0.57, 1.10), low + Vector((0, 0.13, 0)), 0.018, sides=4)
    p.tube(low + UP * 0.13, high + Vector((0, 0, 0.13)), 0.018, sides=4)
    hang = high + Vector((0, -0.13, 0))
    hook = Vector((hang.x, hang.y, 1.92))
    p.tube(hang, hook, 0.020, sides=4)
    p.tube(hook + UP * 0.02, hook - UP * 0.14, 0.05, 0.03, 6, IRON)
    size = 0.86
    foot = Vector((hang.x, hang.y, 0.48))
    p.crate(foot, size, 0.35)
    turn = Matrix.Rotation(0.35, 3, "Z")
    for x, y in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        side = foot + turn @ Vector((x, y, 0)) * size * 0.50
        p.tube(hook - UP * 0.10, side + UP * (size + 0.01), 0.016, sides=4)
        p.tube(side + UP * (size + 0.01), side, 0.020, sides=4)
    # What came up before.
    p.crate((1.35, -0.22, -0.03), 0.72, 0.2)
    p.crate((1.40, -0.20, 0.69), 0.50, 0.6)
    p.barrel((1.50, 0.50, -0.03), 0.95)
    p.sack((0.98, 0.46, -0.02), 0.95)


def merchant_wagon(p):
    """A covered wagon with its wares under an awning on its +X side. The front is where a horse would be."""
    floor, half, front, back = 0.92, 0.72, -1.55, 1.55
    for y, radius in ((-1.02, 0.48), (0.98, 0.60)):
        for x in (-1, 1):
            p.wheel((x * 0.92, y, radius - 0.02), radius)
        p.pole((-0.95, y, radius - 0.02), (0.95, y, radius - 0.02), 0.05, sides=7, wrap=0.4)
        p.pole((-0.5, y, radius), (-0.5, y, floor), 0.05, sides=6, wrap=0.3)
        p.pole((0.5, y, radius), (0.5, y, floor), 0.05, sides=6, wrap=0.3)
    for i in range(8):
        y = front + (i + 0.5) * (back - front) / 8
        p.plank((0, y, floor), ((back - front) / 8 - 0.02, half * 2, 0.06), ACROSS, scaled(WEATHERED, p.rng.uniform(0.8, 1.0)))
    for x in (-1, 1):
        p.plank((x * (half + 0.03), 0, floor + 0.17), (0.045, back - front + 0.1, 0.25), Matrix.Identity(3), scaled(WEATHERED, 0.9))
        p.box((x * (half + 0.03), 0, floor + 0.44), (0.045, back - front + 0.1, 0.25), BLUE)
        p.plank((x * (half + 0.055), 0, floor + 0.585), (0.06, back - front + 0.14, 0.05), Matrix.Identity(3), scaled(GOLD, 0.95))
    for y in (front, back):
        p.plank((0, y, floor + 0.28), (0.045, half * 2, 0.50), ACROSS, scaled(WEATHERED, 0.86))
    # The shaft rests on the ground.
    p.pole((0, front + 0.30, 0.52), (0, front - 2.0, 0.06), 0.055, 0.045, sides=7, wrap=0.6, tint=WEATHERED)
    p.pole((-0.46, front - 1.55, 0.17), (0.46, front - 1.55, 0.17), 0.035, sides=6, wrap=0.3)
    # Canvas over hoops, a little wider at both ends.
    segments, wall, top = 7, floor + 0.58, 1.12
    ends = (front - 0.22, -0.52, 0.52, back + 0.22)
    def arch(y):
        wide = half + (0.12 if abs(y) > 1 else 0.05)
        return [Vector((-math.cos(k / segments * math.pi) * wide, y, wall + math.sin(k / segments * math.pi) ** 0.8 * (top + (0.10 if abs(y) > 1 else 0)))) for k in range(segments + 1)]
    for i, (a, b) in enumerate(zip(ends, ends[1:])):
        one, two = arch(a), arch(b)
        for k in range(segments):
            middle = Vector((0, (a + b) / 2, wall))
            quad = [one[k], one[k + 1], two[k + 1], two[k]]
            normal = (quad[1] - quad[0]).cross(quad[2] - quad[1]).normalized()
            if normal.dot(quad[0] - middle) > 0:
                normal = -normal
            p.prism(quad, normal * 0.03, scaled(CANVAS, 1.0 if i != 1 else 0.95) if 0 < k < segments - 1 else fade(CANVAS_LOW, CANVAS, wall, wall + 0.6))
    for y in ends:
        row = arch(y)
        for a, b in zip(row, row[1:]):
            p.tube(a * 1.0 + UP * 0.012, b * 1.0 + UP * 0.012, 0.030, sides=5, color=BLUE if abs(y) > 1 else ROPE)
    p.lantern((0, front - 0.20, wall + top + 0.02))
    # The awning: five stripes.
    a, b = Vector((half + 0.10, 0, wall + 0.62)), Vector((half + 1.75, 0, 1.72))
    for i in range(5):
        y0, y1 = (-1.25 + 2.5 * k / 5 for k in (i, i + 1))
        color = BLUE if i % 2 == 0 else CANVAS
        p.prism([a + Vector((0, y0, 0)), a + Vector((0, y1, 0)), b + Vector((0, y1, 0)), b + Vector((0, y0, 0))], (0, 0, 0.025), color)
        p.prism([b + Vector((0, y0, 0.02)), b + Vector((0, y1, 0.02)), b + Vector((0.02, y1 - 0.04, -0.22)), b + Vector((0.02, y0 + 0.04, -0.22))], (0.02, 0, 0), scaled(color, 0.9), flutter=lambda q: min(max((1.70 - q.z) * 2.5, 0), 0.6))
    for y in (-1.22, 1.22):
        p.pole((b.x - 0.04, y, -0.4), (b.x - 0.04, y, 1.74), 0.035, sides=6, wrap=0.4, tint=WEATHERED)
    # A table with cloth, jars and bowls.
    for y in (-0.75, 0.75):
        for x in (1.28, 1.72):
            p.pole((x, y, -0.2), (x, y, 0.70), 0.032, sides=5, wrap=0.3)
    for i in range(3):
        p.plank((1.30 + i * 0.20, 0, 0.72), (0.19, 1.80, 0.045), Matrix.Identity(3), scaled(SAWN, p.rng.uniform(0.92, 1.1)))
    for i, (color, tint) in enumerate(((BLUE, 1.1), (GOLD, 0.95), ((0.62, 0.30, 0.26), 1.0), (CANVAS, 0.95))):
        x, y, z = ((1.40, -0.62, 0.82), (1.58, -0.60, 0.82), (1.49, -0.61, 0.96), (1.30, -0.10, 0.82))[i]
        p.tube((x, y - 0.24, z), (x, y + 0.24, z), 0.08, sides=8, color=scaled(color, tint))
    for x, y, size in ((1.62, 0.02, 1.0), (1.40, 0.36, 1.25), (1.64, 0.48, 0.85)):
        low = Vector((x, y, 0.745))
        p.tube(low, low + UP * 0.12 * size, 0.055 * size, 0.09 * size, 8, scaled(CLAY, 0.85), CLAY)
        p.tube(low + UP * 0.12 * size, low + UP * 0.22 * size, 0.09 * size, 0.045 * size, 8, CLAY)
        p.tube(low + UP * 0.22 * size, low + UP * 0.26 * size, 0.045 * size, 0.065 * size, 8, scaled(CLAY, 1.1))
    p.crate((1.02, -1.55, -0.03), 0.58, 0.3)
    p.sack((1.55, -1.50, -0.02), 0.95)
    p.barrel((1.10, 1.60, -0.03), 0.95)
    # A stool to sit on.
    p.tube((2.45, 0.35, 0.40), (2.45, 0.35, 0.46), 0.18, sides=9, color=SAWN)
    for k in range(3):
        out = Vector((math.cos(k * math.tau / 3), math.sin(k * math.tau / 3), 0))
        p.pole(Vector((2.45, 0.35, 0.42)) + out * 0.10, Vector((2.45, 0.35, -0.10)) + out * 0.20, 0.022, sides=5, wrap=0.3)


def banner_pole(p):
    """The banner of the kingdom, as high as a house."""
    p.pole((0, 0, -0.8), (0, 0, 5.4), 0.10, 0.065, sides=8, wrap=0.8)
    for k in range(3):
        out = Vector((math.cos(k * math.tau / 3 + 0.5), math.sin(k * math.tau / 3 + 0.5), 0))
        p.pole(out * 0.62 - UP * 0.4, out * 0.05 + UP * 0.95, 0.045, sides=6, wrap=0.4, tint=WEATHERED)
    p.tube((0, 0, 5.4), (0, 0, 5.52), 0.10, 0.12, 8, GOLD)
    p.tube((0, 0, 5.52), (0, 0, 5.76), 0.12, 0.015, 8, GOLD)
    banner(p, (0, -0.13, 5.02), 1.20, 2.35)
    p.tube((0, 0.10, 5.05), (0, -0.17, 5.05), 0.035, sides=6)


def gate(p):
    """Two wide open doors on tall posts, 7 m apart. Opens to the front. The ground may rise there."""
    hinge = 3.45
    crown = SYMBOLS["crown"]
    for side in (-1, 1):
        post = Vector((side * hinge, 0, 0))
        p.pole(post - UP * 1.0, post + UP * 4.75, 0.20, 0.17, sides=9, wrap=1.0, moss=0.2)
        p.tube(post + UP * 4.75, post + UP * 4.86, 0.23, sides=9, color=GOLD)
        p.tube(post + UP * 4.86, post + UP * 5.20, 0.16, 0.02, 9, GOLD)
        # An arm to the outside with a banner.
        p.pole(post + Vector((-side * 0.25, 0, 4.42)), post + Vector((side * 1.46, 0, 4.42)), 0.07, sides=7, wrap=0.5, tint=WEATHERED)
        p.pole(post + Vector((0, 0, 3.75)), post + Vector((side * 0.62, 0, 4.38)), 0.05, sides=6, wrap=0.4, tint=WEATHERED)
        banner(p, post + Vector((side * 0.84, -0.10, 4.24)), 0.90, 1.95)
        p.pole(post + Vector((0, 0.06, 3.62)), post + Vector((0, -0.66, 3.62)), 0.045, sides=6, wrap=0.4, tint=WEATHERED)
        p.lantern(post + Vector((0, -0.56, 3.58)))
        # The door, higher toward the middle of the gate when closed.
        way = Vector((side * 0.10, -0.995, 0))
        out = Vector((side * 0.995, 0.10, 0))
        start = post + way * 0.24
        boards, wide, low = 8, 3.10, 0.32
        def high(s):
            return 2.75 + 0.55 * math.sin(s / wide * math.pi / 2)
        for i in range(boards):
            a, b = wide * i / boards + 0.012, wide * (i + 1) / boards - 0.012
            tint = scaled(WEATHERED, p.rng.uniform(0.78, 1.0))
            p.prism([start + way * a + UP * low - out * 0.045, start + way * b + UP * low - out * 0.045, start + way * b + UP * high(b) - out * 0.045, start + way * a + UP * high(a) - out * 0.045], out * 0.09, tint, BARK)
        def bar(a, za, b, zb, size=0.20, thick=0.19, color=scaled(SAWN, 0.72)):
            one, two = start + way * a + UP * za, start + way * b + UP * zb
            up = (two - one).cross(out).normalized() * size / 2
            p.prism([one - up - out * thick / 2, two - up - out * thick / 2, two + up - out * thick / 2, one + up - out * thick / 2], out * thick, color, BARK)
        bar(0, 0.72, wide, 0.72)
        bar(0, 2.42, wide, 2.42)
        bar(0.12, 0.80, wide - 0.12, 2.34, 0.18, 0.16)
        for height in (0.72, 2.42):
            bar(-0.30, height, 0.85, height, 0.09, 0.23, IRON)
        # A crown on a blue shield, on both sides.
        middle = start + way * wide * 0.5 + UP * 1.62
        shield = [(-0.42, 0.44), (0.42, 0.44), (0.42, -0.10), (0.0, -0.56), (-0.42, -0.10)]
        for size, thick, color in ((1.14, 0.24, GOLD), (1.0, 0.27, BLUE)):
            p.prism([middle + way * x * size + UP * z * size - out * thick / 2 for x, z in shield], out * thick, color)
        for outline, color in crown:
            p.prism([middle + way * x * 0.29 + UP * (y * 0.27 + 0.05) - out * 0.15 for x, y in outline], out * 0.30, color)


def guard_booth(p):
    """A small house for one guard, open to the front."""
    half, eaves = 0.68, 2.12
    for x in (-1, 1):
        for y in (-1, 1):
            p.pole((x * half, y * half, -0.5), (x * half, y * half, eaves + 0.05), 0.06, sides=6, wrap=0.5)
    boards = 5
    for i in range(boards):
        s = -half + (i + 0.5) * 2 * half / boards
        color = scaled(BLUE, 1.0) if i % 2 == 0 else CANVAS
        size = 2 * half / boards - 0.012
        p.box((s, half, (eaves - 0.25) / 2), (size, 0.05, eaves + 0.25), color)
        for x in (-1, 1):
            p.box((x * half, s, (eaves - 0.25) / 2), (0.05, size, eaves + 0.25), color)
    for i in range(4):
        p.plank((0, -half + (i + 0.5) * half / 2, 0.20), (half / 2 - 0.015, half * 2, 0.06), ACROSS, scaled(WEATHERED, p.rng.uniform(0.8, 1.0)))
    # The step in front of the floor.
    p.plank((0, -half, 0.03), (0.07, half * 2, 0.30), ACROSS, scaled(WEATHERED, 0.85))
    ridge = eaves + 0.62
    p.prism([(-half, half - 0.03, eaves - 0.02), (half, half - 0.03, eaves - 0.02), (0, half - 0.03, ridge)], (0, 0.06, 0), scaled(WEATHERED, 0.9), BARK)
    p.prism([(-half, -half - 0.03, eaves - 0.02), (half, -half - 0.03, eaves - 0.02), (0, -half - 0.03, ridge)], (0, 0.06, 0), scaled(WEATHERED, 0.9), BARK)
    for x in (-1, 1):
        for low, high, lift, tint in ((1.02, 0.46, 0.0, 0.82), (0.54, 0.0, 0.05, 0.96)):
            def at(w, y):
                return Vector((x * w, y, ridge + 0.06 - w * 0.90 + lift))
            p.prism([at(low, -0.98), at(low, 0.98), at(high, 0.98), at(high, -0.98)], UP * 0.06, scaled(WEATHERED, tint), BARK)
    p.pole((0, -1.04, ridge + 0.14), (0, 1.04, ridge + 0.14), 0.055, sides=6, wrap=0.4)
    p.tube((0, -1.06, ridge + 0.14), (0, -1.16, ridge + 0.14), 0.075, 0.03, 7, GOLD)
    # A crown on the gable.
    for outline, color in SYMBOLS["crown"]:
        p.prism([(x * 0.17, -half - 0.03, eaves + 0.20 + y * 0.16) for x, y in outline], (0, -0.03, 0), color)
    p.pole((half, -half + 0.05, eaves - 0.14), (half, -half - 0.42, eaves - 0.14), 0.035, sides=6, wrap=0.3, tint=WEATHERED)
    p.lantern((half, -half - 0.34, eaves - 0.17))
    # A stool inside, a horn on the wall and a spear outside.
    p.box((0, 0.30, 0.60), (0.60, 0.34, 0.05), SAWN)
    for x in (-0.24, 0.24):
        p.box((x, 0.30, 0.40), (0.05, 0.28, 0.36), scaled(SAWN, 0.8))
    points = [Vector((-0.26, half - 0.09, 1.56)), Vector((-0.10, half - 0.09, 1.44)), Vector((0.08, half - 0.09, 1.44)), Vector((0.24, half - 0.09, 1.56))]
    for k, (a, b) in enumerate(zip(points, points[1:])):
        p.tube(a, b, 0.022 + 0.018 * k, 0.040 + 0.018 * k, 7, (0.93, 0.86, 0.70) if k < 2 else GOLD)
    p.pole((-0.60, -1.30, -0.05), (-0.60, -1.06, 2.15), 0.024, sides=6, wrap=0.4, tint=SAWN)
    p.tube((-0.60, -1.062, 2.13), (-0.60, -1.053, 2.21), 0.034, sides=6, color=GOLD)
    p.tube((-0.60, -1.053, 2.21), (-0.60, -1.022, 2.50), 0.045, 0.004, 6, IRON)


PROPS = {f.__name__: f for f in (rope_bridge, crane, merchant_wagon, banner_pole, gate, guard_booth)}

if __name__ == "__main__":
    make(PROPS, {}, "cliff_props.blend")
