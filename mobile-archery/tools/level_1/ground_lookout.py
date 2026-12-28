"""The Lookout hill: a flat top, steep in the west and north where crags stand, and a slope with a path in the south."""

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter

import ground_forest as forest
from ground_tools import DIRT, GRASS, POINTS, ROCK, X, Z, nearest, noise, pack, slope_of, smooth, spline

TOP = 9.4
# x, z and how far the side of the hill reaches out there.
RIM = [
    (45.4, 2.5, 2.0),
    (44.9, -1.5, 2.0),
    (46.0, -5.5, 2.0),
    (49.5, -8.6, 2.0),
    (54.0, -9.6, 2.4),
    (58.5, -8.6, 6.5),
    (61.2, -4.5, 12.0),
    (61.0, 1.0, 14.0),
    (59.0, 6.0, 14.0),
    (55.0, 8.6, 14.0),
    (50.5, 8.8, 13.0),
    (47.2, 7.4, 8.5),
    (45.8, 5.2, 3.6),
]
# The crags stand this far in front of the rim.
FRONT = 2.3
# The path up the hill, x, z
PATH = [(33.6, 15.5), (37.5, 19.6), (43.5, 21.4), (50, 20.6), (55.5, 17.6), (59.2, 12.6), (58.4, 7.2), (54.6, 4.6), (50.8, 3.6)]


def loop(points, step=0.25):
    """A smooth closed line."""
    p = np.array(points + points[:1], float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    at = np.arange(0, t[-1], step)
    return np.c_[CubicSpline(t, p[:, :2], bc_type="periodic")(at), np.interp(at, t, p[:, 2])]


rim = loop(RIM)
way = np.roll(rim[:, :2], -1, 0) - np.roll(rim[:, :2], 1, 0)
way /= np.hypot(*way.T)[:, None]
outward = np.c_[way[:, 1], -way[:, 0]]
middle = rim[:, :2].mean(0)
if ((rim[:, :2] - middle) * outward).sum() < 0:
    outward = -outward


def apply(land, control):
    """Returns the land and the paint with the hill, and the new steepness."""
    d, i = nearest(rim)
    side = ((POINTS - rim[i.ravel(), :2]) * outward[i.ravel()]).sum(1).reshape(X.shape)
    out = np.where(side > 0, d, -d)
    # What the land would be like without the hill: between its north and its south side.
    a, b = -19, 25
    ia, ib = a + 256, b + 256
    t = np.clip((Z - a) / (b - a), 0, 1)
    t = t * t * (3 - 2 * t)
    plain = land[ia][None] * (1 - t) + land[ib][None] * t
    region = (Z > a) & (Z < b) & (X > 30) & (X < 82)
    fade = smooth(33.5, 37.5, X) * smooth(81, 72, X)
    new = land * (1 - fade) + plain * fade
    reach = gaussian_filter(rim[i, 2], 1.2)
    up = smooth(1, 0, np.clip(out, 0, None) / reach)
    top = TOP + noise(4, 71) * 0.10 - 0.25 * smooth(-4, 0, out)
    hill = new + (np.maximum(top, new) - new) * up
    # The path cuts into the slope. It never climbs faster than it has to.
    p = spline(PATH)
    dp, ip = nearest(p)
    raw = np.array([hill[int(round(z)) + 256, int(round(x)) + 256] for x, z in p])
    along = gaussian_filter(raw, 14, mode="nearest")
    along = np.maximum.accumulate(along)
    along = gaussian_filter(along, 10, mode="nearest")
    along[-8:] = np.linspace(along[-8], raw[-1], 8)
    start = int(8 / 0.25)
    even = np.r_[np.full(start, along[start]), np.linspace(along[start], along[-1], len(along) - start)]
    along = gaussian_filter(along * 0.45 + even * 0.55, 6, mode="nearest")
    w = smooth(4.8, 1.3, dp)
    hill = hill * (1 - w) + (along[ip] - 0.05) * w
    hill = np.where(region, hill, land)
    slope = slope_of(hill)[2]
    # Paint, only where the hill is.
    main = nearest(spline(forest.PATHS[0]))[0]
    paint = {ROCK: smooth(46, 56, slope + noise(3, 21) * 2) * (out < 4) * smooth(5.0, 3.0, rim[i, 2])}
    front = np.abs(out - FRONT) + noise(2.5, 24) * 0.35
    paint[ROCK] = np.maximum(paint[ROCK], smooth(1.9, 0.9, front) * (rim[i, 2] < 3.5))
    paint[DIRT] = np.maximum(
        smooth(1.7, 0.8, dp + noise(2.2, 22) * 0.3), smooth(1.9, 0.9, main + noise(2.2, 22) * 0.35) * (X < 40)
    )
    # Not under the rock that holds the target.
    rock = np.hypot(X - 30, Z - 6.5)
    paint[DIRT] = paint[DIRT] * smooth(1.9, 2.8, rock)
    paint[ROCK] = paint[ROCK] * (1 - paint[DIRT])
    paint[GRASS] = np.clip(1 - paint[ROCK] - paint[DIRT], 0, 1)
    own = pack(paint)
    area = region & (X > 35) & (X < 78) & ((out < 16) | (dp < 5)) & (Z > -17) & (Z < 25)
    # The end of the old path, which went up the steep side.
    area |= region & (dp < 5) & (main > 2.2)
    area |= (rock < 3.5) & (X > 29)
    return hill, np.where(area, own, control).astype(np.uint32), slope
