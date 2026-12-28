"""Builds the starting arrow and exports it to ../arrow.glb, and its two halves for when it breaks to
../arrow_front.glb and ../arrow_back.glb.

Run: blender --background --python arrow.py [-- preview.png]

Everything is written in Godot axes: x right, y up, -z toward the target, in meters.
The origin is the tip and the string sits in the nock at LENGTH. The white vane points up.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
# Godot axes to Blender axes. The glTF exporter turns them back.
TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))

LENGTH = 0.700
SHAFT_RADIUS = 0.0075
SEGMENTS = 16
SMOOTH_ANGLE = math.radians(32)

# Field point, from the tip back: distance, radius.
POINT = [
    (0.0000, 0.0002), (0.0200, 0.0043), (0.0225, 0.0047), (0.0255, 0.0057), (0.0285, 0.0072),
    (0.0295, 0.0078), (0.0450, 0.0078), (0.0456, 0.0070), (0.0472, 0.0070),
]
# Rows of the point with a hard machined edge.
POINT_EDGES = (1, 5, 6)
SHAFT = [(0.0470, 0.0070), (0.0474, SHAFT_RADIUS), (0.6810, SHAFT_RADIUS), (0.6815, 0.0068)]
NOCK = [(0.6810, 0.0062), (0.6818, 0.0072), (0.6930, 0.0072), (0.6970, 0.0066)]
NOCK_END = 0.7120
# Half the width of the slot. The string has a radius of 0.0028.
SLOT = 0.0031

# Side view of a vane: distance from the tip, height above the shaft.
VANE = [
    (0.5550, 0.0000), (0.5650, 0.0042), (0.5800, 0.0104), (0.5950, 0.0160), (0.6100, 0.0205),
    (0.6250, 0.0236), (0.6380, 0.0248), (0.6460, 0.0240), (0.6510, 0.0212), (0.6560, 0.0100),
    (0.6580, 0.0000),
]
VANE_THICKNESS_ROOT = 0.0022
VANE_THICKNESS_EDGE = 0.0010
# How far the vanes reach into the shaft, so no gap shows.
VANE_SINK = 0.0010

# Where the shaft breaks, and how far each splinter around it sticks out to the front or back.
BREAK = 0.330
SPLINTERS = [0.000, 0.016, -0.006, 0.009, -0.014, 0.004, 0.026, -0.003,
             -0.018, 0.007, -0.009, 0.019, 0.001, -0.012, 0.012, -0.005]
# The broken end is hollow this deep.
BREAK_DEPTH = 0.012

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return mat


STEEL = material("Steel", (0.42, 0.43, 0.45), 0.85, 0.3)
CARBON = material("Carbon", (0.012, 0.012, 0.014), 0.0, 0.38)
BLUE = material("VaneBlue", (0.003, 0.011, 0.085), 0.0, 0.5)
WHITE = material("VaneWhite", (0.85, 0.85, 0.85), 0.0, 0.5)


def lathe(rows, hard_rows=()):
    """Sweeps (distance, radius) rows around the arrow's axis. Hard rows get a sharp edge."""
    bm = bmesh.new()
    loops = [[bm.verts.new((r * math.cos(math.tau * i / SEGMENTS),
                            r * math.sin(math.tau * i / SEGMENTS), z)) for i in range(SEGMENTS)]
             for z, r in rows]
    for a, b in zip(loops, loops[1:]):
        for i in range(SEGMENTS):
            j = (i + 1) % SEGMENTS
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(loops[0])
    bm.faces.new(loops[-1])
    for row in hard_rows:
        for i in range(SEGMENTS):
            bm.edges.get((loops[row][i], loops[row][(i + 1) % SEGMENTS])).smooth = False
    return bm


def broken_shaft(is_front):
    """One half of the shaft, with a splintered end. The splinters of both halves fit together."""
    rows = SHAFT[:2] if is_front else SHAFT[:1:-1]
    bm = bmesh.new()

    def ring(radius, heights):
        return [bm.verts.new((radius * math.cos(math.tau * i / SEGMENTS),
                              radius * math.sin(math.tau * i / SEGMENTS), z)) for i, z in enumerate(heights)]

    loops = [ring(r, [z] * SEGMENTS) for z, r in rows]
    loops.append(ring(SHAFT_RADIUS, [BREAK + splinter for splinter in SPLINTERS]))
    for a, b in zip(loops, loops[1:]):
        for i in range(SEGMENTS):
            j = (i + 1) % SEGMENTS
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(loops[0])
    middle = bm.verts.new((0, 0, BREAK + (-BREAK_DEPTH if is_front else BREAK_DEPTH)))
    for i in range(SEGMENTS):
        j = (i + 1) % SEGMENTS
        bm.faces.new((loops[-1][i], loops[-1][j], middle))
        bm.edges.get((loops[-1][i], loops[-1][j])).smooth = False
    return bm


def prong(side):
    """One side of the nock. The slot between the two is upright, like the string."""
    base_z, radius = NOCK[-1]
    rings = []
    for z, scale in ((base_z - 0.001, 1.0), (0.7050, 0.98), (0.7095, 0.92), (NOCK_END, 0.78)):
        r = radius * scale
        limit = math.acos(SLOT / r)
        rings.append([Vector((side * r * math.cos(a), r * math.sin(a), z))
                      for a in (limit * (i / 4 - 1) for i in range(9))])
    bm = bmesh.new()
    loops = [[bm.verts.new(p) for p in ring] for ring in rings]
    for a, b in zip(loops, loops[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(loops[0])
    bm.faces.new(loops[-1])
    return bm


def vane(angle):
    """A thin vane along the shaft. An angle of 0 points up."""
    highest = max(h for _, h in VANE)
    bm = bmesh.new()
    sides = []
    for sign in (1, -1):
        root, edge = [], []
        for z, h in VANE:
            thickness = VANE_THICKNESS_ROOT + (VANE_THICKNESS_EDGE - VANE_THICKNESS_ROOT) * h / highest
            root.append(bm.verts.new((sign * VANE_THICKNESS_ROOT / 2, SHAFT_RADIUS - VANE_SINK, z)))
            edge.append(bm.verts.new((sign * thickness / 2, SHAFT_RADIUS + h, z)))
        sides.append((root, edge))
        for i in range(len(VANE) - 1):
            bm.faces.new((root[i], root[i + 1], edge[i + 1], edge[i]))
    (root_a, edge_a), (root_b, edge_b) = sides
    for i in range(len(VANE) - 1):
        bm.faces.new((edge_a[i], edge_a[i + 1], edge_b[i + 1], edge_b[i]))
    for i in (0, -1):
        bm.faces.new((root_a[i], edge_a[i], edge_b[i], root_b[i]))
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(angle, 4, "Z"), verts=bm.verts)
    return bm


def build(name, parts):
    """Joins (bmesh, material) parts into one object."""
    joined = bmesh.new()
    materials = []
    for bm, mat in parts:
        if mat not in materials:
            materials.append(mat)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for face in bm.faces:
            face.material_index = materials.index(mat)
            face.smooth = True
        for edge in bm.edges:
            edge.smooth = edge.smooth and edge.calc_face_angle(0.0) < SMOOTH_ANGLE
        part = bpy.data.meshes.new("part")
        bm.to_mesh(part)
        bm.free()
        joined.from_mesh(part)
        bpy.data.meshes.remove(part)
    for v in joined.verts:
        v.co = TO_BLENDER @ v.co
    mesh = bpy.data.meshes.new(name)
    joined.to_mesh(mesh)
    joined.free()
    for mat in materials:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return obj


third = math.tau / 3
arrow = build("Arrow", [
    (lathe(POINT, POINT_EDGES), STEEL),
    (lathe(SHAFT), CARBON),
    (lathe(NOCK), BLUE),
    (prong(1), BLUE),
    (prong(-1), BLUE),
    (vane(0.0), WHITE),
    (vane(third), BLUE),
    (vane(-third), BLUE),
])
arrow.data.calc_loop_triangles()
print("TRIANGLES", len(arrow.data.loop_triangles))

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "arrow.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(HERE.parent / "arrow.glb"), export_format="GLB",
                          export_yup=True, export_animations=False, export_texcoords=False)

# --- Halves ----------------------------------------------------------------------------------
# Not in arrow.blend. They keep the arrow's origin, so together they are where the arrow was.
halves = [
    build("ArrowFront", [(lathe(POINT, POINT_EDGES), STEEL), (broken_shaft(True), CARBON)]),
    build("ArrowBack", [
        (broken_shaft(False), CARBON), (lathe(NOCK), BLUE), (prong(1), BLUE), (prong(-1), BLUE),
        (vane(0.0), WHITE), (vane(third), BLUE), (vane(-third), BLUE),
    ]),
]
for half, file in zip(halves, ("arrow_front.glb", "arrow_back.glb")):
    bpy.ops.object.select_all(action="DESELECT")
    half.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(HERE.parent / file), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False, export_texcoords=False)
    # Out of the way of the preview.
    half.hide_render = True

# --- Preview ---------------------------------------------------------------------------------
if "--" in sys.argv:
    world = bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.55, 0.6, 0.68, 1)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(40), math.radians(25), 0)
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 60
    camera.data.clip_start = 0.01
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 900, 600
    views = [((0.8, 0.45, 1.15), (0, 0, 0.35)), ((0.10, 0.06, -0.06), (0, 0, 0.03)),
             ((0.12, 0.14, 0.86), (0, 0, 0.64)), ((0.18, 0.1, 0.36), (0, 0, 0.33))]
    for index, (position, target) in enumerate(views):
        # The last one shows the halves, a little apart.
        is_broken = index == len(views) - 1
        arrow.hide_render = is_broken
        for half, side in zip(halves, (-1, 1)):
            half.hide_render = not is_broken
            half.location = TO_BLENDER @ Vector((0, 0, side * 0.03))
        camera.location = TO_BLENDER @ Vector(position)
        aim = TO_BLENDER @ Vector(target) - camera.location
        camera.rotation_euler = aim.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = sys.argv[-1].replace(".png", f"_{index}.png")
        bpy.ops.render.render(write_still=True)
