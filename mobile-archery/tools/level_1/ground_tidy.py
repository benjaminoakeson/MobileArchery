"""Closes gaps in the paths and removes stray specks of rock and pebbles."""

import numpy as np
from scipy.ndimage import label
from scipy.spatial import cKDTree

import ground_forest as forest
from ground_tools import DIRT, GRASS, PEBBLES, ROCK, X, Z, nearest, noise, pack, smooth, spline, unpack


def apply(control, slope, near_water, trail_line):
    """Returns the tidied paint. near_water is the distance to the waterline."""
    paint = unpack(control)
    change = np.zeros(X.shape, bool)
    # The old paths go on until they meet the trail.
    tree = cKDTree(trail_line)
    lines = []
    for p, x0 in ((forest.PATHS[2], -97), (forest.PATHS[3], 78)):
        c = spline(p)[:, :2]
        k = np.argmax(c[:, 0] < x0 if x0 < 0 else c[:, 0] > x0)
        rest = c[k:]
        d = tree.query(rest)[0]
        end = np.argmin(d) if d.min() > 1.0 else np.argmax(d <= 1.0)
        print("joint from", rest[0].round(1), "to", rest[end].round(1), "distance to the trail there", d[end].round(1))
        lines.append(rest[: end + 1])
        if d[end] > 1.0:
            q = trail_line[tree.query(rest[end])[1]]
            lines.append(np.linspace(rest[end], q, 40))
    c = spline(forest.PATHS[2])[:, :2]
    lines.append(c[np.abs(c[:, 1] + 41.5) < 6])  # by the bridge
    dist = nearest(np.vstack(lines))[0]
    trail_d = nearest(trail_line)[0]
    dirt = smooth(2.0, 0.95, dist + noise(2.2, 22) * 0.3) * (near_water > 1.0)
    # On bare rock the trail is worn in, but some rock shows.
    worn = smooth(1.9, 0.9, trail_d + noise(2.2, 22) * 0.35) * (near_water > 1.0) * (1 - 0.32 * paint[ROCK]) * (trail_d < 3)
    dirt = np.maximum(dirt, np.where(paint[ROCK] > 0.05, worn, 0))
    m = dirt > paint[DIRT] + 0.02
    rest = 1 - np.where(m, dirt, paint[DIRT])
    other = np.maximum(paint[GRASS] + paint[ROCK] + paint[PEBBLES], 1e-6)
    for n in (GRASS, ROCK, PEBBLES):
        paint[n] = np.where(m, paint[n] / other * rest, paint[n])
    paint[DIRT] = np.where(m, dirt, paint[DIRT])
    change |= m
    # Specks: small patches of pebbles away from water, and of rock on ground that isn't steep.
    for kind, ok in ((PEBBLES, near_water < 1.5), (ROCK, slope > 33)):
        parts, count = label(paint[kind] > 0.02)
        sizes = np.bincount(parts.ravel(), minlength=count + 1)
        fine = np.bincount(parts.ravel(), weights=ok.ravel(), minlength=count + 1) > 0
        gone = [i for i in range(1, count + 1) if not fine[i] and sizes[i] < (400 if kind == PEBBLES else 60)]
        inmap = (np.abs(X) < 235) & (np.abs(Z) < 235)
        for i in gone:
            q = parts == i
            if (q & inmap).any() and sizes[i] > 8:
                print("speck", "pebbles" if kind == PEBBLES else "rock", sizes[i], "m2 at", int(X[q].mean()), int(Z[q].mean()))
        q = np.isin(parts, gone)
        paint[GRASS] = np.where(q, paint[GRASS] + paint[kind], paint[GRASS])
        paint[kind] = np.where(q, 0, paint[kind])
        change |= q
    return np.where(change, pack(paint), control).astype(np.uint32)
