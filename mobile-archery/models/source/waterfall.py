"""Builds the waterfall and exports it to ../water/waterfall.glb.

Run: blender --background --python <full path to>/waterfall.py

It starts at the edge of the cliff, at the height of the water above, and falls HEIGHT meters toward
+Z in Godot. Scale it up or down to fit other cliffs. shaders/waterfall.gdshader makes it move.

UV is the place in the water: meters to the side, and how long the water has been on its way, so that
the pattern stretches out as the water gets faster. Vertex color R is how solid the water is, fading
toward its sides. G is how white it is. B is how far it covers the river it comes from, from 0 where it
starts to 1 at COVERED meters before the edge.
"""
import math
from pathlib import Path

import bpy
from mathutils import Vector, noise

OUTPUT = Path(__file__).resolve().parent.parent / "water" / "waterfall.glb"
WIDTH = 7.4
HEIGHT = 17.6
# Water before the edge, still flat. It lies on the river there and slowly covers it.
LEAD = 4.5
# The river is hidden from here on. Otherwise you can look through its surface and out over the edge.
COVERED = 1.6
SPEED = 1.8
GRAVITY = 9.8
# Turns seconds into the length of the pattern.
STRETCH = 7.0

verts, normals, uvs, colors, faces = [], [], [], [], []


def path(time):
    """How far out and down the water is, and the way it faces."""
    if time < 0:
        return SPEED * time, 0.0, Vector((0, 0, 1))
    slope = GRAVITY * time / SPEED
    return SPEED * time, -0.5 * GRAVITY * time * time, Vector((0, -slope, 1)).normalized()


def sheet(middle, width, forward, columns, start, white, solid, seed):
    fall_time = math.sqrt(2 * HEIGHT / GRAVITY)
    # Close together at the edge, where the water bends the most.
    times = [-LEAD / SPEED * k / 4 for k in (4, 3, 2, 1, 0)] + [fall_time * (k / 16) ** 1.6 for k in range(1, 17)]
    times = [t for t in times if t >= start * fall_time] if start > 0 else times
    first = len(verts)
    for t in times:
        out, down, facing = path(t)
        part = max(t, 0) / fall_time
        # 0 on the river, which is flat and calm, to 1 a little below the edge.
        falling = min(max(t, 0) / 0.4, 1)
        for c in range(columns + 1):
            u = c / columns * 2 - 1
            # Wider and more uneven the further it falls.
            x = middle + u * width / 2 * (1 + 0.16 * part)
            bulge = noise.noise(Vector((x * 0.55, seed, part * 1.1))) * 0.75 * part ** 0.7
            verts.append(Vector((x, -(out + forward * part ** 0.5 + bulge), down)))
            # Rounded to the sides, which shows that it isn't flat.
            normals.append((facing + Vector((u * 0.55, 0, 0.25)) * falling).normalized())
            # The export turns V upside down, which would make the water run up.
            uvs.append((x, 1 - t * STRETCH))
            edge = min((1 - abs(u)) * width / 2 / 0.9, 1)
            fade = 1 if start <= 0 else min((t - times[0]) / 0.35, 1)
            cover = min((LEAD + t * SPEED) / (LEAD - COVERED), 1)
            cover = cover * cover * (3 - 2 * cover)
            colors.append((edge * fade * solid, min(white * (0.4 + 0.6 * falling) + part * 0.55, 1), cover, 1))
    stride = columns + 1
    for r in range(len(times) - 1):
        for c in range(columns):
            a = first + r * stride + c
            faces.append((a, a + stride, a + stride + 1, a + 1))


sheet(0, WIDTH, 0.0, 12, 0, 0.18, 1.0, 0.0)
# A few thicker strands in front of it.
sheet(-1.9, 1.7, 0.45, 3, 0.08, 0.45, 0.9, 3.0)
sheet(0.7, 2.3, 0.55, 3, 0.05, 0.40, 0.9, 7.0)
sheet(2.6, 1.3, 0.40, 3, 0.14, 0.5, 0.85, 11.0)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
mesh = bpy.data.meshes.new("Waterfall")
mesh.from_pydata(verts, [], faces)
corners = [loop.vertex_index for loop in mesh.loops]
mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for i in corners for c in uvs[i]])
color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
color.data.foreach_set("color", [c for rgba in colors for c in rgba])
mesh.color_attributes.active_color = color
for polygon in mesh.polygons:
    polygon.use_smooth = True
mesh.normals_split_custom_set([normals[i] for i in corners])
obj = bpy.data.objects.new("Waterfall", mesh)
bpy.context.scene.collection.objects.link(obj)
obj.select_set(True)
OUTPUT.parent.mkdir(exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_yup=True, use_selection=True, export_animations=False,
                          export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("WATERFALL TRIANGLES", sum(len(f) - 2 for f in faces), "OUT", max(-v.y for v in verts))
