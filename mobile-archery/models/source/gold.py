"""Builds the gold coin and gold bar and exports them to ../gold_coin.glb and ../gold_bar.glb.

Run: blender --background --python gold.py [-- preview.png]

Everything is written in Godot axes: x right, y up, z toward the viewer. Both are centered on the
origin and made at the size of the gem model, so all currency can share one scale.
The vertex color is how open each spot is, from 0 in the recesses to 1. The gold shader darkens
the recesses with it.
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

# --- Coin: the upper half of its profile, from the edge inward: radius, height, openness.
# The edge has twice the segments of the faces, for the reeds.
COIN_SEGMENTS = 40
COIN_EDGE = (0.2000, 0.0195, 1.0)
# The shadow in the recess stays close to the rim, or the coin looks like a dish.
COIN = [(0.1940, 0.0270, 1.0), (0.1720, 0.0270, 1.0), (0.1640, 0.0195, 0.35), (0.1520, 0.0190, 0.95)]
COIN_CENTER = (0.0192, 1.0)
# Every other point of the edge is cut in by this much.
REED_DEPTH = 0.0022

# --- Bar: width, height and length. The top is narrower than the base.
BAR_BASE = (0.200, 0.400)
BAR_TOP = (0.140, 0.340)
BAR_HEIGHT = 0.110
BAR_BEVEL = 0.014
# A shallow dip in the top, like a cast ingot has.
BAR_FRAME = 0.012
BAR_SLOPE = 0.010
BAR_DIP = 0.005

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def new_bmesh():
    bm = bmesh.new()
    return bm, bm.verts.layers.float_color.new("Color")


def add_vert(bm, layer, position, openness):
    vert = bm.verts.new(position)
    vert[layer] = (openness, openness, openness, 1.0)
    return vert


def coin():
    bm, layer = new_bmesh()

    def ring(count, radius, y, openness, groove=0.0):
        verts = []
        for i in range(count):
            angle = math.tau * i / count
            is_groove = groove > 0.0 and i % 2 == 1
            r = radius - groove if is_groove else radius
            verts.append(add_vert(bm, layer, (r * math.cos(angle), y, r * math.sin(angle)),
                                  0.4 if is_groove else openness))
        return verts

    edges = []
    for side in (-1, 1):
        radius, height, openness = COIN_EDGE
        edge = ring(COIN_SEGMENTS * 2, radius, side * height, openness, REED_DEPTH)
        edges.append(edge)
        loops = [ring(COIN_SEGMENTS, r, side * y, o) for r, y, o in COIN]
        for i in range(COIN_SEGMENTS):
            j = (i + 1) % COIN_SEGMENTS
            outer = [edge[i * 2], edge[i * 2 + 1], edge[j * 2]]
            bm.faces.new((outer[0], outer[1], loops[0][i]))
            bm.faces.new((outer[1], loops[0][j], loops[0][i]))
            bm.faces.new((outer[1], outer[2], loops[0][j]))
            for a, b in zip(loops, loops[1:]):
                bm.faces.new((a[i], a[j], b[j], b[i]))
        center = add_vert(bm, layer, (0, side * COIN_CENTER[0], 0), COIN_CENTER[1])
        for i in range(COIN_SEGMENTS):
            bm.faces.new((loops[-1][i], loops[-1][(i + 1) % COIN_SEGMENTS], center))
    for i in range(COIN_SEGMENTS * 2):
        j = (i + 1) % (COIN_SEGMENTS * 2)
        bm.faces.new((edges[0][i], edges[0][j], edges[1][j], edges[1][i]))
        # The reeds are the only hard edges.
        bm.edges.get((edges[0][i], edges[1][i])).smooth = False
    return bm


def bar():
    bm, layer = new_bmesh()
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    rings = [[add_vert(bm, layer, (x * w / 2, y, z * l / 2), 1.0) for x, z in corners]
             for (w, l), y in ((BAR_BASE, -BAR_HEIGHT / 2), (BAR_TOP, BAR_HEIGHT / 2))]
    bm.faces.new(rings[0])
    bm.faces.new(rings[1])
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=BAR_BEVEL, segments=1, affect="EDGES")
    top = max(bm.faces, key=lambda f: (round(f.normal.y, 3), f.calc_area()))
    bmesh.ops.inset_region(bm, faces=[top], thickness=BAR_FRAME)
    bmesh.ops.inset_region(bm, faces=[top], thickness=BAR_SLOPE, depth=-BAR_DIP)
    for vert in top.verts:
        vert[layer] = (0.7, 0.7, 0.7, 1.0)
    return bm


GOLD = bpy.data.materials.new("Gold")
if GOLD.node_tree is None:
    GOLD.use_nodes = True
shader = next(n for n in GOLD.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
shader.inputs["Base Color"].default_value = (1.0, 0.55, 0.08, 1)
shader.inputs["Metallic"].default_value = 1.0
shader.inputs["Roughness"].default_value = 0.22


def build(name, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True
    for v in bm.verts:
        v.co = TO_BLENDER @ v.co
    # The axis swap left the normals behind.
    bm.normal_update()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(GOLD)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    # Lets big faces decide the normals, so single bevels look round and flat faces stay flat.
    weighted = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    weighted.keep_sharp = True
    mesh.calc_loop_triangles()
    print("TRIANGLES", name, len(mesh.loop_triangles), "SIZE", tuple(round(d, 4) for d in obj.dimensions))
    return obj


objects = [build("GoldCoin", coin()), build("GoldBar", bar())]

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "gold.blend"), compress=True)
for obj, file in zip(objects, ("gold_coin.glb", "gold_bar.glb")):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(HERE.parent / file), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_texcoords=False, export_vertex_color="NAME",
                              export_vertex_color_name="Color", export_all_vertex_colors=False)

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
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 900, 600
    objects[0].location.x = -0.25
    objects[1].location.x = 0.2
    for index, position in enumerate([(0.1, 1.2, 0.8), (0.6, 0.35, 1.2)]):
        camera.location = TO_BLENDER @ Vector(position)
        camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = sys.argv[-1].replace(".png", f"_{index}.png")
        bpy.ops.render.render(write_still=True)
