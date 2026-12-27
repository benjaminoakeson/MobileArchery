"""Renders the texture shared by every tree to ../../textures/trees/tree_atlas.png: leaf clusters,
fronds and bark, all in one image so that all trees can use a single material.

Run: blender --background --python tree_atlas.py

Leaves are modeled for real and rendered from the front, so they shade and overlap naturally. They
are almost white; the trees tint them with vertex colors, which is how one cluster serves both a
green and an orange tree. Bark is stored in its own colors. trees.py holds the matching cell list.
"""
import math
import random
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent.parent / "textures" / "trees" / "tree_atlas.png"
SIZE = 1024
GRID = 4
SAMPLES = 96
# Clusters stay inside this part of their cell, so the smaller mipmaps don't mix cells.
SAFE = 0.455

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = random.Random(7)

verts, faces, colors = [], [], []


def add_leaf(outline, matrix, color, fold=0.25, curl=0.25):
    """outline: (x, y) points around a leaf that grows from the origin along +Y, 1 long."""
    start = len(verts)
    # A spine through the middle lets the leaf fold and bend, which is what catches the light.
    rows = [(y, -x, x) for x, y in outline]
    for y, left, right in rows:
        bend = -curl * y * y
        for x in (left, 0.0, right):
            verts.append(matrix @ Vector((x, y, bend + abs(x) * fold)))
            colors.append(color)
    for i in range(len(rows) - 1):
        a = start + i * 3
        faces.append((a, a + 1, a + 4, a + 3))
        faces.append((a + 1, a + 2, a + 5, a + 4))


def add_fan(points, matrix, color, bowl=0.15, middle=None):
    """points: (x, y) points around the origin."""
    start = len(verts)
    verts.append(matrix @ Vector((0, 0, 0)))
    colors.append(middle or color)
    for x, y in points:
        verts.append(matrix @ Vector((x, y, bowl * math.hypot(x, y))))
        colors.append(color)
    for i in range(len(points)):
        faces.append((start, start + 1 + i, start + 1 + (i + 1) % len(points)))


def add_stem(a, b, width, color):
    a, b = Vector(a), Vector(b)
    side = (b - a).cross(Vector((0, 0, 1))).normalized() * width / 2
    start = len(verts)
    verts.extend((a - side, a + side, b + side * 0.5, b - side * 0.5))
    colors.extend([color] * 4)
    faces.append((start, start + 1, start + 2, start + 3))


def tone(low=0.72, high=1.0):
    value = rng.uniform(low, high)
    warm = rng.uniform(-0.03, 0.06)
    return (value * (1 + warm), value, value * (1 - warm * 1.6), 1)


def cell_center(column, row, width=1):
    return Vector((column + width / 2, GRID - row - 0.5, 0))


def profile(width, steps, shape):
    return [(max(width * shape(i / steps), 0.002), i / steps) for i in range(steps + 1)]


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


def cluster(center, count, size, place, reach=SAFE, up=0.25, grow=1.0):
    """Scatters leaves over a round, slightly ragged clump, pointing away from its middle."""
    for i in range(count):
        # The golden angle spreads them evenly; the square root keeps the middle from crowding.
        angle = i * 2.39996 + rng.uniform(-0.3, 0.3)
        leaf = size * rng.uniform(0.75, 1.15)
        # Where the leaf starts. The first ones start behind the middle, so they cover it.
        distance = math.sqrt((i + 0.5) / count) * (reach - leaf * grow * 0.4) - leaf * grow * 0.55
        direction = Vector((math.cos(angle), math.sin(angle)))
        origin = center + Vector((direction.x * distance, direction.y * distance, (1 - distance) * 0.3 + rng.uniform(0, 0.12)))
        heading = math.atan2(direction.y + up * 0.5, direction.x) - math.pi / 2 + rng.uniform(-0.7, 0.7)
        tilt = Euler((rng.uniform(-0.5, 0.3), rng.uniform(-0.5, 0.5), 0)).to_matrix().to_4x4()
        place(Matrix.Translation(origin) @ Matrix.Rotation(heading, 4, "Z") @ tilt @ Matrix.Scale(leaf, 4), distance / reach)


def leafy(outline, low=0.72):
    # Leaves further out get more light.
    return lambda matrix, out: add_leaf(outline, matrix, tone(low + 0.12 * out, 0.88 + 0.12 * out))


def branch(center, half_length, reach, spacing, outline, leaf, angle, droop=0.0, tip=0.25):
    """A stem along +X with leaves on both sides."""
    left = center.x - half_length
    add_stem((left, center.y, 0.1), (center.x + half_length * 0.95, center.y, 0.1), 0.022, (0.62, 0.56, 0.45, 1))
    count = int(half_length * 2 / spacing)
    for i in range(count):
        t = i / (count - 1)
        fade = min(1.0, 0.45 + t * 4.0) * (1 - (1 - tip) * max(0.0, (t - 0.55) / 0.45) ** 1.5)
        for side in (-1, 1):
            turn = side * math.radians(angle * (1 - 0.6 * t) + rng.uniform(-5, 5)) - math.pi / 2
            length = leaf * fade * rng.uniform(0.9, 1.06)
            x = left + half_length * 2 * t * 0.93
            origin = Vector((x, center.y, 0.12 + 0.06 * t + rng.uniform(0, 0.02)))
            reach_x = min(length, (center.x + half_length - x) / max(math.cos(turn + math.pi / 2), 0.01))
            matrix = Matrix.Translation(origin) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Scale(min(reach_x, reach / max(abs(math.sin(turn + math.pi / 2)), 0.01)), 4)
            add_leaf(outline, matrix, tone(0.74, 1.0), fold=0.5, curl=droop)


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


def material(name, build):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    nodes, links = result.node_tree.nodes, result.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(build(nodes, links), out.inputs["Surface"])
    return result


def leaf_nodes(nodes, links):
    color = nodes.new("ShaderNodeAttribute")
    color.attribute_name = "Color"
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    links.new(color.outputs["Color"], diffuse.inputs["Color"])
    return diffuse.outputs[0]


mesh = bpy.data.meshes.new("Leaves")
mesh.from_pydata(verts, [], faces)
attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
attribute.data.foreach_set("color", [c for color in colors for c in color])
for polygon in mesh.polygons:
    polygon.use_smooth = True
mesh.materials.append(material("Leaf", leaf_nodes))
scene.collection.objects.link(bpy.data.objects.new("Leaves", mesh))


def add_plane(name, center, depth, mat, half=0.5):
    plane = bpy.data.meshes.new(name)
    plane.from_pydata([(-half, -half, 0), (half, -half, 0), (half, half, 0), (-half, half, 0)], [], [(0, 1, 2, 3)])
    uv = plane.uv_layers.new()
    uv.data.foreach_set("uv", (0, 0, 1, 0, 1, 1, 0, 1))
    plane.materials.append(mat)
    obj = bpy.data.objects.new(name, plane)
    obj.location = center + Vector((0, 0, depth))
    scene.collection.objects.link(obj)


def bark(stops, wrap, along, detail=6.0, distortion=0.6, rings=0.0, marks=None):
    """Noise on a cylinder, so the left and right edges meet without a seam."""
    def build(nodes, links):
        def math_node(operation, a, b):
            node = nodes.new("ShaderNodeMath")
            node.operation = operation
            for socket, value in zip(node.inputs, (a, b)):
                if isinstance(value, (int, float)):
                    socket.default_value = value
                else:
                    links.new(value, socket)
            return node.outputs[0]

        def cylinder(wrap_scale, along_scale):
            around = math_node("MULTIPLY", split.outputs["X"], math.tau)
            join = nodes.new("ShaderNodeCombineXYZ")
            links.new(math_node("MULTIPLY", math_node("COSINE", around, 0), wrap_scale), join.inputs["X"])
            links.new(math_node("MULTIPLY", math_node("SINE", around, 0), wrap_scale), join.inputs["Y"])
            links.new(math_node("MULTIPLY", split.outputs["Y"], along_scale), join.inputs["Z"])
            return join.outputs[0]

        def noise(vector, detail_level, warp):
            node = nodes.new("ShaderNodeTexNoise")
            links.new(vector, node.inputs["Vector"])
            node.inputs["Scale"].default_value = 1.0
            node.inputs["Detail"].default_value = detail_level
            node.inputs["Distortion"].default_value = warp
            return next(o for o in node.outputs if o.enabled and o.type == "VALUE")

        def ramp(value, ramp_stops):
            node = nodes.new("ShaderNodeValToRGB")
            elements = node.color_ramp.elements
            while len(elements) < len(ramp_stops):
                elements.new(0.5)
            for element, (position, color) in zip(elements, ramp_stops):
                element.position = position
                element.color = (*color, 1)
            links.new(value, node.inputs["Fac"])
            return node.outputs["Color"]

        coordinates = nodes.new("ShaderNodeUVMap")
        split = nodes.new("ShaderNodeSeparateXYZ")
        links.new(coordinates.outputs[0], split.inputs[0])
        value = noise(cylinder(wrap, along), detail, distortion)
        if rings:
            wobble = math_node("ADD", math_node("MULTIPLY", split.outputs["Y"], rings), math_node("MULTIPLY", value, 0.7))
            value = math_node("ADD", math_node("MULTIPLY", math_node("FRACT", wobble, 0), 0.4), math_node("MULTIPLY", value, 0.6))
        color = ramp(value, stops)
        if marks:
            mark_wrap, mark_along, low, high, mark_color = marks
            mask = ramp(noise(cylinder(mark_wrap, mark_along), 3.0, 0.3), [(low, (0, 0, 0)), (high, (1, 1, 1))])
            mix = nodes.new("ShaderNodeMixRGB")
            links.new(mask, mix.inputs[0])
            links.new(color, mix.inputs[1])
            mix.inputs[2].default_value = (*mark_color, 1)
            color = mix.outputs[0]
        emission = nodes.new("ShaderNodeEmission")
        links.new(color, emission.inputs["Color"])
        return emission.outputs[0]
    return build


# Row 3: bark. Linear colors.
BARKS = {
    "Oak": bark([(0.34, (0.035, 0.018, 0.009)), (0.5, (0.13, 0.072, 0.036)), (0.68, (0.27, 0.165, 0.09))], 3.2, 3.0),
    "Birch": bark([(0.3, (0.42, 0.38, 0.33)), (0.5, (0.72, 0.69, 0.64)), (0.7, (0.86, 0.84, 0.80))], 1.2, 5.0, marks=(0.8, 15.0, 0.57, 0.63, (0.035, 0.028, 0.024))),
    "Palm": bark([(0.2, (0.06, 0.035, 0.018)), (0.42, (0.21, 0.135, 0.075)), (0.7, (0.38, 0.27, 0.165))], 2.5, 5.0, rings=7.0),
    "Pine": bark([(0.35, (0.03, 0.014, 0.008)), (0.5, (0.135, 0.06, 0.03)), (0.66, (0.28, 0.14, 0.075))], 2.6, 4.5, distortion=1.4),
}
for i, (name, build) in enumerate(BARKS.items()):
    add_plane(f"{name}Bark", cell_center(i, 3), 0, material(f"{name}Bark", build))


def backing_nodes(nodes, _links):
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value = (0.3, 0.3, 0.28, 1)
    return diffuse.outputs[0]


add_plane("Backing", mass, -0.05, material("Backing", backing_nodes), 0.46)

world = bpy.data.worlds.new("World")
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs["Color"].default_value = (1, 1, 1, 1)
background.inputs["Strength"].default_value = 0.5
scene.world = world
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 1.35
sun.data.angle = 0.5
sun.rotation_euler = (math.radians(-38), math.radians(-12), 0)
scene.collection.objects.link(sun)

camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
camera.data.ortho_scale = GRID
camera.location = (GRID / 2, GRID / 2, 5)
scene.collection.objects.link(camera)
scene.camera = camera

scene.render.engine = "CYCLES"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = False
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = str(OUTPUT)
bpy.ops.render.render(write_still=True)
