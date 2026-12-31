"""Builds the things people left in the forest and exports them to ../props/<name>.glb: a camp, a
woodcutter's place, lanterns, a signpost and milestones.

Run: blender --background --python <full path to>/props.py                  everything
     blender --background --python <full path to>/props.py -- tent handcart  only these

Made of blocks without dents (convex ones) with the tools of wood.py, so read that first. The front of
everything looks toward +Z in Godot. Cloth, rope, straw and metal use the plain cell of plant_atlas.png
and get their color here. Vertex color alpha is how much a point flutters in the wind. Things in STONE
are made with rocks.py instead, so arrows bounce off them.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rocks
from plants import BARK, PLAIN
from trees import UP, mix, scaled
from wood import WEATHERED, Wood, build

OUTPUT = HERE.parent / "props"

CANVAS, CANVAS_LOW = (1.0, 0.91, 0.72), (0.80, 0.68, 0.49)
BLUE, GOLD = (0.25, 0.40, 0.66), (0.98, 0.76, 0.27)
ROPE, IRON, STRAW = (0.74, 0.61, 0.40), (0.33, 0.34, 0.38), (0.93, 0.77, 0.40)
BURLAP, SOOT, GLOW = (0.72, 0.58, 0.40), (0.24, 0.22, 0.21), (1.0, 0.90, 0.50)
# Boards, and freshly split wood.
SAWN = (0.80, 0.60, 0.40)
FRESH = (1.0, 0.86, 0.62)


def fade(low, high, bottom, top):
    """A color that changes with height."""
    return lambda p: mix(low, high, min(max((p.z - bottom) / (top - bottom), 0), 1))


def circle(count, radius, height=0.0, turn=0.0):
    return [Vector((math.cos(turn + k / count * math.tau) * radius, math.sin(turn + k / count * math.tau) * radius, height)) for k in range(count)]


class Props(Wood):
    def prism(self, outline, offset, color, cell=PLAIN, flutter=None):
        """A flat outline without dents, given a thickness. color and flutter may depend on the place."""
        outline, offset = [Vector(p) for p in outline], Vector(offset)
        middle = sum(outline, Vector()) / len(outline) + offset / 2
        rings = [outline, [p + offset for p in outline]]
        sides = [rings[0], rings[1]] + [[rings[0][k - 1], rings[0][k], rings[1][k], rings[1][k - 1]] for k in range(len(outline))]
        for corners in sides:
            normal = (corners[1] - corners[0]).cross(corners[2] - corners[1]).normalized()
            if normal.dot(corners[0] - middle) < 0:
                normal, corners = -normal, corners[::-1]
            across = (corners[1] - corners[0]).normalized()
            along = normal.cross(across)
            spots = [((p - corners[0]).dot(across), (p - corners[0]).dot(along)) for p in corners]
            low = [min(s[k] for s in spots) for k in (0, 1)]
            wide = [max(max(s[k] for s in spots) - low[k], 0.001) for k in (0, 1)]
            # The grain of wood runs along the longer way.
            order = (0, 1) if wide[1] >= wide[0] else (1, 0)
            light = 0.80 + 0.20 * normal.z if normal.z >= 0 else 0.80 + 0.35 * normal.z
            face = []
            for p, spot in zip(corners, spots):
                u, v = ((spot[k] - low[k]) / wide[k] for k in order)
                uv = (cell[0] + (cell[2] - cell[0]) * u * 0.5, cell[1] + (cell[3] - cell[1]) * v)
                face.append(self.point(p, normal, uv, scaled(color(p) if callable(color) else color, light)))
                if flutter:
                    self.colors[-1] = (*self.colors[-1][:3], flutter(p))
            self.faces.append(tuple(face))
        self.count += 1

    def tube(self, start, end, radius, end_radius=None, sides=8, color=ROPE, end_color=None):
        """Round, without any texture."""
        start, end = Vector(start), Vector(end)
        end_radius = radius if end_radius is None else end_radius
        end_color = end_color or color
        along = (end - start).normalized()
        side = along.cross(UP if abs(along.z) < 0.9 else Vector((1, 0, 0))).normalized()
        other = along.cross(side)
        uv = ((PLAIN[0] + PLAIN[2]) / 2, (PLAIN[1] + PLAIN[3]) / 2)
        outs = [side * math.cos(k / sides * math.tau) + other * math.sin(k / sides * math.tau) for k in range(sides)]
        slant = along * ((radius - end_radius) / max((end - start).length, 0.001))
        rows = [[self.point(p + out * size, out + slant, uv, scaled(tint, 0.86 + 0.14 * out.z)) for out in outs]
                for p, size, tint in ((start, radius, color), (end, end_radius, end_color))]
        for k in range(sides):
            n = (k + 1) % sides
            self.faces.append((rows[0][k], rows[0][n], rows[1][n], rows[1][k]))
        for p, size, tint, way in ((start, radius, color, -along), (end, end_radius, end_color, along)):
            corners = [self.point(p + out * size, way, uv, scaled(tint, 1.0 if way.z > 0 else 0.62)) for out in outs]
            self.faces.append(tuple(corners if way.dot(along) > 0 else reversed(corners)))
        self.count += 1

    def box(self, middle, size, color, cell=PLAIN, turn=0.0):
        half = Vector(size) / 2
        matrix = Matrix.Rotation(turn, 3, "Z")
        base = [Vector(middle) + matrix @ Vector((x * half.x, y * half.y, -half.z)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.prism(base, UP * size[2], color, cell)

    def lantern(self, top):
        """Hangs from this point."""
        top = Vector(top)
        self.tube(top, top - UP * 0.10, 0.012, sides=5, color=IRON)
        self.tube(top - UP * 0.10, top - UP * 0.20, 0.03, 0.135, sides=6, color=IRON)
        self.tube(top - UP * 0.20, top - UP * 0.44, 0.095, sides=6, color=GLOW, end_color=(1.0, 0.76, 0.32))
        self.tube(top - UP * 0.44, top - UP * 0.49, 0.125, sides=6, color=IRON)

    def barrel(self, foot, size=1.0):
        foot = Vector(foot)
        for low, high, a, b in ((0, 0.26, 0.25, 0.31), (0.26, 0.54, 0.31, 0.31), (0.54, 0.80, 0.31, 0.25)):
            self.pole(foot + UP * low * size, foot + UP * high * size, a * size, b * size, sides=12, tint=WEATHERED, wrap=2.0)
        for height, wide in ((0.12, 0.293), (0.26, 0.322), (0.54, 0.322), (0.68, 0.293)):
            self.tube(foot + UP * (height - 0.025) * size, foot + UP * (height + 0.025) * size, wide * size, sides=12, color=IRON)

    def crate(self, foot, size, turn=0.0):
        foot = Vector(foot)
        self.box(foot + UP * size * 0.5, (size * 0.94, size * 0.94, size * 0.94), scaled(SAWN, 0.74), turn=turn)
        matrix = Matrix.Rotation(turn, 3, "Z")
        for x in (-1, 1):
            for y in (-1, 1):
                self.box(foot + matrix @ Vector((x, y, 0)) * size * 0.45 + UP * size * 0.5, (size * 0.13, size * 0.13, size), SAWN, turn=turn)
        for height in (0.06, 0.94):
            for k in range(4):
                way = turn + k * math.pi / 2
                out = Vector((math.cos(way), math.sin(way), 0)) * size * 0.46
                self.box(foot + out + UP * size * height, (size * 0.10, size * 0.80, size * 0.12), SAWN, turn=way)

    def sack(self, foot, size=1.0, color=BURLAP):
        foot = Vector(foot)
        low = scaled(color, 0.8)
        self.tube(foot, foot + UP * 0.20 * size, 0.20 * size, 0.25 * size, 9, low, color)
        self.tube(foot + UP * 0.20 * size, foot + UP * 0.45 * size, 0.25 * size, 0.13 * size, 9, color)
        self.tube(foot + UP * 0.45 * size, foot + UP * 0.50 * size, 0.07 * size, sides=7, color=ROPE)
        self.tube(foot + UP * 0.50 * size, foot + UP * 0.60 * size, 0.06 * size, 0.13 * size, 7, color)

    def wheel(self, middle, radius, axis=Vector((1, 0, 0))):
        middle = Vector(middle)
        up, side = UP, axis.cross(UP)
        count = 12
        rim = [middle + (up * math.cos(k / count * math.tau) + side * math.sin(k / count * math.tau)) * radius for k in range(count)]
        for k in range(count):
            a, b = rim[k - 1], rim[k]
            inward = [(middle - p).normalized() * 0.075 for p in (a, b)]
            self.prism([a - axis * 0.03, b - axis * 0.03, b + inward[1] - axis * 0.03, a + inward[0] - axis * 0.03], axis * 0.06, scaled(WEATHERED, 0.85), BARK)
        for k in range(0, count, 2):
            self.pole(middle, middle.lerp(rim[k], 0.94), 0.024, sides=5, wrap=0.3, tint=WEATHERED)
        self.pole(middle - axis * 0.08, middle + axis * 0.08, 0.075, sides=8, wrap=0.5)


def tent(p):
    """Sleeps two. Open toward the front."""
    half, long, high = 1.15, 1.35, 1.75
    # From the ridge down to the ground, hanging in a little. The hem is blue.
    line = [(0.0, high), (0.50, 0.86), (0.96, 0.26), (half, -0.06)]
    canvas = fade(CANVAS_LOW, CANVAS, 0.0, high)
    for side in (-1, 1):
        for (x1, z1), (x2, z2), color in zip(line, line[1:], (canvas, canvas, BLUE)):
            down = Vector((x2 - x1, 0, z2 - z1)).normalized()
            inward = Vector((down.z, 0, -down.x))
            p.prism([(side * x, y, z) for x, z, y in ((x1, z1, -long), (x1, z1, long), (x2, z2, long), (x2, z2, -long))], (inward.x * 0.03 * side, 0, inward.z * 0.03), color)
        # The flaps are tied open.
        p.prism([(0, -long + 0.02, high - 0.06), (side * 0.94, -long + 0.02, 0.24), (side * 0.62, -long + 0.02, -0.05)], (0, 0.025, 0), scaled(CANVAS, 0.88))
    p.prism([(0, long - 0.03, high - 0.03), (-half + 0.04, long - 0.03, -0.06), (half - 0.04, long - 0.03, -0.06)], (0, 0.03, 0), fade(CANVAS_LOW, scaled(CANVAS, 0.9), 0, high))
    for y in (-long - 0.05, long + 0.05):
        for side in (-1, 1):
            p.pole((side * 1.26, y, -0.35), (-side * 0.16, y, high + 0.24), 0.035, 0.028, sides=6, wrap=0.4, tint=WEATHERED)
        end = Vector((0, y + math.copysign(1.15, y), 0.05))
        p.tube((0, y, high), end, 0.012, sides=4)
        p.pole(end - UP * 0.3, end + Vector((0, math.copysign(0.05, y), 0.13)), 0.025, sides=5, wrap=0.3)
    p.pole((0, -long - 0.18, high + 0.01), (0, long + 0.18, high + 0.01), 0.032, sides=6, wrap=0.4, tint=WEATHERED)
    # A bed inside.
    p.prism([(-0.85, -1.0, -0.05), (0.85, -1.0, -0.05), (0.85, 1.2, -0.05), (-0.85, 1.2, -0.05)], (0, 0, 0.09), scaled(BURLAP, 0.55))
    p.prism([(0.05, -0.7, 0.04), (0.65, -0.7, 0.04), (0.65, 1.0, 0.04), (0.05, 1.0, 0.04)], (0, 0, 0.12), scaled(BLUE, 0.8))
    p.tube((-0.70, 0.7, 0.18), (-0.10, 0.7, 0.18), 0.15, sides=8, color=scaled(GOLD, 0.8))


def pavilion(p):
    """A round tent with eight sides, striped in blue and cream."""
    sides, wide, eaves, wall, high = 8, 1.62, 1.86, 1.72, 2.95
    # A side, and not a corner, is at the front.
    turn = -math.pi / 2 - math.pi / sides
    foot, top = circle(sides, wide, -0.12, turn), circle(sides, wide, wall, turn)
    edge = circle(sides, eaves, wall - 0.10, turn)
    tip = Vector((0, 0, high))
    for k in range(sides):
        n = (k + 1) % sides
        out = ((foot[k] + foot[n]) / 2).normalized()
        out.z = 0
        inward = -out.normalized() * 0.03
        striped = BLUE if k % 2 else CANVAS
        if k > 0:
            hem = [foot[k].lerp(top[k], 0.17), foot[n].lerp(top[n], 0.17)]
            p.prism([hem[0], hem[1], top[n], top[k]], inward, fade(CANVAS_LOW, CANVAS, 0, wall))
            # Reaches into the ground, for standing on a slope.
            p.prism([foot[k] - UP * 0.45, foot[n] - UP * 0.45, hem[1], hem[0]], inward, BLUE)
        else:
            # The doorway, with a curtain on both sides.
            for a, b in ((foot[k], foot[n]), (foot[n], foot[k])):
                ab = b - a
                p.prism([a, a + ab * 0.13, a + ab * 0.34 + UP * (wall + 0.12), a + UP * (wall + 0.12)], inward, fade(scaled(BLUE, 0.7), BLUE, 0, wall))
        normal = (edge[n] - edge[k]).cross(tip - edge[k]).normalized()
        p.prism([edge[k], edge[n], tip], -normal * 0.04, fade(scaled(striped, 0.86), striped, wall, high))
        # A short gold edge hangs from the roof.
        p.prism([edge[k], edge[n], edge[n] - UP * 0.20, edge[k] - UP * 0.20], inward, scaled(GOLD, 0.95 if k % 2 else 0.82), flutter=lambda q: 0.5 if q.z < wall - 0.2 else 0.0)
    p.pole((0, 0, -0.3), (0, 0, high + 0.55), 0.05, 0.035, sides=7, wrap=0.4, tint=WEATHERED)
    p.tube((0, 0, high - 0.06), (0, 0, high + 0.05), 0.12, 0.05, 8, GOLD)
    p.tube((0, 0, high + 0.55), (0, 0, high + 0.63), 0.045, 0.06, 7, GOLD)
    p.tube((0, 0, high + 0.63), (0, 0, high + 0.70), 0.06, 0.02, 7, GOLD)
    p.prism([(0.03, 0, high + 0.52), (0.03, 0, high + 0.20), (0.75, 0, high + 0.36)], (0, 0.012, 0), GOLD, flutter=lambda q: min(q.x * 2.0, 1.0))
    for k in (1, 3, 4, 5, 7):
        out = edge[k].normalized()
        end = Vector((out.x, out.y, 0)).normalized() * 2.75
        p.tube(edge[k], end + UP * 0.05, 0.012, sides=4)
        p.pole(end - UP * 0.3, end * 1.02 + UP * 0.14, 0.025, sides=5, wrap=0.3)
    # A rug and a chest inside.
    p.prism([v * 0.8 + UP * 0.10 for v in circle(8, wide, -0.12, turn)], (0, 0, 0.05), scaled(BLUE, 0.6))
    p.box((0, 0.85, 0.28), (0.8, 0.45, 0.42), SAWN)


def campfire(p):
    """A pot over a fire, with logs to sit on. The stones around it are fire_ring."""
    for k in range(6):
        angle = k * math.tau / 6 + 0.2
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(out * 0.40 + UP * 0.02, -out * 0.03 + UP * 0.34, 0.055, 0.045, sides=6, wrap=0.4, tint=(0.42, 0.36, 0.33))
    p.tube((0, 0, -0.05), (0, 0, 0.05), 0.42, 0.36, 9, SOOT, (0.55, 0.24, 0.12))
    for k in range(3):
        angle = k * math.tau / 3 + 0.5
        out = Vector((math.cos(angle), math.sin(angle), 0))
        p.pole(out * 0.88 - UP * 0.15, -out * 0.07 + UP * 1.75, 0.035, 0.028, sides=6, wrap=0.3, tint=WEATHERED)
    p.tube((0, 0, 1.60), (0, 0, 1.02), 0.012, sides=4, color=IRON)
    p.tube((0, 0, 0.66), (0, 0, 0.76), 0.15, 0.24, 10, SOOT, IRON)
    p.tube((0, 0, 0.76), (0, 0, 0.98), 0.24, 0.22, 10, IRON)
    p.tube((0, 0, 0.98), (0, 0, 1.02), 0.245, sides=10, color=scaled(IRON, 1.25))
    # The side toward the front stays open.
    for angle, long in ((0.15, 1.5), (1.75, 1.7), (3.25, 1.4)):
        out = Vector((math.cos(angle), math.sin(angle), 0))
        along = Vector((-out.y, out.x, 0)) * long / 2
        p.pole(out * 2.05 - along + UP * 0.16, out * 2.05 + along + UP * 0.16, 0.23, 0.21, sides=10, moss=0.25, tint=WEATHERED)


def bow(p, top, tall, lean, color):
    """Hangs on a rack, with its string to the back."""
    top = Vector(top)
    points = []
    for k in range(7):
        t = k / 6
        points.append(top + Vector((lean * t, -0.24 * math.sin(math.pi * t), -tall * t)))
    for k, (a, b) in enumerate(zip(points, points[1:])):
        grip = k in (2, 3)
        p.tube(a, b, 0.021 if grip else 0.016, sides=6, color=scaled(color, 0.65) if grip else color)
    p.tube(points[0], points[-1], 0.006, sides=4, color=CANVAS)


def bow_rack(p):
    for x in (-0.95, 0.95):
        for y in (-0.32, 0.32):
            p.pole((x, y, -0.35), (x, -y * 0.12, 1.62), 0.04, 0.034, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-1.12, 0, 1.52), (1.12, 0, 1.52), 0.04, sides=7, wrap=0.4, tint=WEATHERED)
    p.pole((-1.05, -0.02, 0.42), (1.05, -0.02, 0.42), 0.03, sides=6, wrap=0.4, tint=WEATHERED)
    for x, tall, color in ((-0.68, 1.30, (0.62, 0.36, 0.18)), (-0.28, 1.22, (0.80, 0.58, 0.32)), (0.14, 1.32, (0.45, 0.26, 0.15))):
        bow(p, (x, -0.10, 1.60), tall, 0.05, color)
    # A quiver on a strap.
    p.tube((0.60, -0.08, 1.54), (0.60, -0.10, 1.22), 0.014, sides=4, color=BURLAP)
    p.tube((0.56, -0.13, 0.62), (0.62, -0.11, 1.22), 0.075, 0.10, 9, (0.50, 0.29, 0.15), (0.62, 0.37, 0.19))
    p.tube((0.615, -0.11, 1.17), (0.623, -0.11, 1.25), 0.112, sides=9, color=GOLD)
    for k in range(4):
        x, y = 0.62 + math.cos(k * 1.6) * 0.05, -0.11 + math.sin(k * 1.6) * 0.05
        p.tube((x, y, 1.2), (x + 0.012, y, 1.50), 0.008, sides=4, color=SAWN)
        p.prism([(x + 0.012, y - 0.03, 1.38), (x + 0.012, y + 0.03, 1.38), (x + 0.012, y + 0.03, 1.48), (x + 0.012, y - 0.03, 1.48)], (0.006, 0, 0), BLUE if k % 2 else CANVAS)


def straw_dummy(p):
    """To practice on. Without any rings, so that nobody takes it for the target."""
    dark = scaled(STRAW, 0.74)
    p.pole((0, 0.03, -0.6), (0, 0.03, 1.72), 0.055, sides=7, wrap=0.4)
    p.pole((-0.72, 0.03, 1.33), (0.72, 0.03, 1.33), 0.035, sides=6, wrap=0.4, tint=WEATHERED)
    p.tube((0, 0, 0.52), (0, 0, 0.84), 0.33, 0.21, 10, dark, STRAW)
    p.tube((0, 0, 0.84), (0, 0, 1.22), 0.215, 0.285, 10, STRAW)
    p.tube((0, 0, 1.22), (0, 0, 1.46), 0.285, 0.13, 10, STRAW)
    p.tube((0, 0, 0.80), (0, 0, 0.88), 0.232, sides=10, color=BLUE)
    for side in (-1, 1):
        p.tube((side * 0.16, 0.02, 1.33), (side * 0.50, 0.02, 1.33), 0.095, 0.075, 8, STRAW)
        p.tube((side * 0.50, 0.02, 1.33), (side * 0.66, 0.02, 1.32), 0.06, 0.11, 8, STRAW, dark)
        p.tube((side * 0.485, 0.02, 1.33), (side * 0.525, 0.02, 1.33), 0.088, sides=8, color=ROPE)
    p.tube((0, 0, 1.47), (0, 0, 1.60), 0.10, 0.155, 9, scaled(BURLAP, 0.85), BURLAP)
    p.tube((0, 0, 1.60), (0, 0, 1.78), 0.155, 0.11, 9, BURLAP)
    p.tube((0, 0, 1.44), (0, 0, 1.49), 0.115, sides=9, color=ROPE)
    p.tube((0.0, 0, 1.70), (0.015, 0.01, 1.74), 0.33, 0.30, 12, dark, STRAW)
    p.tube((0.015, 0.01, 1.74), (0.03, 0.02, 1.92), 0.165, 0.10, 10, STRAW)


def hunting_stand(p):
    """A roofed platform on legs, with its ladder at the front. Reaches deep, for standing on a slope."""
    floor, eaves = 2.75, 4.45
    legs = [(x, y) for x in (-1, 1) for y in (-1, 1)]
    for x, y in legs:
        p.pole((x * 1.32, y * 1.32, -1.3), (x * 0.92, y * 0.92, eaves), 0.095, 0.07, sides=7, wrap=0.6, moss=0.3)
    for x in (-1, 1):
        p.pole((x * 1.16, -1.16, 0.55), (x * 0.99, 0.99, 2.45), 0.045, sides=6, wrap=0.4, tint=WEATHERED)
        p.pole((x * 1.06, -1.20, floor - 0.13), (x * 1.06, 1.20, floor - 0.13), 0.07, sides=6, wrap=0.4)
        p.pole((x * 0.94, -1.05, floor + 0.88), (x * 0.94, 1.05, floor + 0.88), 0.042, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-1.10, 1.14, 0.7), (1.0, 1.0, 2.4), 0.045, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-1.05, 0.96, floor + 0.88), (1.05, 0.96, floor + 0.88), 0.042, sides=6, wrap=0.4, tint=WEATHERED)
    for i in range(9):
        y = -1.12 + i * 0.28
        p.plank((p.rng.uniform(-0.03, 0.03), y, floor - 0.025), (0.255, 2.45, 0.05), Matrix.Rotation(math.pi / 2, 3, "Z"), scaled(WEATHERED, p.rng.uniform(0.8, 1.0)))
    # Low walls to hide behind.
    for x in (-1, 1):
        for i in range(2):
            p.plank((x * 1.0, 0.0, floor + 0.22 + i * 0.29), (0.035, 2.0, 0.25), Matrix.Identity(3), scaled(WEATHERED, p.rng.uniform(0.75, 0.95)))
    for i in range(2):
        p.plank((0.0, 1.02, floor + 0.22 + i * 0.29), (0.035, 1.95, 0.25), Matrix.Rotation(math.pi / 2, 3, "Z"), scaled(WEATHERED, p.rng.uniform(0.75, 0.95)))
    for x in (-1, 1):
        p.pole((x * 0.93, -1.15, eaves - 0.03), (x * 0.93, 1.15, eaves - 0.03), 0.055, sides=6, wrap=0.4)
        # Two layers of straw on each side of the roof.
        for low, high, up in ((0.62, 1.34, 0.0), (0.0, 0.76, 0.07)):
            a, b = (Vector((x * t, 0, eaves + 0.80 - 0.72 * t + up)) for t in (low, high))
            thick = Vector((x * 0.584, 0, 0.812)) * 0.13
            p.prism([a - Vector((0, 1.38, 0)), a + Vector((0, 1.38, 0)), b + Vector((0, 1.38, 0)), b - Vector((0, 1.38, 0))], thick, fade(scaled(STRAW, 0.66), STRAW, b.z, a.z + 0.05))
    p.tube((0, -1.42, eaves + 0.98), (0, 1.42, eaves + 0.98), 0.09, sides=7, color=scaled(STRAW, 0.86))
    for x in (-0.24, 0.24):
        p.pole((x, -2.40, -1.30), (x, -1.18, floor + 0.55), 0.04, 0.035, sides=6, wrap=0.4, tint=WEATHERED)
    for i in range(12):
        t = 0.09 + i * 0.072
        y, z = -2.40 + 1.22 * t, -1.3 + (floor + 1.85) * t
        p.pole((-0.31, y - 0.02, z), (0.31, y - 0.02, z), 0.026, sides=6, wrap=0.3, tint=WEATHERED)


def camp_supplies(p):
    p.crate((-0.45, 0.1, -0.04), 0.62, 0.12)
    p.crate((-0.40, 0.12, 0.58), 0.44, -0.35)
    p.barrel((0.32, 0.22, -0.04))
    p.sack((0.10, -0.42, -0.03), 1.0)
    p.sack((0.62, -0.36, -0.03), 0.85)
    p.tube((-1.15, -0.22, 0.13), (-1.05, 0.42, 0.13), 0.15, sides=9, color=BLUE)
    for t in (0.2, 0.8):
        a = Vector((-1.15, -0.22, 0.13)).lerp(Vector((-1.05, 0.42, 0.13)), t)
        p.tube(a - Vector((0.004, 0.025, 0)), a + Vector((0.004, 0.025, 0)), 0.16, sides=9, color=ROPE)


def chopping_block(p):
    """An axe in a block, with split wood around it."""
    p.pole((0, 0, -0.25), (0, 0, 0.48), 0.36, 0.32, sides=11, tint=WEATHERED)
    # The axe stands with its edge in the wood.
    grip, head = Vector((0.62, -0.10, 0.98)), Vector((0.02, 0.02, 0.60))
    way = (grip - head).normalized()
    p.tube(head - way * 0.05, grip, 0.022, 0.026, 6, (0.80, 0.60, 0.36))
    down = Vector((way.z, 0, -way.x)).normalized() * -1
    down = down if down.z < 0 else -down
    p.prism([head + way * 0.045, head - way * 0.045, head - way * 0.085 + down * 0.17, head + way * 0.075 + down * 0.17], (0, 0.018, 0), scaled(IRON, 1.5))
    p.prism([head + way * 0.05 - down * 0.05, head - way * 0.05 - down * 0.05, head - way * 0.05 + down * 0.05, head + way * 0.05 + down * 0.05], (0, 0.05, 0), IRON)
    for i in range(9):
        angle = i * 2.4 + 0.6
        far = 0.62 + 0.075 * i
        middle = Vector((math.cos(angle) * far, math.sin(angle) * far, 0.0))
        along = Vector((math.cos(angle * 1.7), math.sin(angle * 1.7), 0)) * 0.23
        side = Vector((-along.y, along.x, 0)).normalized()
        # A quarter of a log, with its bark up on some of them.
        p.prism([middle - along - side * 0.09 - UP * 0.02, middle - along + side * 0.09 - UP * 0.02, middle - along + side * p.rng.uniform(-0.05, 0.05) + UP * 0.13], along * 2, scaled(FRESH, p.rng.uniform(0.85, 1.0)), PLAIN if i % 3 else BARK)
    for i in range(14):
        angle, far = i * 2.4, 0.42 + 0.05 * i
        middle = Vector((math.cos(angle) * far, math.sin(angle) * far, 0.0))
        corners = [middle + Vector((math.cos(angle * 3 + t) * 0.05, math.sin(angle * 3 + t) * 0.035, 0)) for t in (0, 2.1, 4.2)]
        p.prism(corners, UP * 0.022, FRESH)


def log_stack(p):
    long = 1.7
    for y in (-0.55, 0.55):
        p.pole((-0.95, y, 0.03), (0.95, y, 0.03), 0.06, sides=6, wrap=0.5)
        for x in (-0.98, 0.98):
            p.pole((x, y, -0.45), (x * 1.03, y, 1.28), 0.045, sides=6, wrap=0.4, tint=WEATHERED)
    height = 0.225
    for row, count in enumerate((6, 5, 6, 5)):
        for i in range(count):
            x = (i - (count - 1) / 2) * 0.300
            shift = p.rng.uniform(-0.07, 0.07)
            size = p.rng.uniform(0.135, 0.150)
            p.pole((x, -long / 2 + shift, height), (x, long / 2 + shift, height), size, size * 0.96, sides=9, tint=scaled(WEATHERED, p.rng.uniform(0.82, 1.0)))
        height += 0.250


def sawhorse(p):
    for x in (-0.55, 0.55):
        for side in (-1, 1):
            p.pole((x + side * 0.02, side * 0.42, -0.12), (x + side * 0.02, -side * 0.26, 1.02), 0.042, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-0.62, 0, 0.55), (0.62, 0, 0.55), 0.035, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((-1.15, 0, 0.84), (1.10, 0, 0.86), 0.125, 0.115, sides=9)
    # A saw, halfway through.
    p.prism([(0.20, -0.62, 0.90), (0.20, 0.62, 0.90), (0.20, 0.56, 1.06), (0.20, -0.56, 1.06)], (0.008, 0, 0), scaled(IRON, 1.7))
    for side in (-1, 1):
        p.tube((0.204, side * 0.60, 0.90), (0.204, side * 0.62, 1.24), 0.022, sides=6, color=(0.62, 0.40, 0.22))
    p.pole((0.55, 0.75, 0.10), (1.35, 0.95, 0.10), 0.12, sides=9)


def cart(p):
    """Stands on its wheels and a leg. Its handles point to the front. Returns the height of its floor."""
    axle = 0.50
    for x in (-1, 1):
        p.wheel((x * 0.70, 0.18, axle), 0.52)
        p.pole((x * 0.46, 1.0, axle + 0.12), (x * 0.40, -1.65, axle + 0.24), 0.045, 0.034, sides=6, wrap=0.4, tint=WEATHERED)
        p.plank((x * 0.52, 0.18, axle + 0.44), (0.035, 1.70, 0.24), Matrix.Identity(3), scaled(WEATHERED, 0.9))
        for y in (-0.55, 0.90):
            p.box((x * 0.485, y, axle + 0.40), (0.05, 0.06, 0.44), WEATHERED, BARK)
        p.pole((x * 0.42, -0.62, -0.03), (x * 0.42, -0.60, axle + 0.18), 0.035, sides=6, wrap=0.3)
    p.pole((-0.78, 0.18, axle), (0.78, 0.18, axle), 0.04, sides=7, wrap=0.4)
    for i in range(6):
        p.plank((0, -0.55 + i * 0.29, axle + 0.24), (0.27, 1.02, 0.04), Matrix.Rotation(math.pi / 2, 3, "Z"), scaled(WEATHERED, p.rng.uniform(0.8, 1.0)))
    p.plank((0, 1.02, axle + 0.44), (0.035, 1.04, 0.24), Matrix.Rotation(math.pi / 2, 3, "Z"), scaled(WEATHERED, 0.85))
    return axle + 0.26


def handcart(p):
    """A cart with firewood on it."""
    floor = cart(p)
    for row, count in enumerate((4, 3)):
        for i in range(count):
            x = (i - (count - 1) / 2) * 0.235
            p.pole((x, -0.42 + p.rng.uniform(-0.06, 0.06), floor + 0.115 + row * 0.20), (x, 0.88 + p.rng.uniform(-0.06, 0.06), floor + 0.115 + row * 0.20), 0.108, sides=8)


def lantern_post(p):
    """The lantern hangs toward the front."""
    p.pole((0, 0, -0.7), (0, 0, 2.45), 0.085, 0.07, sides=8, wrap=0.6, moss=0.3)
    p.pole((0, 0.14, 2.24), (0, -0.62, 2.24), 0.042, sides=6, wrap=0.4, tint=WEATHERED)
    p.pole((0, -0.04, 1.84), (0, -0.42, 2.21), 0.032, sides=6, wrap=0.3, tint=WEATHERED)
    p.tube((0, 0, 2.44), (0, 0, 2.52), 0.09, 0.045, 8, GOLD)
    p.lantern((0, -0.54, 2.21))
    # A ribbon in the colors of the kingdom.
    p.tube((0, 0, 1.52), (0, 0, 1.64), 0.092, sides=8, color=BLUE)
    p.prism([(0.075, -0.03, 1.62), (0.075, 0.05, 1.62), (0.11, 0.07, 1.12), (0.11, -0.05, 1.12)], (0.01, 0, 0), BLUE, flutter=lambda q: min(max((1.6 - q.z) * 1.6, 0), 1))


def toll_box(p):
    """Travelers leave a coin here."""
    p.pole((0, 0, -0.6), (0, 0, 0.95), 0.075, 0.07, sides=8, wrap=0.5, moss=0.3)
    p.box((0, 0, 1.13), (0.46, 0.34, 0.38), SAWN)
    for side in (-1, 1):
        normal = Vector((0, side * 0.6, 0.8))
        p.prism([(-0.31, 0, 1.54), (0.31, 0, 1.54), (0.31, side * 0.27, 1.335), (-0.31, side * 0.27, 1.335)], normal * 0.035, BLUE)
    p.prism([(-0.20, -0.165, 1.31), (-0.20, 0.165, 1.31), (-0.20, 0, 1.50)], (0.40, 0, 0), scaled(SAWN, 0.85))
    p.box((0, -0.172, 1.265), (0.20, 0.012, 0.03), SOOT, PLAIN)
    p.tube((0, -0.165, 1.11), (0, -0.19, 1.11), 0.085, sides=12, color=GOLD)
    p.prism([(-0.035, -0.19, 1.075), (0.035, -0.19, 1.075), (0.05, -0.19, 1.145), (-0.05, -0.19, 1.145)], (0, -0.008, 0), scaled(GOLD, 0.7))


# What the arms of the signpost show, as outlines on a square of 2 x 2, each with its color.
WHITE, INK = (0.97, 0.95, 0.90), (0.13, 0.22, 0.42)
SYMBOLS = {
    "water": [([(x - 0.42, y - 0.12), (x, y + 0.20), (x, y + 0.48), (x - 0.42, y + 0.16)], INK) for x in (-0.38, 0.46) for y in (-0.62, 0.10)]
             + [([(x, y + 0.20), (x + 0.42, y - 0.12), (x + 0.42, y + 0.16), (x, y + 0.48)], INK) for x in (-0.38, 0.46) for y in (-0.62, 0.10)],
    "mountain": [([(-1.0, -0.8), (0.55, -0.8), (-0.22, 0.85)], INK), ([(0.62, -0.8), (1.05, -0.8), (0.55, 0.25), (0.25, -0.05)], INK), ([(-0.44, 0.36), (0.0, 0.36), (-0.22, 0.85)], WHITE)],
    "tower": [([(-0.42, -0.85), (0.42, -0.85), (0.34, 0.35), (-0.34, 0.35)], INK), ([(-0.55, 0.35), (0.55, 0.35), (0.55, 0.60), (-0.55, 0.60)], INK)]
             + [([(x - 0.13, 0.60), (x + 0.13, 0.60), (x + 0.13, 0.88), (x - 0.13, 0.88)], INK) for x in (-0.42, 0.0, 0.42)],
    "crown": [([(-0.8, -0.7), (0.8, -0.7), (0.8, -0.35), (-0.8, -0.35)], GOLD), ([(-0.8, -0.35), (-0.25, -0.35), (-0.85, 0.6)], GOLD),
              ([(-0.42, -0.35), (0.42, -0.35), (0.0, 0.85)], GOLD), ([(0.25, -0.35), (0.8, -0.35), (0.85, 0.6)], GOLD)],
}


def signpost(p):
    """Made for the crossroads: each arm points to where its path goes. Angles are from +X toward the back."""
    p.pole((0, 0, -0.8), (0, 0, 3.05), 0.10, 0.08, sides=9, wrap=0.7, moss=0.4)
    p.tube((0, 0, 3.04), (0, 0, 3.12), 0.115, 0.09, 9, GOLD)
    p.tube((0, 0, 3.12), (0, 0, 3.26), 0.09, 0.015, 9, GOLD)
    for angle, height, symbol in ((-72, 2.70, "crown"), (153, 2.32, "water"), (45, 1.94, "mountain"), (-90, 1.56, "tower")):
        way = Vector((math.cos(math.radians(angle)), math.sin(math.radians(angle)), 0))
        across = Vector((-way.y, way.x, 0))
        slant = math.radians(p.rng.uniform(-2.0, 2.0))
        lift = UP * math.cos(slant) - way * math.sin(slant)
        along = way * math.cos(slant) + UP * math.sin(slant)
        # In front of the post, so that it is nailed on and not stuck through.
        middle = UP * height + across * 0.105
        half = 0.155
        p.prism([middle - along * 0.30 - lift * half, middle + along * 0.95 - lift * half, middle + along * 1.17, middle + along * 0.95 + lift * half, middle - along * 0.30 + lift * half], across * 0.045, BLUE if symbol == "crown" else scaled(SAWN, p.rng.uniform(0.96, 1.10)))
        for side in (0, 1):
            face = middle + along * 0.55 + across * (0.045 if side else 0.0)
            for outline, color in SYMBOLS[symbol]:
                p.prism([face + along * x * 0.16 + lift * y * 0.14 for x, y in outline], across * (0.008 if side else -0.008) * (1.5 if color == WHITE else 1), color)


def milestone(rock):
    """A crown on a stone next to the road."""
    top = [(math.cos(a) * 0.24, 0.62 + math.sin(a) * 0.20) for a in (math.pi * k / 6 for k in range(7))]
    outline = [(-0.27, -0.45), (0.27, -0.45)] + top
    rock.shape([Vector((x, y, z)) for x, z in outline for y in (-0.13, 0.13)], bevel=0.03)
    # Flat pieces, so that their front is their largest side and gets all of the light.
    for outline in ([(-0.19, 0.34), (0.19, 0.34), (0.19, 0.41), (-0.19, 0.41)], [(-0.19, 0.425), (-0.05, 0.425), (-0.20, 0.62)],
                    [(-0.10, 0.425), (0.10, 0.425), (0.0, 0.68)], [(0.05, 0.425), (0.19, 0.425), (0.20, 0.62)]):
        rock.shape([Vector((x, y, z)) for x, z in outline for y in (-0.165, -0.125)], bevel=0)


def fire_ring(rock):
    for i in range(9):
        angle = i * math.tau / 9 + rock.rng.uniform(-0.08, 0.08)
        size = rock.rng.uniform(0.26, 0.36)
        rock.block((math.cos(angle) * 0.62, math.sin(angle) * 0.62, 0.06), (size, size * 0.85, size * 0.75), cuts=4, depth=(0.70, 0.88), bevel=0, turn=angle)


PROPS = {f.__name__: f for f in (tent, pavilion, campfire, bow_rack, straw_dummy, hunting_stand, camp_supplies, chopping_block, log_stack, sawhorse, handcart, lantern_post, toll_box, signpost)}
STONE = {f.__name__: f for f in (milestone, fire_ring)}


def make(things, stones, file, finish=None):
    """Builds and exports what is asked for after the --, or everything, and saves that as a Blender file.
    finish may change a thing before it is exported."""
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    OUTPUT.mkdir(exist_ok=True)
    rocks.ROCKS.update(stones)
    rocks.SMALLER_SQUARES.update({name.split("_")[0]: 0.35 for name in stones})
    for column, chosen in enumerate(arguments or [*things, *stones]):
        inward = 0
        if chosen in stones:
            thing, block_count, triangles = rocks.build(chosen)
        else:
            pieces = Props(chosen)
            things[chosen](pieces)
            thing, block_count, triangles, inward = build(chosen, pieces)
        if finish:
            finish(chosen, thing)
        rocks.export(thing, OUTPUT / f"{chosen}.glb")
        print("PROP", chosen, "BLOCKS", block_count, "TRIANGLES", triangles, "FACING INWARD", inward)
        thing.location = (column * 5, 0, 0)
    if not arguments:
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / file), compress=True)


def darken_crown(name, thing):
    """Darker around the crown of the milestone, or it doesn't show from the road."""
    if name != "milestone":
        return
    for point, color in zip(thing.data.vertices, thing.data.color_attributes["Color"].data):
        if point.co.y > -0.1249:
            color.color = (*(c * 0.72 for c in color.color[:3]), color.color[3])


if __name__ == "__main__":
    make(PROPS, STONE, "props.blend", darken_crown)
