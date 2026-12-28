"""Makes ../../textures/water/WaterDetail.png, which the river and the waterfall share.

Run: blender --background --python <full path to>/water_textures.py

Red and green hold the slopes of small ripples, like a normal map without its blue channel. Blue holds
foam: soft cells with bright, uneven borders. Alpha isn't used. Everything repeats without a seam, and
is stretched along the flow by the shaders. Blender is only used for its numpy and to write the image.
"""
from pathlib import Path

import bpy
import numpy as np

OUTPUT = Path(__file__).resolve().parent.parent.parent / "textures" / "water" / "WaterDetail.png"
SIZE = 512
Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float64)
FREQ_X = np.fft.fftfreq(SIZE) * SIZE
FREQ_Y = FREQ_X[:, None]


def noise(seed, low, high, slope):
    """Random waves that repeat low to high times per texture. The average is 0, the deviation 1."""
    white = np.fft.fft2(np.random.default_rng(seed).standard_normal((SIZE, SIZE)))
    freq = np.hypot(FREQ_X, FREQ_Y)
    freq[0, 0] = 1
    band = 1 / (1 + (low / freq) ** 6) / (1 + (freq / high) ** 6)
    band[0, 0] = 0
    field = np.fft.ifft2(white * band * freq ** -slope).real
    return field / field.std()


def borders(seed, grid, x, y):
    """How close a point is to the border between the cells of grid x grid scattered points."""
    rng = np.random.default_rng(seed)
    step = SIZE / grid
    offsets = rng.uniform(-0.42, 0.42, (grid * grid, 2))
    near = np.full(X.shape, 1e9)
    second = np.full(X.shape, 1e9)
    column, row = np.floor(x / step).astype(int), np.floor(y / step).astype(int)
    for side in range(25):
        i = (row + side // 5 - 2) % grid * grid + (column + side % 5 - 2) % grid
        dx = (x - (i % grid + 0.5 + offsets[i, 0]) * step + SIZE / 2) % SIZE - SIZE / 2
        dy = (y - (i // grid + 0.5 + offsets[i, 1]) * step + SIZE / 2) % SIZE - SIZE / 2
        distance = np.hypot(dx, dy)
        closer = distance < near
        second = np.where(closer, near, np.minimum(second, distance))
        near = np.minimum(near, distance)
    return 1 - np.clip((second - near) / step * 1.7, 0, 1)


ripples = noise(1, 4, 26, 1.6) + noise(2, 12, 60, 1.0) * 0.35
slope_x = (np.roll(ripples, -1, 1) - np.roll(ripples, 1, 1)) * 1.1
slope_y = (np.roll(ripples, -1, 0) - np.roll(ripples, 1, 0)) * 1.1

x, y = X + noise(3, 2, 9, 1.8) * 13, Y + noise(4, 2, 9, 1.8) * 13
foam = np.maximum(borders(5, 7, x, y) ** 2.2, borders(6, 13, x, y) ** 3 * 0.75)
foam = np.clip(foam * (0.78 + 0.22 * noise(7, 3, 12, 1.4)) + noise(8, 30, 120, 0.6) * 0.035, 0, 1)

pixels = np.ones((SIZE, SIZE, 4), np.float32)
pixels[..., 0] = np.clip(slope_x * 0.5 + 0.5, 0, 1)
pixels[..., 1] = np.clip(slope_y * 0.5 + 0.5, 0, 1)
pixels[..., 2] = foam
image = bpy.data.images.new("WaterDetail", SIZE, SIZE)
image.colorspace_settings.name = "Non-Color"
# Blender starts at the bottom row.
image.pixels.foreach_set(pixels[::-1].ravel())
OUTPUT.parent.mkdir(parents=True, exist_ok=True)
image.filepath_raw = str(OUTPUT)
image.file_format = "PNG"
image.save()
print("wrote", OUTPUT, "slopes", slope_x.std(), "foam", foam.mean())
