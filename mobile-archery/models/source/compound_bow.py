"""Builds the compound bow of the Basic Bow and exports it to ../compound_bow.glb. bows.py builds the others.

Run: blender --background --python compound_bow.py [-- preview.png]

Everything is written in Godot axes: x right, y up, -z toward the target, in meters.
The origin is where the arrow passes the grip.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from bow_tools import (Profile, box, build, circle, count_triangles, export, loft, material, plate,
                       render_previews, reset, riser_grip, rod, round_corners, sector_hole, smoothstep,
                       split_limb)

LIMB_ROOT = Vector((0.0, 0.222, -0.084))
LIMB_DIRECTION = Vector((0.0, 0.809, 0.588)).normalized()
AXLE_REST = Vector((0.0, 0.460, 0.100))
AXLE_DRAWN = Vector((0.0, 0.410, 0.138))
CAM_RADIUS = 0.055

reset()

RISER = material("Riser", (0.10, 0.115, 0.135), 0.55, 0.38)
LIMB = material("Limb", (0.42, 0.022, 0.018), 0.0, 0.3)
CAM = material("Cam", (0.50, 0.52, 0.55), 0.7, 0.32)
RUBBER = material("Rubber", (0.018, 0.018, 0.02), 0.0, 0.75)


# --- Riser -----------------------------------------------------------------------------------
# y, front z, back z
PROFILE = Profile([
    (0.226, -0.088, -0.070), (0.200, -0.097, -0.050), (0.165, -0.086, -0.020),
    (0.115, -0.066, 0.006), (0.065, -0.055, 0.011), (0.022, -0.047, 0.007),
    (-0.015, -0.036, 0.004), (-0.050, -0.026, 0.010), (-0.090, -0.024, 0.011),
    (-0.130, -0.036, 0.011), (-0.165, -0.064, 0.004), (-0.200, -0.095, -0.036),
    (-0.226, -0.088, -0.070),
])


def window(y):
    """Moves the riser to the right around the arrow, back to the middle at both ends."""
    return 0.031 * smoothstep(-0.050, -0.016, y) * (1.0 - smoothstep(0.150, 0.222, y))


holes = [
    PROFILE.hole(0.190, 0.178, 0.160, 0.142),
    PROFILE.hole(0.146, 0.127, 0.098, 0.094),
    PROFILE.hole(0.084, 0.080, 0.056, 0.036),
    PROFILE.hole(0.041, 0.021, 0.004, 0.002),
    PROFILE.hole(-0.160, -0.148, -0.194, -0.183),
]
riser = plate([PROFILE.outline()] + holes, 0.0, 0.0135, 0.0025, bend=window,
              cuts=[-0.052 + i * 0.008 for i in range(36)])

parts = [(riser, RISER), (riser_grip(PROFILE, window, -0.030, 0.108), RUBBER)]
for side in (1, -1):
    flip = Matrix.Diagonal((1, side, 1))
    along = flip @ LIMB_DIRECTION
    out = Vector((0, along.z, -along.y)) * side
    base = flip @ LIMB_ROOT
    parts.append((box(base + along * 0.012, (0.031, 0.034, 0.0135), along, 0.005), RISER))
    bolt = base - along * 0.008
    parts.append((rod(bolt - out * 0.016, bolt + out * 0.017, 0.0085, 16, 0.002), CAM))
parts += [
    # Stabilizer
    (rod((0, -0.176, -0.066), (0, -0.176, -0.094), 0.0105, 16, 0.002), CAM),
    (rod((0, -0.176, -0.092), (0, -0.176, -0.265), 0.0055, 12), RUBBER),
    (rod((0, -0.176, -0.262), (0, -0.176, -0.315), 0.0135, 16, 0.004), RUBBER),
    # Cable guard and slide
    (rod((0.050, 0.050, -0.030), (0.050, 0.050, 0.112), 0.0042, 10), CAM),
    (box((0.044, 0.050, -0.024), (0.011, 0.009, 0.010)), RISER),
    (box((0.050, 0.050, 0.090), (0.0085, 0.0085, 0.012)), RUBBER),
    # Arrow rest
    (box((0.022, -0.012, -0.014), (0.010, 0.0045, 0.007), bevel=0.0015), RUBBER),
    (box((0.003, -0.0100, -0.014), (0.012, 0.0022, 0.004), bevel=0.001), CAM),
]
build("Riser", parts)


# --- Limbs -----------------------------------------------------------------------------------
for name, mirror in (("UpperLimb", False), ("LowerLimb", True)):
    rest = [loft(rings) for rings in split_limb(LIMB_ROOT, LIMB_DIRECTION, AXLE_REST)]
    drawn = [p for rings in split_limb(LIMB_ROOT, LIMB_DIRECTION, AXLE_DRAWN) for ring in rings for p in ring]
    build(name, [(bm, LIMB) for bm in rest], mirror=mirror, drawn=drawn)


# --- Cams ------------------------------------------------------------------------------------
for name, mirror in (("UpperCam", False), ("LowerCam", True)):
    wheel = plate([circle((0, 0), CAM_RADIUS, 48), sector_hole(-25, 75, 0.020, 0.045),
                   sector_hole(100, 175, 0.017, 0.045), sector_hole(200, 310, 0.024, 0.045)],
                  0.0, 0.0065, 0.0014)
    lobe = round_corners([(-0.030, -0.012), (-0.024, 0.014), (0.004, 0.019),
                          (0.030, 0.006), (0.027, -0.012), (0.0, -0.021)])
    build(name, [
        (wheel, CAM),
        (plate([lobe], 0.0085, 0.0025, 0.0008), LIMB),
        (rod((-0.031, 0, 0), (0.031, 0, 0), 0.0052, 14, 0.001), RUBBER),
    ], origin=AXLE_REST, mirror=mirror)

count_triangles()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "compound_bow.blend"), compress=True)
export(HERE.parent / "compound_bow.glb")
if "--" in sys.argv:
    render_previews(sys.argv[-1])
