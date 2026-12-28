"""The first part of the ground: the forest in the middle, with the waterfall and the river.

ground_outer.py keeps this part as it is and builds the rest around it.
"""

import numpy as np
from scipy.ndimage import gaussian_filter

from ground_tools import DIRT, GRASS, PEBBLES, ROCK, N, X, Z, nearest, noise, pack, slope_of, smooth, spline

# x, z of the waterfall's edge, and the height of the cliff
FALL = (6.0, -104.0)
CLIFF = 18.0
# x, z, water level, half width. The courses in terrain/level_1_sculpt.tscn have to follow the same line.
RIVER = [
    (6, -101, 0, 8),
    (8, -94, 0, 9),
    (17, -87, 0, 5.5),
    (21, -77, -0.05, 4.2),
    (15, -67, -0.15, 3.8),
    (3, -62.5, -0.25, 3.6),
    (-10, -60, -0.35, 4),
    (-22, -50, -0.5, 4.4),
    (-24.5, -35, -0.65, 4.2),
    (-14, -21, -0.8, 4.6),
    (2, -13, -0.9, 4.4),
    (16, -3, -1.0, 5.2),
    (21, 12, -1.1, 5),
    (14, 27, -1.25, 4.6),
    (-3, 36, -1.35, 4.8),
    (-24, 40, -1.45, 4.6),
    (-46, 38, -1.55, 4.8),
    (-68, 44, -1.7, 5),
    (-90, 56, -1.8, 5),
    (-140, 62, -2.0, 5),
]
UPPER = [
    (14, -200, CLIFF - 0.3, 3.6),
    (-4, -160, CLIFF - 0.4, 3.6),
    (2, -130, CLIFF - 0.5, 3.6),
    (6, -112, CLIFF - 0.6, 3.6),
    (6, -103, CLIFF - 0.7, 3.6),
]
# x, z, radius
POOL = (7.0, -96.0, 10.5)
# x, z
PATHS = [
    [(60, 84), (52, 60), (38, 42), (34, 24), (33, 8), (27, -10), (14, -24), (2, -34), (-10, -40), (-18, -42.5)],
    [(-31, -42.5), (-38, -44), (-40, -56), (-30, -66), (-16, -72), (-4, -76), (0, -82)],
    [(-38, -44), (-47, -34), (-48, -20), (-49, -8), (-52, 4), (-64, 16), (-84, 20), (-130, 14)],
    [(27, -10), (36, -22), (42, -36), (47, -50), (62, -58), (90, -54), (130, -60)],
    [(33, 8), (42, 10), (49, 5)],
]
river, upper = spline(RIVER), spline(UPPER)
d, i = nearest(river)
level, width = river[i, 2], river[i, 3]
pool = np.hypot(X - POOL[0], (Z - POOL[1])) - POOL[2]
wobble = noise(3.5, 1) * 0.35 + noise(9, 2) * 0.5
out = np.minimum(d - width, pool) + wobble  # meters outside the waterline
du, iu = nearest(upper)
outu = du - upper[iu, 3] + wobble * 0.5

# Meadow, rising into hills away from the river.
flat = level + 0.95 + noise(14, 3) * 0.22 + noise(5, 4) * 0.05
far = np.clip(d - 24, 0, None)
hills = smooth(0, 70, far) * (13 + 4 * noise(26, 5)) + smooth(8, 60, far) * noise(11, 6) * 0.9
edge = np.maximum(np.abs(X) - 84, np.maximum(Z - 44, 0))
hills = np.maximum(hills, 0) + smooth(0, 44, edge) * 7


def level_out(h, x, z, r, to):
    """Makes a circle nearly flat."""
    w = 1 - smooth(0.55, 1.25, np.hypot(X - x, Z - z) / r)
    return h * (1 - w) + (to + noise(6, 9) * 0.08) * w


land = gaussian_filter(flat + hills, 5) + noise(5, 4) * 0.05
land = level_out(land, -51, -3, 17, 1.9)  # glade
# A first hill at the Lookout. ground_lookout.py gives it its shape.
qx, qz = X - 50, Z - 3
r = np.hypot(np.where(qx < 0, qx * 1.35, qx * 0.72), qz * 0.9)
land = np.maximum(land, land * 0.35 + 9.2 * (1 - smooth(6.5, 20, r + noise(5, 12) * 0.8)))
# Cliff with the plateau behind it.
dx = np.abs(X - FALL[0])
line = FALL[1] + 24 * (1 - np.exp(-((dx / 40) ** 2))) + (noise(7, 7) * 1.1 + noise(14, 27) * 2.2) * smooth(8, 22, dx)
steep = 2.6 + 46 * smooth(52, 104, dx)
top = (
    CLIFF * (1 - 0.18 * smooth(30, 100, dx))
    + noise(16, 8) * 0.7 * smooth(6, 30, dx)
    + smooth(0, 60, line - Z) * 5 * smooth(12, 50, dx)
)
up = smooth(0.5, -0.5, (Z - line) / steep)
land = land * (1 - up) + np.maximum(top, land) * up


# Channels.
def carve(h, outside, water, depth, bank):
    """Digs a river bed. `outside` is the distance to the waterline, below 0 in the water."""
    side = water + np.where(outside < 0, -depth * smooth(0, 3.6, -outside), 0.95 * smooth(-0.4, bank, outside))
    w = smooth(bank + 3, bank * 0.5, outside)
    return h * (1 - w) + np.minimum(side, np.maximum(h, side)) * w


bank = 3.4 + 1.2 * noise(12, 13)
bank = np.clip(bank, 2.2, 6)
depth = 1.15 + smooth(2, -6, pool) * 1.3
low = 1 - up
carved = carve(land, out, level, depth, bank)
land = land * (1 - (low > 0.5)) + carved * (low > 0.5)
hu = carve(land, outu, upper[iu, 2], 0.9, 2.5)
land = np.where(up > 0.5, hu, land)
# Trails: a little smoother and lower than what is around them.
path = np.full((N, N), 1e9)
for p in PATHS:
    path = np.minimum(path, nearest(spline(p))[0])
softened = gaussian_filter(land, 2.5)
w = smooth(3.0, 1.0, path) * (out > 3.5) * low
land = land * (1 - w) + (softened - 0.06) * w

# Paint: how much of each texture.
slope = slope_of(land)[2]
above = land - np.where(up > 0.5, upper[iu, 2], level)
near = np.where(up > 0.5, outu, out)
paint = {}
paint[PEBBLES] = smooth(0.62, 0.30, above + noise(2.5, 20) * 0.10) * (near < 9)
paint[ROCK] = smooth(34, 46, slope + noise(3, 21) * 3) * (1 - paint[PEBBLES] * 0.6)
# The foot and the rim of the cliff are rocky too.
paint[ROCK] = np.maximum(
    paint[ROCK], smooth(5.5, 2.0, np.abs(Z - line) + noise(3, 24) * 1.2) * (dx < 70) * (1 - smooth(50, 70, dx))
)
paint[DIRT] = smooth(1.9, 0.9, path + noise(2.2, 22) * 0.35) * (1 - paint[PEBBLES]) * (1 - paint[ROCK])
paint[GRASS] = np.clip(1 - sum(paint.values()), 0, 1)
control = pack(paint)
