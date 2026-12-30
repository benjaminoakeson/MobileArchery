"""Builds every bow except the Basic Bow and exports them to ../bows/. compound_bow.py builds that one.

Run: blender --background --python bows.py [-- wood_bow long_bow ... [folder for previews]]

Everything is written in Godot axes: x right, y up, -z toward the target, in meters.
The origin is where the arrow passes the grip.

For each bow it prints what its scene in scenes/bows/ has to be set to: where the string rests, the draw
length, and how far the ends of the limbs travel. Change those along with a shape here.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from bow_tools import (Profile, box, build, catmull, circle, count_triangles, export, loft, material, plate,
                       render_previews, reset, riser_grip, rod, round_corners, sector_hole, smoothstep,
                       split_limb)

STRING_RADIUS = 0.0028


# --- Cross sections --------------------------------------------------------------------------
# Points around a part from -1 to 1: across, and from the side of the target to the side of the archer.
def rounded(power, count=16):
    """1 is an ellipse, and less gets closer to a rectangle."""
    points = []
    for i in range(count):
        a = math.tau * (i + 0.5) / count
        c, s = math.cos(a), math.sin(a)
        points.append((math.copysign(abs(c) ** power, c), math.copysign(abs(s) ** power, s)))
    return points


# Flat toward the target and round toward the archer, like an English longbow.
D_SECTION = [(math.copysign(abs(math.cos(a)) ** (0.35 if math.sin(a) < 0 else 0.85), math.cos(a)),
              math.copysign(abs(math.sin(a)) ** (0.45 if math.sin(a) < 0 else 0.95), math.sin(a)))
             for a in [math.tau * (i + 0.5) / 18 for i in range(18)]]
FLAT = [(1, -0.65), (1, 0.65), (0.86, 1), (-0.86, 1), (-1, 0.65), (-1, -0.65), (-0.86, -1), (0.86, -1)]
ROUND = rounded(1.0, 8)


def layer(section, low, high):
    """The part of a cross section between two depths, for wood and glass in layers."""
    def cut(points, limit, sign):
        out = []
        for i, p in enumerate(points):
            q = points[(i + 1) % len(points)]
            p_in, q_in = (p[1] - limit) * sign >= 0, (q[1] - limit) * sign >= 0
            if p_in:
                out.append(p)
            if p_in != q_in:
                t = (limit - p[1]) / (q[1] - p[1])
                out.append((p[0] + (q[0] - p[0]) * t, limit))
        return out
    return cut(cut(section, low, 1), high, -1)


# --- Limbs of bows without cams --------------------------------------------------------------
class Limb:
    """The upper limb, bent the way a real one is. The string keeps its length, so the brace height decides
    how far the limb is bent at rest, and the draw length how far at full draw.

    Along the limb, u goes from 0 at the riser to 1 at the tip. Shape has rows of u and the angle there before
    the bow is strung, in degrees toward the archer. Bend says how much of the bending has happened up to u."""

    STEPS = 240

    def __init__(self, root, length, shape, bend, half_thick, brace, draw, nock=0.97):
        self.root, self.length, self.shape, self.bend = root, length, shape, bend
        self.half_thick, self.nock = half_thick, nock
        self.parts = []
        self.rest_points = self.drawn_points = None

        def belly(amount, u):
            point, normal = self.place(self.centers(amount), amount, u)
            return point + normal * (half_thick(u) + STRING_RADIUS * 0.6)

        def reach(amount):
            """Where the string lifts off the limb: the point closest to the archer."""
            return max(((belly(amount, u), u) for u in us), key=lambda found: found[0].z)

        us = [0.5 + (nock - 0.5) * i / 60 for i in range(61)]
        self.rest = self.solve(lambda a: reach(a)[0].z - brace)
        contact, self.contact_u = reach(self.rest)
        along = [belly(self.rest, self.contact_u + (nock - self.contact_u) * i / 40) for i in range(41)]
        string = contact.y + sum((b - a).length for a, b in zip(along, along[1:]))
        pulled = Vector((0, 0, brace + draw))
        self.drawn = self.solve(lambda a: string - (belly(a, nock) - pulled).length, self.rest)
        self.tip_rest, self.tip_drawn = contact, belly(self.drawn, nock)
        self.brace, self.draw = brace, draw

    @staticmethod
    def solve(gap, low=0.0, high=2.6):
        if gap(low) > 0 or gap(high) < 0:
            raise ValueError("This limb can't be bent that way.")
        for _ in range(40):
            middle = (low + high) / 2
            low, high = (middle, high) if gap(middle) < 0 else (low, middle)
        return (low + high) / 2

    def angle(self, amount, u):
        for (u0, a0), (u1, a1) in zip(self.shape, self.shape[1:]):
            if u <= u1 or u1 == self.shape[-1][0]:
                return math.radians(a0 + (a1 - a0) * (u - u0) / (u1 - u0)) + amount * self.bend(u)

    def centers(self, amount):
        points = [Vector((0, *self.root))]
        step = self.length / self.STEPS
        for i in range(self.STEPS):
            a = self.angle(amount, (i + 0.5) / self.STEPS)
            points.append(points[-1] + Vector((0, math.cos(a), math.sin(a))) * step)
        return points

    def place(self, centers, amount, u):
        """The middle of the limb and its direction toward the archer."""
        at = min(max(u, 0.0), 1.0) * self.STEPS
        i = min(int(at), self.STEPS - 1)
        a = self.angle(amount, u)
        return centers[i].lerp(centers[i + 1], at - i), Vector((0, -math.sin(a), math.cos(a)))

    def add(self, mat, start, end, steps, section, half_wide, half_thick=None, offset=None, side=None):
        """Sweeps a cross section along the limb. The sizes are functions of u or numbers."""
        def value(x, u):
            return 0.0 if x is None else x(u) if callable(x) else x
        half_thick = self.half_thick if half_thick is None else half_thick
        us = [start + (end - start) * i / steps for i in range(steps + 1)]
        shapes = []
        for amount in (self.rest, self.drawn):
            centers = self.centers(amount)
            rings = []
            for u in us:
                point, normal = self.place(centers, amount, u)
                rings.append([point + Vector((value(side, u) + w * value(half_wide, u), 0, 0))
                              + normal * (value(offset, u) + n * value(half_thick, u)) for w, n in section])
            shapes.append(rings)
        self.parts.append((shapes[0], [p for ring in shapes[1] for p in ring], mat))

    def add_band(self, mat, at, half_height, section, half_wide, grow, steps=2):
        """A band around the limb, a bit thicker than it."""
        half = half_height / self.length
        self.add(mat, at - half, at + half, steps, section, lambda u: half_wide(u) + grow,
                 lambda u: self.half_thick(u) + grow)

    def add_string(self, mat, wide):
        """The end of the string: a loop around the tip, and what lies on the limb at rest."""
        self.add_band(mat, self.nock, 0.0035, rounded(0.7, 10), wide, 0.0018)
        if self.nock - self.contact_u > 0.02:
            self.add(mat, self.contact_u, self.nock, 14, ROUND, STRING_RADIUS, STRING_RADIUS,
                     lambda u: self.half_thick(u) + STRING_RADIUS * 0.6)

    def build(self):
        """Makes both limbs, and empty nodes where the string leaves them."""
        for name, mirror in (("Upper", False), ("Lower", True)):
            build(name + "Limb", [(loft(rings), mat) for rings, _, mat in self.parts], mirror=mirror,
                  drawn=[p for _, drawn, _ in self.parts for p in drawn])
            tip = bpy.data.objects.new(name + "Tip", None)
            y, z = self.tip_rest.y * (-1 if mirror else 1), self.tip_rest.z
            tip.location = (0, -z, y)
            bpy.context.scene.collection.objects.link(tip)
        travel = self.tip_drawn - self.tip_rest
        report(self.brace, self.draw, travel, 0.0)


def report(brace, draw, travel, string_radius):
    print(f"SCENE nock_z={brace:.4f} draw_length={draw:.3f} travel_y={travel.y:.4f} travel_z={travel.z:.4f}"
          f" string_radius={string_radius:.4f}")


def arc(u):
    """Bends evenly along the whole limb, for long limbs."""
    return u


def stiff_tips(until):
    """Bends less and less, and not at all past this point, for recurves."""
    return lambda u: math.sin(math.pi / 2 * min(u / until, 1.0)) * until * 0.9


# --- Wooden risers ---------------------------------------------------------------------------
class Stave:
    """The middle of a bow that is carved from wood. Rows of y, front z, back z and half width, from the top
    down. Above the shelf the left side is cut away, which is where the arrow passes."""

    def __init__(self, rows, shelf=-0.008, cut_top=0.085, cut_end=0.125, cut_left=0.0065, shift=0.008):
        self.rows = catmull(rows, 8)
        self.shelf, self.cut_top, self.cut_end = shelf, cut_top, cut_end
        self.cut_left, self.shift = cut_left, shift

    def at(self, y):
        """Returns the left, right, front and back."""
        for a, b in zip(self.rows, self.rows[1:]):
            if b[0] <= y <= a[0]:
                t = (a[0] - y) / max(a[0] - b[0], 1e-9)
                front, back, half = (a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
                break
        else:
            raise ValueError(y)
        cut = smoothstep(self.shelf - 0.003, self.shelf + 0.003, y) * (
            1.0 - smoothstep(self.cut_top, self.cut_end, y))
        lean = smoothstep(self.shelf - 0.07, self.shelf, y) * (1.0 - smoothstep(self.cut_top, self.cut_end, y))
        left = -half + (self.cut_left + half) * cut
        return left, half + self.shift * lean, front, back

    def heights(self, top, bottom, spacing=0.012):
        count = max(int((top - bottom) / spacing), 2)
        ys = {round(top + (bottom - top) * i / count, 5) for i in range(count + 1)}
        # The shelf is a sharp step.
        ys |= {y for y in (round(self.shelf + 0.0015 * i, 5) for i in range(-3, 4)) if bottom < y < top}
        return sorted(ys, reverse=True)

    def ring(self, y, section, grow=0.0):
        left, right, front, back = self.at(y)
        x, z = (left + right) / 2, (front + back) / 2
        half_x, half_z = (right - left) / 2 + grow, (back - front) / 2 + grow
        return [(x + w * half_x, y, z + n * half_z) for w, n in section]

    def part(self, section, top=None, bottom=None, grow=0.0, spacing=0.012, swell=0.0):
        """Loft between two heights. Swell makes it thicker in the middle."""
        top = self.rows[0][0] if top is None else top
        bottom = self.rows[-1][0] if bottom is None else bottom
        rings = []
        for y in self.heights(top, bottom, spacing):
            t = (top - y) / (top - bottom)
            rings.append(self.ring(y, section, grow + swell * math.sin(math.pi * t)))
        return loft(rings)

    def cord(self, top, bottom, turns, radius, grow=0.0, sides=6, per_turn=14):
        """A cord or wire wound around it."""
        section = rounded(0.75, per_turn)
        path = []
        for i in range(turns * per_turn + 1):
            y = top + (bottom - top) * i / (turns * per_turn)
            path.append(Vector(self.ring(y, section, radius * 0.6 + grow)[i % per_turn]))
        return tube(path, radius, sides)


def tube(path, radius, sides=6):
    rings = []
    for i, point in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = along.cross(Vector((0, 1, 0)))
        side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
        other = along.cross(side)
        rings.append([point + (side * math.cos(math.tau * k / sides) + other * math.sin(math.tau * k / sides))
                      * radius for k in range(sides)])
    return loft(rings)


def gem(center, half, out):
    """A cut stone that sticks out in one direction."""
    out = Vector(out).normalized()
    side = out.cross(Vector((0, 1, 0))).normalized()
    up = side.cross(out)
    def ring(size, height):
        return [Vector(center) + side * math.cos(math.tau * (i + 0.5) / 8) * half[0] * size
                + up * math.sin(math.tau * (i + 0.5) / 8) * half[1] * size + out * height for i in range(8)]
    return loft([ring(1.0, -half[2] * 0.5), ring(1.0, half[2] * 0.25), ring(0.55, half[2])])


def oval(center, half, out, depth):
    """A flat oval mount behind a stone."""
    out = Vector(out).normalized()
    side = out.cross(Vector((0, 1, 0))).normalized()
    up = side.cross(out)
    rings = []
    for size, height in ((1.0, -depth), (1.0, depth * 0.5), (0.86, depth)):
        rings.append([Vector(center) + side * math.cos(math.tau * i / 20) * half[0] * size
                      + up * math.sin(math.tau * i / 20) * half[1] * size + out * height for i in range(20)])
    return loft(rings)


def string_material():
    return material("String", (0.85, 0.79, 0.64), 0.0, 0.8)


# --- Bows ------------------------------------------------------------------------------------
def wood_bow():
    """A stick of ash with the bark still on its back, tied with cord. Simple and a bit crooked."""
    wood = material("Wood", (0.36, 0.175, 0.065), 0.0, 0.7)
    bark = material("Bark", (0.075, 0.040, 0.022), 0.0, 0.95)
    cord = material("Cord", (0.50, 0.36, 0.18), 0.0, 0.9)
    stave = Stave([
        (0.120, -0.0230, 0.0030, 0.0165), (0.085, -0.0260, 0.0050, 0.0160), (0.040, -0.0285, 0.0050, 0.0165),
        (0.000, -0.0300, 0.0045, 0.0165), (-0.050, -0.0300, 0.0065, 0.0170), (-0.090, -0.0270, 0.0060, 0.0160),
        (-0.120, -0.0230, 0.0030, 0.0165),
    ])
    build("Riser", [
        (stave.part(layer(rounded(0.8), -1, -0.45), spacing=0.02), bark),
        (stave.part(layer(rounded(0.8), -0.45, 1), spacing=0.02), wood),
        (stave.cord(-0.014, -0.100, 14, 0.0032), cord),
    ])
    knots = ((0.27, 0.0035), (0.61, 0.003))

    def bump(u):
        return sum(size * math.exp(-((u - at) / 0.022) ** 2) for at, size in knots)

    def wide(u):
        return 0.0165 - 0.0075 * u ** 1.4 + bump(u)

    def crooked(u):
        return (0.009 * math.sin(u * 4.4) + 0.0025 * math.sin(u * 11.0 + 0.6)) * smoothstep(0, 0.3, u) * (
            1 - 0.8 * smoothstep(0.6, 1, u))

    limb = Limb((0.120, -0.0100), 0.545, [(0, 0), (1, 3)], arc, lambda u: 0.0130 - 0.0060 * u + bump(u) * 0.6,
                brace=0.130, draw=0.43)
    limb.add(bark, 0, 1, 34, layer(rounded(0.8), -1, -0.45), wide, side=crooked)
    limb.add(wood, 0, 1, 34, layer(rounded(0.8), -0.45, 1), wide, side=crooked)
    for at, count in ((0.10, 4), (0.90, 3)):
        for i in range(count):
            limb.add(cord, at + i * 0.0105 - 0.005, at + i * 0.0105 + 0.005, 3, rounded(0.8, 12),
                     lambda u, c=at + i * 0.0105: wide(u) + 0.0032 - 0.0024 * (abs(u - c) / 0.005) ** 2,
                     lambda u, c=at + i * 0.0105: limb.half_thick(u) + 0.0032 - 0.0024 * (abs(u - c) / 0.005) ** 2,
                     side=crooked)
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.35


def recurve_bow():
    """A classic one-piece recurve: a sculpted riser of two woods, and pale limbs with dark tips."""
    walnut = material("Walnut", (0.155, 0.055, 0.022), 0.0, 0.38)
    maple = material("Maple", (0.62, 0.36, 0.14), 0.0, 0.4)
    glass = material("Glass", (0.70, 0.55, 0.33), 0.0, 0.3)
    tips = material("Tips", (0.045, 0.018, 0.010), 0.0, 0.35)
    stave = Stave([
        (0.235, -0.0290, -0.0150, 0.0205), (0.195, -0.0430, -0.0120, 0.0205), (0.140, -0.0570, 0.0060, 0.0215),
        (0.080, -0.0540, 0.0140, 0.0220), (0.030, -0.0430, 0.0100, 0.0200), (-0.010, -0.0340, 0.0010, 0.0180),
        (-0.035, -0.0320, 0.0000, 0.0165), (-0.075, -0.0330, 0.0110, 0.0190), (-0.115, -0.0460, 0.0130, 0.0200),
        (-0.155, -0.0560, 0.0020, 0.0205), (-0.195, -0.0430, -0.0120, 0.0205), (-0.235, -0.0290, -0.0150, 0.0205),
    ], cut_top=0.105, cut_end=0.165, shift=0.010)
    wood = rounded(0.62, 20)
    build("Riser", [
        (stave.part(layer(wood, -1, -0.42)), walnut), (stave.part(layer(wood, -0.42, -0.26)), maple),
        (stave.part(layer(wood, -0.26, 0.10)), walnut), (stave.part(layer(wood, 0.10, 0.26)), maple),
        (stave.part(layer(wood, 0.26, 1)), walnut),
    ])

    def wide(u):
        return 0.0205 - 0.0115 * smoothstep(0.30, 1.0, u)

    limb = Limb((0.225, -0.0220), 0.500, [(0, 3), (0.50, -3), (0.74, -16), (1, -62)], stiff_tips(0.80),
                lambda u: 0.0068 - 0.0026 * smoothstep(0, 0.7, u), brace=0.150, draw=0.48, nock=0.955)
    limb.add(glass, 0, 0.93, 28, layer(FLAT, -1, -0.3), wide)
    limb.add(walnut, 0, 0.93, 28, layer(FLAT, -0.3, 0.3), wide)
    limb.add(glass, 0, 0.93, 28, layer(FLAT, 0.3, 1), wide)
    limb.add(tips, 0.90, 1.0, 8, rounded(0.6, 10), lambda u: wide(u) + 0.0008 - 0.004 * smoothstep(0.98, 1, u),
             lambda u: limb.half_thick(u) + 0.0022 - 0.002 * smoothstep(0.98, 1, u))
    # Covers the seam with the riser.
    limb.add_band(tips, 0.022, 0.0065, FLAT, wide, 0.0022)
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.45


def long_bow():
    """An English longbow of yew: pale sapwood in front, orange heartwood behind, tips of horn."""
    heart = material("Heartwood", (0.46, 0.165, 0.040), 0.0, 0.42)
    sap = material("Sapwood", (0.78, 0.56, 0.28), 0.0, 0.45)
    horn = material("Horn", (0.050, 0.036, 0.028), 0.0, 0.28)
    leather = material("Leather", (0.115, 0.040, 0.018), 0.0, 0.75)
    pearl = material("Pearl", (0.80, 0.78, 0.72), 0.1, 0.25)
    stave = Stave([
        (0.120, -0.0240, 0.0060, 0.0165), (0.060, -0.0260, 0.0080, 0.0170), (0.000, -0.0275, 0.0085, 0.0170),
        (-0.060, -0.0265, 0.0085, 0.0170), (-0.120, -0.0240, 0.0060, 0.0165),
    ], cut_top=0.035, cut_end=0.090)
    build("Riser", [
        (stave.part(layer(D_SECTION, -1, -0.42)), sap), (stave.part(layer(D_SECTION, -0.42, 1)), heart),
        (stave.part(rounded(0.85, 18), -0.012, -0.116, 0.0024, 0.013, 0.0012), leather),
        (stave.cord(-0.0125, -0.0165, 2, 0.0016, 0.0024), horn),
        (stave.cord(-0.1115, -0.1155, 2, 0.0016, 0.0024), horn),
        (box((0.0068, 0.016, -0.009), (0.0011, 0.013, 0.0065), bevel=0.0008), pearl),
    ])

    def wide(u):
        return 0.0165 - 0.0085 * u ** 1.25

    limb = Limb((0.120, -0.0090), 0.715, [(0, 0), (1, 0)], arc, lambda u: 0.0150 - 0.0075 * u ** 1.1,
                brace=0.125, draw=0.55, nock=0.972)
    limb.add(sap, 0, 0.95, 30, layer(D_SECTION, -1, -0.42), wide)
    limb.add(heart, 0, 0.95, 30, layer(D_SECTION, -0.42, 1), wide)
    # Horn, with a small hook toward the target.
    limb.add(horn, 0.935, 1.0, 9, rounded(0.9, 12), lambda u: (wide(u) + 0.0020) * (1 - 0.62 * smoothstep(0.96, 1, u)),
             lambda u: (limb.half_thick(u) + 0.0020) * (1 - 0.55 * smoothstep(0.96, 1, u)),
             lambda u: -0.013 * smoothstep(0.965, 1.0, u))
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.75


def hunters_bow():
    """A short, tough recurve for the woods: limbs in camouflage, laced leather and tips of antler."""
    wood = material("DarkWood", (0.070, 0.034, 0.018), 0.0, 0.6)
    olive = material("Olive", (0.115, 0.135, 0.040), 0.0, 0.6)
    moss = material("Moss", (0.030, 0.042, 0.016), 0.0, 0.65)
    sand = material("Sand", (0.300, 0.225, 0.100), 0.0, 0.65)
    leather = material("Leather", (0.270, 0.105, 0.034), 0.0, 0.75)
    antler = material("Antler", (0.660, 0.540, 0.360), 0.0, 0.5)
    stave = Stave([
        (0.185, -0.0300, -0.0120, 0.0220), (0.150, -0.0440, -0.0060, 0.0220), (0.100, -0.0540, 0.0100, 0.0220),
        (0.045, -0.0480, 0.0120, 0.0210), (0.000, -0.0370, 0.0050, 0.0190), (-0.035, -0.0330, 0.0020, 0.0180),
        (-0.075, -0.0360, 0.0120, 0.0195), (-0.110, -0.0500, 0.0110, 0.0205), (-0.150, -0.0440, -0.0060, 0.0220),
        (-0.185, -0.0300, -0.0120, 0.0220),
    ], cut_top=0.075, cut_end=0.125, shift=0.010)
    build("Riser", [
        (stave.part(rounded(0.65, 18)), wood),
        (stave.part(rounded(0.7, 18), -0.013, -0.092, 0.0022, 0.012, 0.0010), leather),
        (stave.cord(-0.016, -0.090, 6, 0.0017, 0.0026), sand),
        (stave.cord(0.170, 0.154, 4, 0.0022), leather),
        (stave.cord(-0.154, -0.170, 4, 0.0022), leather),
    ])

    def wide(u):
        return 0.0220 - 0.0110 * smoothstep(0.35, 1.0, u)

    limb = Limb((0.178, -0.0210), 0.420, [(0, 5), (0.48, 0), (0.72, -14), (1, -66)], stiff_tips(0.78),
                lambda u: 0.0082 - 0.0030 * smoothstep(0, 0.7, u), brace=0.145, draw=0.38, nock=0.945)
    colors = [olive, moss, olive, sand, olive, moss, sand, olive, moss, olive, moss]
    ends = [0, 0.09, 0.16, 0.27, 0.32, 0.43, 0.52, 0.565, 0.68, 0.75, 0.84, 0.92]
    for mat, start, end in zip(colors, ends, ends[1:]):
        limb.add(mat, start, end, max(round((end - start) * 34), 1), FLAT, wide)
    limb.add(antler, 0.885, 1.0, 9, rounded(0.85, 10), lambda u: (wide(u) + 0.001) * (1 - 0.55 * smoothstep(0.95, 1, u)),
             lambda u: (limb.half_thick(u) + 0.0030) * (1 - 0.45 * smoothstep(0.95, 1, u)))
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.2


def modern_riser(profile, window, holes, metal, half_width=0.0135, spacing=0.010):
    top, bottom = profile.edges[0][0], profile.edges[-1][0]
    cuts = [bottom + spacing * i for i in range(1, int((top - bottom) / spacing))]
    return plate([profile.outline()] + holes, 0.0, half_width, 0.0025, bend=window, cuts=cuts), metal


def competition_bow():
    """An Olympic recurve: a milled blue riser, white limbs, long stabilizers and a sight."""
    blue = material("Riser", (0.010, 0.120, 0.520), 0.55, 0.32)
    white = material("Limb", (0.800, 0.820, 0.850), 0.0, 0.28)
    carbon = material("Carbon", (0.020, 0.021, 0.024), 0.1, 0.45)
    silver = material("Silver", (0.560, 0.580, 0.610), 0.75, 0.3)
    red = material("Red", (0.620, 0.030, 0.022), 0.0, 0.35)
    profile = Profile([
        (0.292, -0.066, -0.046), (0.255, -0.080, -0.034), (0.200, -0.086, -0.022), (0.140, -0.071, -0.002),
        (0.080, -0.056, 0.011), (0.028, -0.046, 0.008), (-0.015, -0.036, 0.003), (-0.050, -0.027, 0.009),
        (-0.095, -0.028, 0.011), (-0.140, -0.050, 0.008), (-0.195, -0.080, -0.010), (-0.250, -0.082, -0.032),
        (-0.292, -0.066, -0.046),
    ])

    def window(y):
        return 0.031 * smoothstep(-0.050, -0.014, y) * (1.0 - smoothstep(0.170, 0.250, y))

    holes = [
        profile.hole(0.248, 0.240, 0.212, 0.196), profile.hole(0.196, 0.178, 0.156, 0.140),
        profile.hole(0.140, 0.122, 0.094, 0.088), profile.hole(0.080, 0.074, 0.050, 0.030),
        profile.hole(-0.172, -0.156, -0.206, -0.192), profile.hole(-0.218, -0.206, -0.250, -0.240),
    ]
    parts = [modern_riser(profile, window, holes, blue), (riser_grip(profile, window, -0.028, 0.104), carbon)]
    for side in (1, -1):
        parts.append((box((0, 0.288 * side, -0.050), (0.0225, 0.022, 0.0095), (0, 1, 0.12 * side), 0.004), blue))
        parts.append((rod((0, 0.283 * side, -0.066), (0, 0.283 * side, -0.036), 0.0075, 14, 0.002), silver))
    hub = Vector((0, -0.165, -0.082))
    parts += [
        # Stabilizers: a long one toward the target, and two short ones back past the archer's hand.
        (rod(hub + Vector((0, 0, 0.014)), hub + Vector((0, 0, -0.030)), 0.0115, 16, 0.002), silver),
        (rod(hub + Vector((0, 0, -0.028)), hub + Vector((0, 0, -0.460)), 0.0050, 10), carbon),
        (rod(hub + Vector((0, 0, -0.455)), hub + Vector((0, 0, -0.515)), 0.0110, 14, 0.003), silver),
        (rod(hub + Vector((0, 0, -0.300)), hub + Vector((0, 0, -0.330)), 0.0072, 12, 0.002), red),
        # Sight
        (rod((0.044, 0.105, -0.020), (0.044, 0.105, -0.150), 0.0038, 8), carbon),
        (box((0.044, 0.105, -0.152), (0.0045, 0.036, 0.0045), bevel=0.0015), silver),
        (box((0.040, 0.105, -0.026), (0.010, 0.010, 0.010), bevel=0.002), carbon),
        (rod((0.042, 0.118, -0.152), (0.020, 0.118, -0.152), 0.0017, 6), silver),
        (tube([Vector((0.0125 + 0.0075 * math.cos(math.tau * i / 14), 0.118 + 0.0075 * math.sin(math.tau * i / 14),
                       -0.152)) for i in range(15)], 0.0016, 6), red),
        # Arrow rest
        (box((0.022, -0.010, -0.014), (0.010, 0.0040, 0.006), bevel=0.0015), carbon),
        (box((0.004, -0.0095, -0.014), (0.012, 0.0020, 0.0035), bevel=0.001), silver),
    ]
    for side in (1, -1):
        end = hub + Vector((0.105 * side, -0.050, 0.225))
        start = hub + Vector((0, 0, -0.016))
        along = (end - start).normalized()
        parts.append((rod(start, end, 0.0045, 10), carbon))
        parts.append((rod(end - along * 0.004, end + along * 0.042, 0.0105, 14, 0.003), silver))
    build("Riser", parts)

    def wide(u):
        return 0.0205 - 0.0120 * smoothstep(0.25, 1.0, u)

    limb = Limb((0.278, -0.0590), 0.455, [(0, 9), (0.50, 0), (0.75, -16), (1, -64)], stiff_tips(0.80),
                lambda u: 0.0052 - 0.0016 * smoothstep(0, 0.7, u), brace=0.145, draw=0.53, nock=0.955)
    limb.add(white, 0, 1.0, 32, layer(FLAT, -1, -0.35), wide)
    limb.add(carbon, 0, 1.0, 32, layer(FLAT, -0.35, 0.35), wide)
    limb.add(white, 0, 1.0, 32, layer(FLAT, 0.35, 1), wide)
    for at, half, mat in ((0.245, 0.030, blue), (0.335, 0.006, red), (0.365, 0.006, blue)):
        limb.add_band(mat, at, half, FLAT, wide, 0.0006, 3)
    limb.add(blue, 0.90, 1.004, 5, FLAT, lambda u: wide(u) + 0.0010, lambda u: limb.half_thick(u) + 0.0014)
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.55


def compound_bow():
    """A heavier compound than the Basic Bow: a long carbon riser, flat limbs and big orange cams."""
    carbon = material("Riser", (0.030, 0.032, 0.037), 0.35, 0.4)
    dark = material("Limb", (0.060, 0.064, 0.072), 0.1, 0.35)
    orange = material("Orange", (0.800, 0.170, 0.010), 0.25, 0.32)
    metal = material("Cam", (0.200, 0.210, 0.225), 0.75, 0.32)
    rubber = material("Rubber", (0.014, 0.014, 0.016), 0.0, 0.75)
    profile = Profile([
        (0.300, -0.092, -0.070), (0.270, -0.108, -0.056), (0.220, -0.104, -0.032), (0.160, -0.084, -0.008),
        (0.095, -0.064, 0.008), (0.030, -0.049, 0.008), (-0.015, -0.036, 0.004), (-0.050, -0.026, 0.010),
        (-0.095, -0.025, 0.012), (-0.140, -0.044, 0.010), (-0.200, -0.084, -0.010), (-0.265, -0.108, -0.052),
        (-0.300, -0.092, -0.070),
    ])

    def window(y):
        return 0.031 * smoothstep(-0.050, -0.016, y) * (1.0 - smoothstep(0.190, 0.285, y))

    holes = [
        profile.hole(0.268, 0.252, 0.236, 0.214), profile.hole(0.222, 0.198, 0.186, 0.160),
        profile.hole(0.170, 0.144, 0.128, 0.106), profile.hole(0.112, 0.092, 0.070, 0.054),
        profile.hole(0.054, 0.040, 0.012, 0.010), profile.hole(-0.166, -0.154, -0.206, -0.190),
        profile.hole(-0.220, -0.204, -0.262, -0.244),
    ]
    root, direction = Vector((0, 0.296, -0.084)), Vector((0, 0.66, 0.75)).normalized()
    axle_rest, axle_drawn, cam_radius = Vector((0, 0.468, 0.089)), Vector((0, 0.412, 0.133)), 0.066
    parts = [modern_riser(profile, window, holes, carbon), (riser_grip(profile, window, -0.030, 0.108), rubber)]
    for side in (1, -1):
        flip = Matrix.Diagonal((1, side, 1))
        along = flip @ direction
        out = Vector((0, along.z, -along.y)) * side
        base = flip @ root
        parts.append((box(base + along * 0.012, (0.031, 0.036, 0.0145), along, 0.005), carbon))
        parts.append((box(base + along * 0.012 + out * 0.013, (0.019, 0.022, 0.0035), along, 0.002), orange))
        bolt = base - along * 0.010
        parts.append((rod(bolt - out * 0.018, bolt + out * 0.020, 0.0085, 16, 0.002), metal))
    parts += [
        (rod((0, -0.190, -0.074), (0, -0.190, -0.108), 0.0115, 16, 0.002), orange),
        (rod((0, -0.190, -0.106), (0, -0.190, -0.300), 0.0062, 12), rubber),
        (rod((0, -0.190, -0.296), (0, -0.190, -0.360), 0.0150, 16, 0.004), rubber),
        (rod((0, -0.190, -0.322), (0, -0.190, -0.334), 0.0158, 16, 0.001), orange),
        (rod((0.050, 0.050, -0.030), (0.050, 0.050, 0.112), 0.0042, 10), metal),
        (box((0.044, 0.050, -0.024), (0.011, 0.009, 0.010)), carbon),
        (box((0.050, 0.050, 0.090), (0.0085, 0.0085, 0.012)), rubber),
        (box((0.022, -0.012, -0.014), (0.010, 0.0045, 0.007), bevel=0.0015), rubber),
        (box((0.003, -0.0100, -0.014), (0.012, 0.0022, 0.004), bevel=0.001), metal),
    ]
    build("Riser", parts)
    for name, mirror in (("UpperLimb", False), ("LowerLimb", True)):
        rest = [loft(rings) for rings in split_limb(root, direction, axle_rest)]
        drawn = [p for rings in split_limb(root, direction, axle_drawn) for ring in rings for p in ring]
        build(name, [(bm, dark) for bm in rest], mirror=mirror, drawn=drawn)
    for name, mirror in (("UpperCam", False), ("LowerCam", True)):
        wheel = plate([circle((0, 0), cam_radius, 44)] + [
            sector_hole(start, start + 52, 0.024, 0.053) for start in (0, 72, 144, 216, 288)], 0.0, 0.0065, 0.0014)
        lobe = round_corners([(-0.036, -0.014), (-0.028, 0.017), (0.005, 0.023),
                              (0.036, 0.007), (0.032, -0.014), (0.0, -0.025)])
        build(name, [
            (wheel, orange), (plate([lobe], 0.0085, 0.0025, 0.0008), metal),
            (rod((-0.031, 0, 0), (0.031, 0, 0), 0.0056, 14, 0.001), metal),
        ], origin=axle_rest, mirror=mirror)
    radius = cam_radius + 0.001
    report(axle_rest.z + radius, 0.45, axle_drawn - axle_rest, radius)
    return 1.05


def shadow_recurve():
    """A black recurve with hard edges, blades for tips and a violet line that glows a little."""
    black = material("Riser", (0.012, 0.012, 0.015), 0.4, 0.42)
    matte = material("Limb", (0.022, 0.021, 0.028), 0.0, 0.55)
    violet = material("Violet", (0.240, 0.030, 0.620), 0.0, 0.35)
    shader = next(n for n in violet.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Emission Color"].default_value = (0.300, 0.050, 0.900, 1)
    shader.inputs["Emission Strength"].default_value = 0.8
    wrap = material("Wrap", (0.040, 0.030, 0.055), 0.0, 0.8)
    # Straight lines between the rows, for hard edges.
    profile = Profile([
        (0.250, -0.050, -0.030), (0.215, -0.092, -0.034), (0.176, -0.066, -0.022), (0.110, -0.074, 0.006),
        (0.062, -0.052, 0.016), (0.018, -0.044, 0.006), (-0.018, -0.034, 0.002), (-0.060, -0.030, 0.012),
        (-0.105, -0.036, 0.016), (-0.140, -0.072, -0.006), (-0.176, -0.064, -0.022), (-0.215, -0.092, -0.034),
        (-0.250, -0.050, -0.030),
    ], 1)

    def window(y):
        return 0.030 * smoothstep(-0.050, -0.014, y) * (1.0 - smoothstep(0.120, 0.200, y))

    def slash(points):
        return round_corners(points, 1)

    holes = [
        slash([(-0.058, 0.158), (-0.030, 0.146), (-0.014, 0.112), (-0.050, 0.120)]),
        slash([(-0.052, 0.104), (-0.010, 0.094), (-0.002, 0.062), (-0.038, 0.066)]),
        slash([(-0.052, -0.146), (-0.030, -0.140), (-0.022, -0.170), (-0.050, -0.172)]),
    ]
    parts = [modern_riser(profile, window, holes, black, 0.0145), (riser_grip(profile, window, -0.026, 0.092), wrap)]
    for side in (1, -1):
        parts.append((box((0, 0.236 * side, -0.040), (0.0220, 0.024, 0.0100), (0, 1, 0.05 * side), 0.0025), black))
        # Slivers of light along both sides of the riser.
        line = [(-0.078, 0.206), (-0.044, 0.186), (-0.040, 0.176), (-0.052, 0.180)]
        parts.append((plate([[(z, y * side) for z, y in line]], 0.0, 0.0155, 0.0006), violet))
        parts.append((rod((0, 0.232 * side, -0.056), (0, 0.232 * side, -0.026), 0.0070, 6), violet))
    build("Riser", parts)

    def wide(u):
        return 0.0210 - 0.0115 * smoothstep(0.25, 0.95, u)

    limb = Limb((0.232, -0.0400), 0.480, [(0, 7), (0.48, 0), (0.72, -16), (1, -78)], stiff_tips(0.76),
                lambda u: 0.0066 - 0.0020 * smoothstep(0, 0.7, u), brace=0.145, draw=0.46, nock=0.925)
    limb.add(matte, 0, 0.93, 28, layer(FLAT, -1, -0.28), wide)
    limb.add(violet, 0, 0.93, 28, layer(FLAT, -0.28, 0.28), lambda u: wide(u) + 0.0004)
    limb.add(matte, 0, 0.93, 28, layer(FLAT, 0.28, 1), wide)
    # A blade that ends in a point.
    blade = [(1, 0), (0, 1), (-1, 0), (0, -1)]
    limb.add(black, 0.84, 1.0, 10, blade, lambda u: 0.0130 * (1 - 0.94 * smoothstep(0.93, 1, u)),
             lambda u: 0.0045 + 0.0120 * smoothstep(0.84, 0.92, u) * (1 - 1.35 * smoothstep(0.92, 1, u)),
             lambda u: -0.0060 * smoothstep(0.84, 0.92, u))
    for at in (0.13, 0.17, 0.21):
        limb.add_band(violet, at, 0.0028, FLAT, wide, 0.0006, 1)
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.45


def royal_longbow():
    """A longbow for a king: dark red wood backed with ivory, gold fittings, a blue grip and sapphires."""
    wood = material("Mahogany", (0.135, 0.026, 0.016), 0.0, 0.3)
    ivory = material("Ivory", (0.760, 0.680, 0.520), 0.0, 0.35)
    gold = material("Gold", (0.830, 0.500, 0.130), 0.85, 0.3)
    leather = material("Leather", (0.012, 0.040, 0.230), 0.0, 0.6)
    sapphire = material("Sapphire", (0.010, 0.090, 0.700), 0.15, 0.08)
    stave = Stave([
        (0.165, -0.0250, 0.0050, 0.0170), (0.120, -0.0290, 0.0100, 0.0185), (0.070, -0.0300, 0.0120, 0.0190),
        (0.020, -0.0290, 0.0090, 0.0180), (-0.020, -0.0275, 0.0060, 0.0170), (-0.065, -0.0285, 0.0100, 0.0180),
        (-0.110, -0.0290, 0.0110, 0.0185), (-0.165, -0.0250, 0.0050, 0.0170),
    ], cut_top=0.045, cut_end=0.095)
    # Seen from the side, as z and y. The large leaf points toward the target, the small one to the archer.
    leaf = [(-0.014, 0.090), (-0.038, 0.106), (-0.054, 0.138), (-0.053, 0.178), (-0.064, 0.214), (-0.094, 0.252),
            (-0.058, 0.240), (-0.038, 0.212), (-0.026, 0.178), (-0.010, 0.140)]
    small_leaf = [(-0.004, 0.098), (0.018, 0.116), (0.027, 0.144), (0.028, 0.172), (0.050, 0.206), (0.018, 0.186),
                  (0.004, 0.160), (-0.006, 0.130)]

    def splay(side):
        """The leaves come in pairs that open up sideways."""
        return lambda y: side * (0.008 + 0.034 * max((abs(y) - 0.100) / 0.150, 0.0) ** 1.4)

    parts = [
        (stave.part(layer(D_SECTION, -1, -0.45)), ivory), (stave.part(layer(D_SECTION, -0.45, 1)), wood),
        (stave.part(rounded(0.85, 18), -0.014, -0.106, 0.0022, 0.013, 0.0014), leather),
        (stave.cord(-0.020, -0.100, 6, 0.0011, 0.0036), gold),
        (stave.part(rounded(0.85, 18), -0.0105, -0.0165, 0.0040, 0.003), gold),
        (stave.part(rounded(0.85, 18), -0.1035, -0.1100, 0.0040, 0.003), gold),
        (oval((0.0170, 0.066, 0.0125), (0.0100, 0.0180), (0, 0, 1), 0.0022), gold),
        (gem((0.0170, 0.066, 0.0135), (0.0076, 0.0148, 0.0070), (0, 0, 1)), sapphire),
        (oval((0.0, -0.134, -0.0275), (0.0100, 0.0150), (0, 0, -1), 0.0022), gold),
        (gem((0.0, -0.134, -0.0285), (0.0075, 0.0120, 0.0060), (0, 0, -1)), sapphire),
        (oval((0.0, 0.134, -0.0275), (0.0100, 0.0150), (0, 0, -1), 0.0022), gold),
        (gem((0.0, 0.134, -0.0285), (0.0075, 0.0120, 0.0060), (0, 0, -1)), sapphire),
    ]
    for outline in (leaf, small_leaf):
        for end in (1, -1):
            for side in (1, -1):
                shape = round_corners([(z, y * end) for z, y in outline], 2)
                parts.append((plate([shape], 0.0, 0.0030, 0.0012, splay(side),
                                    [end * (0.100 + 0.012 * i) for i in range(13)]), gold))
    build("Riser", parts)

    def wide(u):
        return 0.0185 - 0.0085 * u ** 1.25

    limb = Limb((0.165, -0.0100), 0.720, [(0, 0), (0.86, 0), (0.92, -40), (1, -190)], arc,
                lambda u: 0.0150 - 0.0075 * u ** 1.1, brace=0.125, draw=0.56, nock=0.880)
    limb.add(ivory, 0, 0.87, 30, layer(D_SECTION, -1, -0.45), wide)
    limb.add(wood, 0, 0.87, 30, layer(D_SECTION, -0.45, 1), wide)
    band = rounded(0.75, 14)
    for at, half in ((0.012, 0.0075), (0.335, 0.0060), (0.640, 0.0050)):
        limb.add_band(gold, at, half, band, wide, 0.0024)
    for at in (0.040, 0.310, 0.360, 0.619, 0.661):
        limb.add_band(gold, at, 0.0018, band, wide, 0.0016)
    # A golden tip that curls away from the archer, down toward the target, and ends in a bud.
    limb.add(gold, 0.835, 1.0, 26, rounded(0.9, 12),
             lambda u: (wide(u) + 0.0020) * (1 - 0.55 * smoothstep(0.88, 0.97, u)) + 0.0045 * bud(u),
             lambda u: (limb.half_thick(u) + 0.0020) * (1 - 0.55 * smoothstep(0.88, 0.97, u)) + 0.0045 * bud(u))
    limb.add_string(string_material(), wide)
    limb.build()
    return 1.8


def bud(u):
    return math.sqrt(max(1.0 - ((u - 0.988) / 0.0125) ** 2, 0.0))


BOWS = {
    "wood_bow": wood_bow, "recurve_bow": recurve_bow, "long_bow": long_bow, "hunters_bow": hunters_bow,
    "competition_bow": competition_bow, "compound_bow": compound_bow, "shadow_recurve": shadow_recurve,
    "royal_longbow": royal_longbow,
}


def main():
    chosen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [name for name in chosen if name in BOWS] or list(BOWS)
    folders = [Path(name) for name in chosen if name not in BOWS]
    (HERE.parent / "bows").mkdir(exist_ok=True)
    for name in names:
        print("BOW", name)
        reset()
        size = BOWS[name]()
        count_triangles()
        export(HERE.parent / "bows" / f"{name}.glb")
        if folders:
            render_previews(folders[0] / f"{name}.png", size)


main()
