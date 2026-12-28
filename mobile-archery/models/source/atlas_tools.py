"""What tree_atlas.py and plant_atlas.py share: modeling leaves, and rendering them into one texture.

An atlas is a grid of square cells, counted from the top left. Leaves are modeled for real and
rendered from the front, so they shade and overlap naturally. Call start() first and render() last.
"""
import math
import random

import bpy
from mathutils import Euler, Matrix, Vector

SAMPLES = 96
# How bright the light and dark squares of wood are. Further apart than on the ground, since the grain
# hides them.
LIGHT = 1.28
DARK = 0.55
# Clusters stay inside this part of their cell, so the smaller mipmaps don't mix cells.
SAFE = 0.455

scene = None
rng = random.Random(7)
grid = Vector((4, 4))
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


def start(columns, rows):
    global scene
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    grid.xy = columns, rows


def cell_center(column, row, width=1):
    return Vector((column + width / 2, grid.y - row - 0.5, 0))


def profile(width, steps, shape):
    return [(max(width * shape(i / steps), 0.002), i / steps) for i in range(steps + 1)]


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


def add_plane(name, center, depth, mat, half=0.5):
    plane = bpy.data.meshes.new(name)
    plane.from_pydata([(-half, -half, 0), (half, -half, 0), (half, half, 0), (-half, half, 0)], [], [(0, 1, 2, 3)])
    uv = plane.uv_layers.new()
    uv.data.foreach_set("uv", (0, 0, 1, 0, 1, 1, 0, 1))
    plane.materials.append(mat)
    obj = bpy.data.objects.new(name, plane)
    obj.location = center + Vector((0, 0, depth))
    scene.collection.objects.link(obj)


def checker(nodes, links, split):
    """The brightness of two by two squares. split holds the UV. Top left and bottom right are light."""
    halves = []
    for axis in ("X", "Y"):
        half = nodes.new("ShaderNodeMath")
        half.operation = "GREATER_THAN"
        links.new(split.outputs[axis], half.inputs[0])
        half.inputs[1].default_value = 0.5
        halves.append(half.outputs[0])
    light = nodes.new("ShaderNodeMath")
    light.operation = "COMPARE"
    links.new(halves[0], light.inputs[0])
    links.new(halves[1], light.inputs[1])
    light.inputs[2].default_value = 0.5
    tone_range = nodes.new("ShaderNodeMapRange")
    links.new(light.outputs[0], tone_range.inputs["Value"])
    tone_range.inputs["To Min"].default_value = LIGHT
    tone_range.inputs["To Max"].default_value = DARK
    return tone_range.outputs[0]


def bark(stops, wrap, along, detail=6.0, distortion=0.6, rings=0.0, marks=None):
    """Noise on a cylinder, so the left and right edges meet without a seam. Has the same checker of two
    by two squares as the ground textures."""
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
        links.new(checker(nodes, links, split), emission.inputs["Strength"])
        return emission.outputs[0]
    return build


def backing_nodes(nodes, _links):
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value = (0.3, 0.3, 0.28, 1)
    return diffuse.outputs[0]


def finish_leaves():
    """Makes one mesh of all leaves added so far."""
    mesh = bpy.data.meshes.new("Leaves")
    mesh.from_pydata(verts, [], faces)
    attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    attribute.data.foreach_set("color", [c for color in colors for c in color])
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.materials.append(material("Leaf", leaf_nodes))
    scene.collection.objects.link(bpy.data.objects.new("Leaves", mesh))


def render(path, cell_pixels):
    path.parent.mkdir(parents=True, exist_ok=True)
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
    camera.data.ortho_scale = max(grid)
    camera.location = (grid.x / 2, grid.y / 2, 5)
    scene.collection.objects.link(camera)
    scene.camera = camera

    scene.render.engine = "CYCLES"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = False
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = (int(c) * cell_pixels for c in grid)
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
