"""Makes the dirt, pebbles, rock, stone and wood ground textures and their normal maps in ../../textures.

Run: blender --background --python ground_textures.py
Add names to make only some of them, for example: -- dirt rock

They follow the style of the grass, sand and ice textures: a checker of two by two squares in a light
and a dark tone, fine surface detail lit softly from the top left, and no visible seams. Blender is
only used for its numpy and to write the images.

Every texture is made from a height map. The height gives the normal map, and shades the colors.
All noise repeats after SIZE pixels.
"""
import sys
from pathlib import Path

import bpy
import numpy as np

OUTPUT = Path(__file__).resolve().parent.parent.parent / "textures"
# Terrain3D needs all of its textures to have the same size, so this matches the other ground ones.
SIZE = 1028
HALF = SIZE // 2

Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float64)
FREQ_X = np.fft.fftfreq(SIZE) * SIZE
FREQ_Y = FREQ_X[:, None]


def normalize(field):
    return (field - field.mean()) / field.std()


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, weight):
    return a + (b - a) * weight


def noise(seed, low, high, slope=1.0, stretch_x=1.0, stretch_y=1.0):
    """Random waves that repeat low to high times per texture. A higher slope is smoother. Stretching
    makes them longer along an axis. The average is 0 and the deviation 1."""
    white = np.fft.fft2(np.random.default_rng(seed).standard_normal((SIZE, SIZE)))
    freq = np.hypot(FREQ_X * stretch_x, FREQ_Y * stretch_y)
    freq[0, 0] = 1
    band = 1 / (1 + (low / freq) ** 6) / (1 + (freq / high) ** 6)
    band[0, 0] = 0
    return normalize(np.fft.ifft2(white * band * freq ** -slope).real)


def blur(field, radius):
    soft = np.exp(-2 * (np.pi * radius / SIZE) ** 2 * (FREQ_X ** 2 + FREQ_Y ** 2))
    return np.fft.ifft2(np.fft.fft2(field) * soft).real


def cells(seed, grid, jitter, x=X, y=Y):
    """Distance to the nearest and second nearest of grid x grid scattered points, which one is the
    nearest, and the way from it along X and Y."""
    rng = np.random.default_rng(seed)
    step = SIZE / grid
    near = np.full(X.shape, 1e9)
    second = np.full(X.shape, 1e9)
    index = np.zeros(X.shape, int)
    way_x = np.zeros(X.shape)
    way_y = np.zeros(X.shape)
    offsets = rng.uniform(-jitter, jitter, (grid * grid, 2))
    column = np.floor(x / step).astype(int)
    row = np.floor(y / step).astype(int)
    # A point stays in its own cell of the grid, so the nearest two are never more than 2 cells away.
    for side in range(25):
        i = (row + side // 5 - 2) % grid * grid + (column + side % 5 - 2) % grid
        px = (i % grid + 0.5 + offsets[i, 0]) * step
        py = (i // grid + 0.5 + offsets[i, 1]) * step
        dx = (x - px + HALF) % SIZE - HALF
        dy = (y - py + HALF) % SIZE - HALF
        distance = np.hypot(dx, dy)
        closer = distance < near
        second = np.where(closer, near, np.minimum(second, distance))
        index = np.where(closer, i, index)
        near = np.where(closer, distance, near)
        way_x = np.where(closer, dx, way_x)
        way_y = np.where(closer, dy, way_y)
    return near, second, index, way_x, way_y


def cracks(seed, grid, width, wobble):
    """1 in the middle of thin, broken cracks and 0 elsewhere."""
    x = X + noise(seed, 3, 60, 1.4) * wobble
    y = Y + noise(seed + 1, 3, 60, 1.4) * wobble
    near, second, *_ = cells(seed + 2, grid, 0.5, x, y)
    # Fades out in places, so it doesn't look like a net.
    strength = smoothstep(-0.2, 0.9, noise(seed + 3, 2, 8))
    return (1 - smoothstep(0, width, second - near)) * strength


def blocks(columns, rows, gap, corner, seed=None, uneven=0.0, wobble=0.0):
    """Rectangular blocks in every square of the checker. Returns how far a point is inside its block,
    from 0 at the edge, and the number of the block."""
    x, y = X, Y
    if wobble:
        x = X + noise(seed + 50, 8, 60, 1.2) * wobble
        y = Y + noise(seed + 51, 8, 60, 1.2) * wobble
    rng = np.random.default_rng(seed)
    inside = np.zeros(X.shape)
    number = np.zeros(X.shape, int)
    count = 0
    height = HALF / rows
    for square_y in range(2):
        for square_x in range(2):
            for row in range(rows):
                cuts = np.arange(columns + 1) / columns
                cuts[1:-1] += rng.uniform(-uneven, uneven, columns - 1) / columns
                # Joints of neighbouring rows don't line up.
                if columns > 1 and uneven:
                    cuts[1:-1] += (0.25 if row % 2 else -0.25) / columns
                for column in range(columns):
                    left = (square_x + cuts[column]) * HALF
                    right = (square_x + cuts[column + 1]) * HALF
                    top = square_y * HALF + row * height
                    count += 1
                    mask = (X >= left) & (X < right) & (Y >= top) & (Y < top + height)
                    half = np.array([(right - left) / 2 - gap - corner, height / 2 - gap - corner])
                    dx = np.abs(x - (left + right) / 2) - half[0]
                    dy = np.abs(y - top - height / 2) - half[1]
                    outside = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0)
                    inside = np.where(mask, np.maximum(corner - outside, 0), inside)
                    number = np.where(mask, count, number)
    return inside, number, count + 1


def checker():
    """1 in the light squares: top left and bottom right."""
    return ((X < HALF) == (Y < HALF)).astype(float)


def colorize(palette, value):
    """palette: (position, sRGB color) pairs, from low to high."""
    positions = [p for p, _ in palette]
    return np.stack([np.interp(value, positions, [c[i] for _, c in palette]) for i in range(3)], -1)


def shade(color, height, light, hollow, radius):
    """Lights the slopes from the top left, and darkens what lies lower than its surroundings."""
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    slope = np.clip((dx + dy) * light, -0.45, 0.45)
    depth = np.clip((height - blur(height, radius)) * hollow, -0.5, 0.15)
    return color * (1 + slope + depth)[..., None]


def save(name, color, height, bump):
    """height is in pixels, bump scales it for the normal map."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * bump
    normal = np.stack([-dx, dy, np.ones_like(dx)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    folder = OUTPUT / name.lower()
    folder.mkdir(parents=True, exist_ok=True)
    write(folder / f"{name}Texture.png", color / 255)
    write(folder / f"{name}Normal.png", normal * 0.5 + 0.5)


def write(path, pixels):
    image = bpy.data.images.new(path.stem, SIZE, SIZE)
    image.colorspace_settings.name = "Non-Color"
    # Blender starts at the bottom row.
    flat = np.ones((SIZE, SIZE, 4), np.float32)
    flat[..., :3] = np.clip(pixels, 0, 1)[::-1]
    image.pixels.foreach_set(flat.ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    print("wrote", path)


def make_dirt():
    grain = noise(1, 90, 420, 0.5)
    clumps = noise(2, 14, 90, 1.0)
    patches = noise(3, 2, 9, 1.0)
    # Pebbles of different sizes, only some of which stick out.
    height = grain * 0.45 + clumps * 0.9
    pebbles = np.zeros(X.shape)
    tint = np.zeros(X.shape)
    for seed, grid, share in ((10, 46, 0.16), (11, 26, 0.10)):
        rng = np.random.default_rng(seed + 100)
        near, _, index, *_ = cells(seed, grid, 0.45, X + clumps * 1.5, Y + noise(4, 14, 90, 1.0) * 1.5)
        radius = SIZE / grid * rng.uniform(0.16, 0.34, grid * grid)
        radius *= rng.random(grid * grid) < share
        size = np.maximum(radius[index], 1e-6)
        dome = np.sqrt(np.clip(1 - (near / size) ** 2, 0, 1))
        height += dome * np.minimum(size * 0.45, 5)
        pebbles = np.maximum(pebbles, smoothstep(0, 0.35, dome))
        tint = np.where(dome > 0, rng.uniform(-1, 1, grid * grid)[index], tint)
    tone = clumps * 0.35 + grain * 0.3 + patches * 0.35
    dark = colorize([(-2, (66, 46, 31)), (0, (95, 68, 46)), (2, (122, 91, 64))], tone)
    light = colorize([(-2, (87, 62, 42)), (0, (121, 88, 60)), (2, (149, 113, 80))], tone)
    color = mix(dark, light, checker()[..., None])
    stone = colorize([(-1, (112, 91, 70)), (1, (158, 134, 106))], tint) * mix(0.82, 1.0, checker())[..., None]
    color = mix(color, stone, pebbles[..., None] * 0.75)
    save("Dirt", shade(color, height, 0.10, 0.07, 9), height, 0.42)


def make_pebbles():
    grain = noise(41, 100, 420, 0.4)
    # Bends the stones out of round, without ragged edges.
    x = X + noise(42, 6, 22, 2.0) * 5
    y = Y + noise(43, 6, 22, 2.0) * 5
    height = np.zeros(X.shape)
    tint = np.zeros(X.shape)
    shown = np.zeros(X.shape)
    # Small stones everywhere, with ever larger and fewer ones lying on top of them.
    for seed, grid, share, tall in ((47, 52, 1.0, 3), (44, 34, 0.9, 5), (45, 19, 0.45, 8), (46, 11, 0.28, 12)):
        rng = np.random.default_rng(seed + 100)
        near, second, index, *_ = cells(seed, grid, 0.36, x, y)
        step = SIZE / grid
        size = step * rng.uniform(0.42, 0.60, grid * grid) * (rng.random(grid * grid) < share)
        # Round, and flattened where two of them touch.
        inside = np.minimum(1 - near / np.maximum(size[index], 1e-6), (second - near) / step * 2.2)
        dome = np.sqrt(np.clip(1 - (1 - np.clip(inside * 1.25, 0, 1)) ** 2, 0, 1))
        cover = smoothstep(0.0, 0.10, inside)
        height = mix(height, dome * tall + tall * 0.35, cover)
        tint = mix(tint, rng.uniform(-1.8, 1.8, grid * grid)[index], cover)
        shown = np.maximum(shown * (1 - cover * (1 - dome)), cover * (0.35 + 0.65 * dome))
    height += grain * 0.22
    tone = tint + grain * 0.12
    # Further apart than on the others, since the stones have so many colors of their own.
    dark = colorize([(-2, (72, 71, 70)), (-0.8, (97, 89, 78)), (0.4, (102, 99, 95)), (2, (127, 118, 102))], tone)
    light = colorize([(-2, (110, 109, 107)), (-0.8, (146, 135, 118)), (0.4, (154, 150, 143)), (2, (187, 175, 153))], tone)
    color = mix(dark, light, checker()[..., None])
    sand = colorize([(-2, (62, 54, 44)), (2, (88, 77, 62))], grain)
    color = mix(sand, color, smoothstep(0.05, 0.75, shown)[..., None])
    save("Pebbles", shade(color, height, 0.045, 0.035, 9), height, 0.32)


def make_rock():
    grain = noise(21, 100, 420, 0.4)
    rough = noise(22, 10, 160, 1.3)
    # Broken faces: every cell is a plane that leans its own way.
    x = X + noise(23, 3, 40, 1.5) * 16
    y = Y + noise(24, 3, 40, 1.5) * 16
    height = rough * 1.6 + grain * 0.35
    for seed, grid, lean in ((25, 7, 0.10), (26, 17, 0.09)):
        rng = np.random.default_rng(seed + 100)
        near, second, index, way_x, way_y = cells(seed, grid, 0.5, x, y)
        angle = rng.uniform(0, 2 * np.pi, grid * grid)[index]
        edge = smoothstep(0, 10, second - near)
        height += (way_x * np.cos(angle) + way_y * np.sin(angle)) * lean * edge + edge * 1.4
    split = np.maximum(cracks(30, 5, 7, 16), cracks(40, 11, 4, 6) * 0.45)
    height -= split * 7
    tone = rough * 0.5 + grain * 0.2 + noise(27, 2, 7) * 0.4
    dark = colorize([(-2, (72, 72, 74)), (0, (99, 98, 97)), (2, (128, 125, 120))], tone)
    light = colorize([(-2, (98, 97, 97)), (0, (130, 128, 124)), (2, (161, 157, 149))], tone)
    color = mix(dark, light, checker()[..., None]) * (1 - split * 0.5)[..., None]
    save("Rock", shade(color, height, 0.075, 0.035, 14), height, 0.36)


def make_stone():
    inside, number, count = blocks(3, 4, 3.0, 13, seed=61, uneven=0.16, wobble=1.6)
    rng = np.random.default_rng(62)
    face = smoothstep(0, 9, inside)
    grain = noise(63, 100, 420, 0.4)
    rough = noise(64, 10, 140, 1.2)
    pits = smoothstep(1.7, 2.6, noise(65, 40, 120, 0.6))
    chips = cracks(70, 9, 3.5, 12) * face
    height = face * 8 + (rough * 0.8 + grain * 0.3) * mix(0.6, 1, face)
    height -= pits * 2.2 * face + chips * 2.5
    tone = rough * 0.4 + grain * 0.22 + rng.uniform(-0.9, 0.9, count)[number]
    dark = colorize([(-2, (94, 98, 104)), (0, (118, 122, 127)), (2, (140, 143, 146))], tone)
    light = colorize([(-2, (128, 131, 135)), (0, (154, 156, 158)), (2, (178, 179, 178))], tone)
    color = mix(dark, light, checker()[..., None])
    mortar = colorize([(-2, (62, 60, 57)), (2, (92, 88, 82))], grain)
    color = mix(mortar, color, smoothstep(0.02, 0.45, face)[..., None]) * (1 - chips * 0.3)[..., None]
    save("Stone", shade(color, height, 0.06, 0.03, 10), height, 0.34)


def make_wood():
    rows = 4
    inside, number, count = blocks(1, rows, 1.6, 3)
    rng = np.random.default_rng(81)
    # Every plank shows another part of the same grain.
    shift_x = rng.integers(0, SIZE, count)[number]
    shift_y = rng.integers(0, SIZE, count)[number]
    at = ((Y.astype(int) + shift_y) % SIZE, (X.astype(int) + shift_x) % SIZE)
    bend = noise(82, 2, 14, 1.4, stretch_x=3.5)[at]
    fibers = noise(83, 60, 420, 0.3, stretch_x=26)[at]
    pores = smoothstep(1.2, 2.4, noise(84, 90, 420, 0.2, stretch_x=14)[at])
    rings = np.sin(bend * 13 + fibers * 0.35)
    lines = smoothstep(0.35, 1.0, rings)
    face = smoothstep(0, 4, inside)
    height = face * 5 - lines * 0.9 + fibers * 0.4 - pores * 0.8
    tone = fibers * 0.4 - lines * 0.95 - pores * 0.7 + bend * 0.2 + rng.uniform(-0.55, 0.55, count)[number] + 0.4
    dark = colorize([(-2, (80, 51, 28)), (0, (122, 82, 47)), (2, (147, 104, 63))], tone)
    light = colorize([(-2, (105, 70, 40)), (0, (153, 109, 66)), (2, (180, 135, 87))], tone)
    color = mix(dark, light, checker()[..., None]) * mix(0.35, 1, smoothstep(0, 0.8, face))[..., None]
    save("Wood", shade(color, height, 0.07, 0.03, 8), height, 0.4)


MAKERS = {"dirt": make_dirt, "pebbles": make_pebbles, "rock": make_rock, "stone": make_stone, "wood": make_wood}
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for chosen in names or MAKERS:
    MAKERS[chosen]()
