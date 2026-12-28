"""Renders the texture shared by all undergrowth to ../../textures/plants/plant_atlas.png: grass, reeds,
ferns, flowers, bush leaves and wood.

Run: blender --background --python <full path to>/plant_atlas.py

Like the tree atlas, leaves are almost white and get their color from the plants. Flower hearts, reed
heads and wood have their own colors. plants.py holds the matching cell list.
"""
import math
import sys
from pathlib import Path

from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from atlas_tools import *
from atlas_tools import SAFE

OUTPUT = HERE.parent.parent / "textures" / "plants" / "plant_atlas.png"

start(4, 3)

OVAL = profile(0.33, 8, lambda t: math.sin(math.pi * t ** 0.62) if 0 < t < 1 else 0)
LEAFLET = profile(0.15, 8, lambda t: math.sin(math.pi * t ** 0.6) if 0 < t < 1 else 0)
PETAL = profile(0.17, 7, lambda t: math.sin(math.pi * t ** 1.25) ** 0.75 if 0 < t < 1 else 0)
ROUND_PETAL = profile(0.40, 8, lambda t: math.sin(math.pi * t ** 1.15) ** 0.7 if 0 < t < 1 else 0)


def blade(foot, height, lean, width, depth, color_low, color_high):
    """A blade of grass that grows up along +Y and bends to one side."""
    steps = 7
    first = len(verts)
    for i in range(steps + 1):
        t = i / steps
        middle = foot + Vector((lean * t ** 1.8, height * t * (1 - 0.10 * abs(lean) * t), depth))
        half = width * (1 - t ** 1.6) + 0.0015
        shade = tuple(a + (b - a) * t for a, b in zip(color_low, color_high))
        for x, fold in ((-half, 0.0), (0.0, half * 0.7), (half, 0.0)):
            verts.append(middle + Vector((x, 0, fold)))
            colors.append((*shade, 1))
    for i in range(steps):
        a = first + i * 3
        faces.append((a, a + 1, a + 4, a + 3))
        faces.append((a + 1, a + 2, a + 5, a + 4))


# Row 0: a tuft of grass, reeds, and a fern frond that grows along +X.
grass = cell_center(0, 0)
for i in range(46):
    side = (i / 45 * 2 - 1) * rng.uniform(0.8, 1.0)
    height = 0.90 * (1 - 0.45 * abs(side) ** 1.5) * rng.uniform(0.62, 1.0)
    bright = rng.uniform(0.74, 1.0)
    lean = max(min(side * 0.24 + rng.uniform(-0.12, 0.12), 0.40 - side * 0.2), -0.40 - side * 0.2)
    blade(grass + Vector((side * 0.20, -0.47, 0)), height, lean, rng.uniform(0.018, 0.030), rng.uniform(0, 0.3), (bright * 0.5,) * 3, (bright,) * 3)

reeds = cell_center(1, 0)
for i in range(26):
    side = (i / 25 * 2 - 1) * rng.uniform(0.7, 1.0)
    height = 0.93 * (1 - 0.35 * abs(side)) * rng.uniform(0.6, 1.0)
    bright = rng.uniform(0.66, 0.95)
    blade(reeds + Vector((side * 0.22, -0.47, 0)), height, side * 0.16 + rng.uniform(-0.06, 0.06), rng.uniform(0.012, 0.019), rng.uniform(0, 0.2), (bright * 0.55,) * 3, (bright,) * 3)
for x, top in ((-0.16, 0.30), (0.03, 0.40), (0.19, 0.22)):
    add_stem((reeds.x + x * 0.5, reeds.y - 0.47, 0.32), (reeds.x + x, reeds.y + top, 0.32), 0.014, (0.7, 0.72, 0.6, 1))
    spot = reeds + Vector((x, top - 0.10, 0.36))
    points = [(math.cos(a) * 0.026, math.copysign(0.085, math.sin(a)) + math.sin(a) * 0.024) for a in (k / 20 * math.tau for k in range(20))]
    add_fan(points, Matrix.Translation(spot), (0.42, 0.20, 0.09, 1), -0.4, (0.62, 0.34, 0.17, 1))

branch(cell_center(2, 0, 2), 0.94, 0.43, 0.066, LEAFLET, 0.44, 74, droop=0.12, tip=0.10)

# Row 1: a daisy, a flower with five petals, round ground leaves.
daisy = cell_center(0, 1)
for i in range(17):
    turn = i / 17 * math.tau + rng.uniform(-0.06, 0.06)
    add_leaf(PETAL, Matrix.Translation(daisy + Vector((0, 0, 0.05 + 0.02 * (i % 3)))) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Scale(0.42 * rng.uniform(0.93, 1.05), 4), tone(0.90, 1.0), fold=0.12, curl=0.1)
heart = [(math.cos(k / 24 * math.tau) * 0.13, math.sin(k / 24 * math.tau) * 0.13) for k in range(24)]
add_fan(heart, Matrix.Translation(daisy + Vector((0, 0, 0.22))), (0.80, 0.42, 0.03, 1), -0.5, (1.0, 0.72, 0.08, 1))

flower = cell_center(1, 1)
for i in range(5):
    add_leaf(ROUND_PETAL, Matrix.Translation(flower + Vector((0, 0, 0.05 + 0.02 * (i % 2)))) @ Matrix.Rotation(i / 5 * math.tau, 4, "Z") @ Matrix.Scale(0.44, 4), tone(0.86, 1.0), fold=0.35, curl=-0.15)
heart = [(math.cos(k / 20 * math.tau) * 0.07, math.sin(k / 20 * math.tau) * 0.07) for k in range(20)]
add_fan(heart, Matrix.Translation(flower + Vector((0, 0, 0.24))), (0.92, 0.70, 0.22, 1), -0.4, (1.0, 0.9, 0.5, 1))

ROUND = profile(0.44, 10, lambda t: math.sin(math.pi * t ** 0.85) ** 0.6 if 0 < t < 1 else 0)
cluster(cell_center(2, 1), 34, 0.27, lambda m, out: add_leaf(ROUND, m, tone(0.68 + 0.16 * out, 0.9 + 0.1 * out), fold=0.2))

# Row 2: leaves of a bush, and the leafy surface that fills it.
cluster(cell_center(0, 2), 90, 0.18, lambda m, out: add_leaf(OVAL, m, tone(0.70 + 0.12 * out, 0.88 + 0.12 * out)))
mass = cell_center(1, 2)
for i in range(620):
    spot = mass + Vector((rng.uniform(-0.56, 0.56), rng.uniform(-0.56, 0.56), rng.uniform(0.0, 0.12)))
    spin = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Euler((rng.uniform(-0.5, 0.5), 0, 0)).to_matrix().to_4x4()
    leaf = rng.uniform(0.12, 0.17)
    # Leaves over the border would show up in the cells next to this one.
    middle = spot + spin @ Vector((0, leaf / 2, 0))
    if max(abs(middle.x - mass.x), abs(middle.y - mass.y)) < 0.46 - leaf * 0.5:
        add_leaf(OVAL, Matrix.Translation(spot) @ spin @ Matrix.Scale(leaf, 4), tone(0.6, 0.95))

finish_leaves()


def end_grain(nodes, links):
    """A sawn log: rings around the middle, inside a border of bark."""
    def math_node(operation, a, b=0.0):
        node = nodes.new("ShaderNodeMath")
        node.operation = operation
        for socket, value in zip(node.inputs, (a, b)):
            if isinstance(value, (int, float)):
                socket.default_value = value
            else:
                links.new(value, socket)
        return node.outputs[0]

    coordinates = nodes.new("ShaderNodeUVMap")
    wobble = nodes.new("ShaderNodeTexNoise")
    links.new(coordinates.outputs[0], wobble.inputs["Vector"])
    wobble.inputs["Scale"].default_value = 5.0
    noise = next(o for o in wobble.outputs if o.enabled and o.type == "VALUE")
    split = nodes.new("ShaderNodeSeparateXYZ")
    links.new(coordinates.outputs[0], split.inputs[0])
    x, y = (math_node("SUBTRACT", split.outputs[k], 0.5) for k in ("X", "Y"))
    radius = math_node("SQRT", math_node("ADD", math_node("MULTIPLY", x, x), math_node("MULTIPLY", y, y)))
    radius = math_node("ADD", radius, math_node("MULTIPLY", math_node("SUBTRACT", noise, 0.5), 0.07))
    rings = math_node("ADD", math_node("MULTIPLY", math_node("SINE", math_node("MULTIPLY", radius, 95.0)), 0.5), 0.5)
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.50, 0.31, 0.15, 1)
    ramp.color_ramp.elements[1].color = (0.72, 0.51, 0.29, 1)
    links.new(rings, ramp.inputs["Fac"])
    rim = nodes.new("ShaderNodeMixRGB")
    links.new(math_node("GREATER_THAN", radius, 0.455), rim.inputs[0])
    links.new(ramp.outputs["Color"], rim.inputs[1])
    rim.inputs[2].default_value = (0.13, 0.075, 0.038, 1)
    emission = nodes.new("ShaderNodeEmission")
    links.new(rim.outputs[0], emission.inputs["Color"])
    links.new(checker(nodes, links, split), emission.inputs["Strength"])
    return emission.outputs[0]


OAK_BARK = bark([(0.34, (0.035, 0.018, 0.009)), (0.5, (0.13, 0.072, 0.036)), (0.68, (0.27, 0.165, 0.09))], 3.2, 3.0)
add_plane("Bark", cell_center(2, 2), 0, material("Bark", OAK_BARK))
add_plane("EndGrain", cell_center(3, 2), 0, material("EndGrain", end_grain))


def plain(nodes, _links):
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (0.9, 0.9, 0.9, 1)
    return emission.outputs[0]


# Plain, for things that only have vertex colors.
add_plane("Plain", cell_center(3, 1), 0, material("Plain", plain))
add_plane("Backing", mass, -0.05, material("Backing", backing_nodes), 0.46)
render(OUTPUT, 256)
print("wrote", OUTPUT)
