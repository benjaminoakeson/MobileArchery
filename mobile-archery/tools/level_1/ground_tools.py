"""What the ground scripts share: the grid, smooth lines, noise and the paint format.

All maps are 512 x 512 points, 1 m apart. World x, z is column - 256, row - 256.
"""

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N = 512
Z, X = np.mgrid[0:N, 0:N].astype(float) - 256
POINTS = np.c_[X.ravel(), Z.ravel()]
# The numbers of the textures in terrain/textures.tres.
GRASS, DIRT, ROCK, PEBBLES = 0, 4, 5, 8


def smooth(a, b, v):
    """0 at a, 1 at b, with a soft start and end. a may be larger than b."""
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(size, seed):
    """Soft bumps about `size` meters wide. The same seed always gives the same bumps."""
    f = gaussian_filter(np.random.default_rng(seed).standard_normal((N, N)), size, mode="wrap")
    return f / f.std()


def spline(points, step=0.25):
    """A smooth line through the points. Further values, such as heights, are smoothed along with x and z."""
    p = np.array(points, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    return CubicSpline(t, p)(np.arange(0, t[-1], step))


def nearest(line):
    """For every point of the map: how far the line is, and which of its points is closest."""
    d, i = cKDTree(line[:, :2]).query(POINTS)
    return d.reshape(N, N), i.reshape(N, N)


def slope_of(land):
    """Gradients and the steepness in degrees."""
    gz, gx = np.gradient(land)
    return gx, gz, np.degrees(np.arctan(np.hypot(gx, gz)))


def pack(paint):
    """Turns shares per texture into Terrain3D's control map, which keeps the two strongest textures."""
    ids = np.array(list(paint))
    w = np.stack([paint[n] for n in ids])
    order = np.argsort(-w, 0)
    a = np.take_along_axis(w, order[:1], 0)[0]
    b = np.take_along_axis(w, order[1:2], 0)[0]
    base, over = ids[order[0]].astype(np.uint32), ids[order[1]].astype(np.uint32)
    blend = np.round(b / np.maximum(a + b, 1e-6) * 255).astype(np.uint32)
    return (base << 27) | (over << 22) | (blend << 14)


def unpack(control):
    """The opposite of pack()."""
    base, over, w = control >> 27, (control >> 22) & 31, ((control >> 14) & 255) / 255
    return {n: (base == n) * (1 - w) + (over == n) * w for n in (GRASS, DIRT, ROCK, PEBBLES)}
