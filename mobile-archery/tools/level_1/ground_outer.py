"""Everything around the forest. Each feature only changes its own surroundings."""

import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import binary_dilation, gaussian_filter

import ground_forest as forest
from ground_tools import DIRT, GRASS, PEBBLES, ROCK, X, Z, nearest, noise, pack, slope_of, smooth, spline

old = forest.land.copy()
land = old.copy()


def curve(points, step=0.5):
    """x, z and any further values, along a smooth line. Heights never overshoot."""
    p = np.array(points, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    at = np.arange(0, t[-1], step)
    return np.c_[CubicSpline(t, p[:, :2])(at), PchipInterpolator(t, p[:, 2:])(at)] if p.shape[1] > 2 else CubicSpline(t, p)(at)


# --- where things are: x, z, then heights or widths. None takes the height of the ground that is already there.
GORGE = [(141, -84, 9), (138, -104, 9.5), (142, -126, 10), (137, -146, 8)]
GORGE_FLOOR, GORGE_WATER = 1.2, 2.6
CAVE_FLOOR = 19.6
CAVE = [(-141, -139, 4.2), (-144, -128, 4.2), (-151, -112, 9.5), (-149, -97, 4.4), (-143, -85, 4.2)]
CANYON = [
    (60, 116, 12.0, 6),
    (42, 131, 10.4, 6.5),
    (16, 127, 8.4, 6),
    (-10, 134, 6.2, 7),
    (-38, 139, 4.2, 12.5),
    (-64, 131, 2.6, 7),
    (-87, 117, 1.0, 6.5),
]
# They make the ground around them brighter. The same places as the torches in the level.
TORCHES = [(-146.91, -130.87), (-142.4, -114.56), (-159.28, -107.81), (-144.19, -95.69)]
LAKE = (-158, 110, 25)
LAKE_LEVEL = -2.1
RIVER_ON = [(-140, 62), (-150, 74), (-157, 90), (-158, 112)]
FALL_2 = (13, -193, 17.7, 23.8)  # x, z, foot, height
LEDGE = [
    (107, -50.5, None),
    (114, -52, None),
    (123, -58, None),
    (134, -63, 16.4),
    (150, -73, 17.0),
    (157.5, -90, 18.2),
    (158, -112, 19.8),
    (159, -134, 21.2),
    (151, -156, 21.4),
    (128, -166, 21.2),
    (95, -160, 20.6),
    (60, -149, 20.2),
    (28, -140, 19.2),
    (12, -135, 18.6),
    (-7, -134, 18.6),
    (-32, -138, 19.8),
    (-62, -148, 20.0),
    (-90, -152, 19.8),
    (-116, -152, 19.6),
    (-134, -149, 19.6),
    (-141, -139, 19.6),
]
WEST = [
    (-143, -85, 19.6),
    (-141, -72, 19.0),
    (-142, -48, 16.0),
    (-138, -22, 12.4),
    (-132, 0, 9.0),
    (-129, 16, 7.0),
    (-124, 34, 3.4),
    (-119, 48, -0.6),
    (-117.5, 58, -1.1),
]
LAKESIDE = [(-117.5, 72.5, -1.1), (-114, 80, 0.2), (-108, 95, 0.8), (-99, 109, 0.8), (-87, 117, 1.0)]
SOUTH = [(60, 116, 12.0), (64, 101, 13.4), (61.5, 87, None), (60.5, 73, None)]
LINK = [(-112, 16.5, None), (-120, 17.5, None), (-129, 16, 7.0)]


softened = gaussian_filter(old, 2.5)


def path_height(points):
    return [(x, z, softened[int(z) + 256, int(x) + 256] if h is None else h) for x, z, h in points]


PATHS = (
    [curve(path_height(p)) for p in (LEDGE, WEST, LAKESIDE, SOUTH)]
    + [curve([(x, z, y) for x, z, y, _ in CANYON])]
    + [curve(path_height(LINK))]
)
CAVE_LINE = curve(CAVE)
# The whole outer trail, from the ledge around to the south. The Trail node in the level follows the same line.
TRAIL = np.vstack([line[:, :2] for line in (PATHS[0], CAVE_LINE, PATHS[1], PATHS[2], PATHS[4][::-1], PATHS[3])])

# --- mountains all around
edge = -22 * np.log(sum(np.exp(-e / 22) for e in (X + 239, 241 - X, Z + 239, 241 - Z)))


def near(x, z, sx, sz):
    return np.exp(-(((X - x) / sx) ** 2) - ((Z - z) / sz) ** 2)


# Lower at the gorge, the valley and the second waterfall, so that they fit in.
edge = (
    edge - 36 * near(190, -112, 40, 50) - 26 * near(-10, 190, 90, 42) - 8 * near(13, -215, 40, 40) + 8 * near(-200, -10, 50, 60)
)
edge = edge + noise(16, 31) * 4 + noise(34, 32) * 6
p = np.clip((60 - edge) / 46, 0, 1.25)
tall = np.clip(62 + noise(30, 33) * 14, 42, 92)
ribs = 1 - np.abs(noise(15, 34))
ribs2 = 1 - np.abs(noise(6, 35))
rise = tall * p**1.12 + (ribs * 17 + ribs2 * 4.0) * smooth(0.05, 0.55, p) - 16 * smooth(1.0, 1.25, p)
rise = np.maximum(rise, 0)
# Bands of rock with ledges in between.
band = 13.0
k = (rise + noise(20, 36) * 5 * smooth(0, 0.3, p)) / band
stepped = (np.floor(k) + smooth(0.30, 0.92, k - np.floor(k))) * band
rise = np.where(p > 0, rise * 0.42 + np.maximum(stepped, 0) * 0.58, 0)
land = land + rise * smooth(0, 0.12, p)

# --- a ridge that the cave goes through
line = curve([(-200, -108, 30), (-172, -112, 26), (-138, -112, 19), (-120, -110, 9)])
d, i = nearest(line)
ridge = line[i, 2] * smooth(29, 13, d + noise(6, 41) * 1.6) + (1 - np.abs(noise(5, 42))) * 3 * smooth(26, 14, d)
w = smooth(34, 20, d) * smooth(-100, -118, X)
land = land * (1 - w) + np.maximum(land, land * 0.25 + 0.75 * 19.5 + ridge) * w

# --- gorge
g = curve(GORGE)
d, i = nearest(g)
out = d - g[i, 2] + noise(4, 51) * 0.7
side = GORGE_FLOOR + 0.6 * smooth(-6, 0, out) + (noise(4, 52) * 0.25)
land = np.where(out < 6, side + (np.maximum(land, side) - side) * smooth(0.0, 5.0, out), land)

# --- valley of rocks: walls first, then the floor between them
c = curve(CANYON)
dc, ic = nearest(c)
out_c = dc - c[ic, 3] + noise(4, 61) * 0.8
floor = c[ic, 2]
along = np.arange(len(c))[ic] / len(c)
ends = gaussian_filter(smooth(0.0, 0.10, along) * smooth(1.0, 0.90, along), 5)
floor_wide = gaussian_filter(floor, 6)
rim = floor_wide + (16.5 + noise(9, 62) * 2.6 + (1 - np.abs(noise(4, 63))) * 2) * (0.35 + 0.65 * ends)
wall = rim * smooth(26, 12, out_c) + land * (1 - smooth(26, 12, out_c))
land = np.where(out_c < 26, np.maximum(land, wall), land)
bed = floor + 0.5 * smooth(-3.5, 0, out_c) + noise(3, 64) * 0.10
land = np.where(out_c < 5.5, bed + (np.maximum(land, bed) - bed) * smooth(0.2, 4.6, out_c), land)

# --- the second waterfall, out of the northern mountain
fx, fz, foot, fall = FALL_2
dx = np.abs(X - fx)
face = foot + fall * smooth(0.6, -2.6, Z - fz + noise(5, 71) * 0.8 * smooth(5, 12, dx) + 14 * smooth(16, 40, dx))
w = smooth(44, 20, dx) * (Z < fz + 6) * (Z > fz - 30)
land = land * (1 - w) + np.where(Z < fz + 1, np.maximum(face, land * smooth(-2, -9, Z - fz)), np.minimum(land, foot + 3.5)) * w
notch = foot + fall - 1.0 + np.clip(fz - 4 - Z, 0, None) * 0.55
w = smooth(6.5, 3.8, dx) * (Z < fz) * (Z > fz - 40)
land = land * (1 - w) + np.where(Z < fz - 2.6, np.minimum(np.maximum(land, notch), notch), land) * w
# The upper river comes from there.
upper = spline(forest.UPPER)
# Down to z -160 it takes a new way, out of the pool below the waterfall.
UPPER_START = [((13, -193.5), (0, 0), (-0.4, 4.5)), ((5.5, -178), (4.0, -3.6), (-4.0, 3.6)), ((-4, -160), (-0.4, -8), None)]


def bezier(a, b, t):
    p0 = np.array(a[0], float)
    p1 = p0 + a[2]
    p3 = np.array(b[0], float)
    p2 = p3 + b[1]
    t = t[:, None]
    return p0 * (1 - t) ** 3 + 3 * p1 * t * (1 - t) ** 2 + 3 * p2 * t**2 * (1 - t) + p3 * t**3


new_way = np.concatenate([bezier(a, b, np.linspace(0, 1, 60)) for a, b in zip(UPPER_START, UPPER_START[1:])])
rest = upper[upper[:, 1] > -160]
upper = np.r_[np.c_[new_way, np.full(len(new_way), rest[0, 2]), np.full(len(new_way), rest[0, 3])], rest]
du, iu = nearest(upper)
bank_u = du - upper[iu, 3] + (noise(3.5, 1) * 0.35 + noise(9, 2) * 0.5) * 0.5
pool_u = np.hypot(X - fx, Z - (fz + 5)) - 7.5
from_water = np.minimum(bank_u, pool_u)
basin = 18.5 + np.clip(from_water - 9, 0, None) * 0.75 + noise(8, 72) * 0.3
land = np.where((Z > fz + 1) & (Z < -150), np.minimum(land, land + (basin - land) * smooth(-150, -162, Z)), land)
w = smooth(-160, -167, Z) * smooth(22, 13, from_water) * (Z > fz + 1)  # Fills the old way.
land = land * (1 - w) + np.minimum(np.maximum(land, basin), basin) * w
w = smooth(-146, -160, Z) * (Z > fz + 0.5)
land = land * (1 - w) + forest.carve(land, np.minimum(bank_u, pool_u), np.full_like(land, 17.7), 0.95, 2.6) * w

# A stream and a small lake on top, which the second waterfall comes from.
TOP = foot + fall - 0.7
tarn = np.minimum(np.where(Z > -212, dx - 4.4, 99), np.hypot(X - fx, Z + 211) - 6.5) + noise(3.5, 73) * 0.4
upstream = (Z <= -194) & (Z > -234)
land = np.where(upstream & (tarn < 30), np.minimum(land, TOP + 0.8 + np.clip(tarn - 1.4, 0, None) * 2.0), land)
land = np.where(upstream, forest.carve(land, tarn, np.full_like(land, TOP), 0.95, 2.2), land)
w = smooth(5.8, 4.2, dx) * (Z >= -193) * (Z <= -190)
land = land * (1 - w) + np.minimum(land, 16.8) * w

# --- the river goes on into a lake
tail = np.array(forest.river)
keep = tail[tail[:, 0] > -138]
t0 = keep[-1, :2]
way = keep[-1, :2] - keep[-5, :2]
way /= np.hypot(*way)
q = np.array([t0] + RIVER_ON[1:], float)
t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
more = CubicSpline(t, q, bc_type=((1, way), "not-a-knot"))(np.arange(0, t[-1], 0.25))
RIVER_2 = np.r_[keep, np.c_[more, np.interp(np.arange(len(more)), [0, 60], [keep[-1, 2], LAKE_LEVEL]), np.full(len(more), 5.0)]]
dr, ir = nearest(RIVER_2)
wob = noise(3.5, 1) * 0.35 + noise(9, 2) * 0.5
lake = np.hypot(X - LAKE[0], (Z - LAKE[1]) * 0.92) - LAKE[2] + noise(8, 81) * 2.2
water_out = np.minimum(dr - RIVER_2[ir, 3] + wob, lake)
level = np.where(lake < 12, LAKE_LEVEL, RIVER_2[ir, 2])
new_part = smooth(-104, -122, X)
# Low ground around the lake, except where the mountain comes down to it.
flat = LAKE_LEVEL + 1.3 + np.clip(lake, 0, None) * 0.16 + noise(9, 82) * 0.35
w = smooth(30, 8, lake) * smooth(-184, -170, X + lake * 0.3) * smooth(58, 78, Z)
land = land * (1 - w) + np.minimum(land, flat) * w
carved = forest.carve(land, water_out, level, 1.15 + smooth(2, -8, lake) * 1.2, 3.6)
land = np.where(X < -100, land * (1 - new_part) + carved * new_part, land)

# --- trails
trail = np.full(land.shape, 1e9)
for line, inside, outside in zip(PATHS, (2.9, 2.2, 2.2, 2.2, 2.0, 2.0), (2.4, 5.0, 4.0, 5.0, 3.0, 4.0)):
    dp, ip = nearest(line)
    h = line[ip, 2] + noise(3, 91) * 0.05
    w = smooth(inside + outside, inside, dp)
    if line is PATHS[1] or line is PATHS[2]:
        w = w * smooth(0.2, 2.2, np.where(Z > 40, water_out, 99))  # A bridge crosses the river.
    if line is PATHS[3]:
        w = w * smooth(73, 84, Z)  # Follows the old ground where it joins it.
    if line is PATHS[4]:
        w = w * 0.0  # The floor of the valley is already level.
    if line is PATHS[0]:
        # The river cuts through the trail; a bridge crosses it there.
        w = w * smooth(5.0, 7.5, np.abs(X - 2.4) * (Z > -150) + 99 * (Z <= -150))
    land = land * (1 - w) + h * w
    trail = np.minimum(trail, dp)

# --- cave: a trench that the rocks of the cave cover
dk, ik = nearest(CAVE_LINE)
inside = dk - CAVE_LINE[ik, 2]
land = np.where(
    inside < 4.2, CAVE_FLOOR + noise(3, 92) * 0.06 + (np.maximum(land, CAVE_FLOOR) - CAVE_FLOOR) * smooth(2.0, 4.0, inside), land
)
trail = np.minimum(trail, np.where(inside < 0.5, dk, 1e9))

# The forest stays exactly as it was.
core = (np.abs(X) <= 98) & (Z >= -128) & (Z <= 72)
land = np.where(core, old, land)

# --- paint
slope = slope_of(land)[2]
wet_u = np.minimum(bank_u, np.where(Z < -168, pool_u, 1e9))
above = np.where(X < -100, land - level, np.where(Z < -105, land - 17.6, 99))
shore = np.where(X < -100, water_out, np.where(Z < -105, wet_u, 99))
above = np.where(out < 8, np.minimum(above, land - GORGE_WATER), above)
shore = np.where(out < 8, np.minimum(shore, out + 2), shore)
above = np.where(upstream & (tarn < 8), np.minimum(above, land - TOP), above)
shore = np.where(upstream & (tarn < 8), np.minimum(shore, tarn), shore)
paint = {}
paint[PEBBLES] = smooth(0.62, 0.30, above + noise(2.5, 20) * 0.10) * (shore < 9)
paint[ROCK] = smooth(36, 46, slope + noise(3, 21) * 3) * (1 - paint[PEBBLES] * 0.6)
# The cave, with grass below the opening.
paint[ROCK] = np.maximum(paint[ROCK], (inside < 6) * (1 - smooth(3.4, 2.2, np.hypot(X + 151, Z + 113) + noise(2, 25) * 0.5)))
# The foot of the walls in the valley, and bare ground between them.
paint[ROCK] = np.maximum(paint[ROCK], smooth(-1.2, 0.6, out_c + noise(2.5, 22) * 0.9) * (out_c < 6))
paint[ROCK] = np.maximum(paint[ROCK], smooth(-0.12, 0.10, noise(4.5, 26)) * (out_c < 2) * ends)
# The gorge and the mountains.
paint[ROCK] = np.maximum(paint[ROCK], smooth(-0.5, 1.0, out + noise(2.5, 23)) * (out < 7))
paint[ROCK] = np.maximum(paint[ROCK], 0.9 * smooth(46, 70, land + noise(6, 24) * 8) * smooth(18, 30, slope))
paint[DIRT] = (
    smooth(2.1, 1.0, trail + noise(2.2, 22) * 0.35) * (1 - paint[PEBBLES]) * np.where(inside < 3, 1, 1 - paint[ROCK] * 0.7)
)
paint[ROCK] = paint[ROCK] * (1 - paint[DIRT])
paint[GRASS] = np.clip(1 - sum(paint.values()), 0, 1)
changed = binary_dilation(np.abs(land - old) > 1e-4, iterations=2) | (trail < 4)
control = np.where(changed & ~core, pack(paint), forest.control).astype(np.uint32)
