"""Builds the gem and exports it to ../gem.glb: three cubes standing on a corner, each turned a
bit further around the upright axis, merged into one closed shape without anything inside.

Run: blender --background --python gem.py

Every face is flat, and the normals are all the shader needs, so nothing else is exported.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
# Godot axes to Blender axes. The glTF exporter turns them back.
TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
SIZE = 0.25
CUBE_COUNT = 3
# How far each cube is turned from the one before.
TURN = math.radians(45)
# How far the first cube is turned, from standing on its corner without any turn.
FIRST_TURN = math.radians(-74.8)
MERGE_DISTANCE = 0.0004
SMALLEST_AREA = 0.000001

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def cube(index):
    # In Godot axes. All cubes share the exact same upper and lower corner, so no slivers are left.
    stand = Vector((-1, 1, 1)).rotation_difference(Vector((0, 1, 0))).to_matrix()
    turn = Matrix.Rotation(FIRST_TURN + TURN * index, 3, "Y")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=SIZE)
    bmesh.ops.transform(bm, matrix=(TO_BLENDER @ turn @ stand).to_4x4(), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"Cube{index}")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(mesh.name, mesh)
    scene.collection.objects.link(obj)
    return obj


gem, *others = [cube(i) for i in range(CUBE_COUNT)]
for other in others:
    union = gem.modifiers.new("Union", "BOOLEAN")
    union.operation = "UNION"
    # The other solvers drop faces where the cubes share a corner.
    union.solver = "MANIFOLD"
    union.object = other
evaluated = gem.evaluated_get(bpy.context.evaluated_depsgraph_get())
bm = bmesh.new()
bm.from_mesh(evaluated.to_mesh())
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=MERGE_DISTANCE)
print("OPEN EDGES", sum(not e.is_manifold for e in bm.edges), "VOLUME", round(bm.calc_volume(), 6))
bm.normal_update()
bmesh.ops.triangulate(bm, faces=bm.faces, ngon_method="EAR_CLIP")
# Points along a straight edge leave triangles without any area.
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < SMALLEST_AREA], context="FACES_ONLY")
bm.normal_update()
for face in bm.faces:
    face.smooth = False
print("AREA", round(sum(f.calc_area() for f in bm.faces), 6), "SMALLEST", min(f.calc_area() for f in bm.faces))

for obj in (gem, *others):
    bpy.data.objects.remove(obj)
mesh = bpy.data.meshes.new("Gem")
bm.to_mesh(mesh)
bm.free()
result = bpy.data.objects.new("Gem", mesh)
scene.collection.objects.link(result)
print("TRIANGLES", len(mesh.polygons), "VERTS", len(mesh.vertices), "SIZE", tuple(round(d, 4) for d in result.dimensions))

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "gem.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(HERE.parent / "gem.glb"), export_format="GLB", export_yup=True,
                          export_animations=False, export_texcoords=False, export_materials="NONE")
