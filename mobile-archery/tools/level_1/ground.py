"""Makes the height, paint and darkness maps of level 1. Run it with `run.sh ground`.

Writes to output/: height.raw, control.raw and color.raw for import_ground.gd, paths.json for the checks,
and map.png, a picture of the whole map from above. It doesn't change the project.
"""

import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

import ground_forest as forest
import ground_lookout as lookout
import ground_outer as outer
import ground_tidy as tidy
from ground_tools import DIRT, GRASS, PEBBLES, ROCK, X, Z, slope_of, smooth, spline, unpack

OUTPUT = Path(__file__).parent / "output"


def level_curve(points, spacing=9.0, detail=60):
    """The line the way the Trail node in the level draws it: a curve through one point about every 9 m."""
    at = np.r_[0, np.cumsum(np.hypot(*np.diff(points, axis=0).T))]
    stops = np.linspace(0, at[-1], round(at[-1] / spacing) + 1)
    p = np.c_[np.interp(stops, at, points[:, 0]), np.interp(stops, at, points[:, 1])]
    ends = np.r_[p[:1], p, p[-1:]]
    handle = (ends[2:] - ends[:-2]) / 6
    t = np.linspace(0, 1, detail, endpoint=False)[None, :, None]
    a, b, c, d = (v[:, None] for v in (p[:-1], p[:-1] + handle[:-1], p[1:] - handle[1:], p[1:]))
    return (a * (1 - t) ** 3 + 3 * b * t * (1 - t) ** 2 + 3 * c * t**2 * (1 - t) + d * t**3).reshape(-1, 2)


def until_trail(line, trail, reach=1.0):
    """The part of a forest path up to where it meets the outer trail."""
    d = cKDTree(trail).query(line)[0]
    middle = np.argmax(d)
    met = np.flatnonzero(d <= reach)
    first, last = met[met < middle], met[met > middle]
    return line[first[-1] if len(first) else 0 : last[0] + 1 if len(last) else len(line)]


def darkness():
    """How dark the ground of the cave is. There are no shadows, so it is painted on."""
    from_end = np.minimum(outer.ik, len(outer.CAVE_LINE) - 1 - outer.ik) * 0.5
    opening = np.clip(1.25 * np.exp(-((X + 151) ** 2 + (Z + 112) ** 2) / 42), 0, 1)
    dark = 0.62 * smooth(1.5, -0.5, outer.inside) * smooth(-1, 11, from_end) * (1 - 0.8 * opening)
    for x, z in outer.TORCHES:
        dark = dark * (1 - 0.6 * np.exp(-((X - x) ** 2 + (Z - z) ** 2) / 14))
    shade = np.clip((1 - dark) * 255, 0, 255).astype(np.uint8)
    return np.dstack([shade, shade, shade, np.full_like(shade, 128)])


def picture(land, control):
    tone = {GRASS: (86, 130, 40), DIRT: (125, 92, 62), ROCK: (120, 120, 118), PEBBLES: (170, 155, 130)}
    look = sum(share[..., None] * np.array(tone[n]) for n, share in unpack(control).items())
    gx, gz, _ = slope_of(land)
    look = look * np.clip(0.85 + (-gx * 0.35 - gz * 0.25), 0.3, 1.6)[..., None]
    wet = (outer.water_out < 1) & (land < outer.level) & (X < -100)
    wet |= (forest.out < 3) & (land < forest.level) & (X >= -100) & (forest.low > 0.5)
    wet |= (outer.from_water < 1) & (land < 17.6) & (Z < -105) & (Z > -195)
    wet |= (outer.out < 1) & (land < outer.GORGE_WATER)
    wet |= outer.upstream & (outer.tarn < 0.5) & (land < outer.TOP)
    look[wet] = look[wet] * 0.3 + np.array((40, 110, 140)) * 0.7
    look[outer.inside < 0] = (60, 40, 70)
    part = slice(256 - 239, 256 + 242)
    return Image.fromarray(np.clip(look[part, part], 0, 255).astype(np.uint8)).resize((1202, 1202), Image.BICUBIC)


if __name__ == "__main__":
    trail = level_curve(outer.TRAIL)
    land, control, slope = lookout.apply(outer.land, outer.control)
    control = tidy.apply(control, slope, np.where(outer.core, forest.near, outer.shore), trail)
    OUTPUT.mkdir(exist_ok=True)
    land.astype("<f4").tofile(OUTPUT / "height.raw")
    control.astype("<u4").tofile(OUTPUT / "control.raw")
    darkness().tofile(OUTPUT / "color.raw")
    paths = {f"Forest{n + 1}": until_trail(spline(p), trail) for n, p in enumerate(forest.PATHS[:4])}
    paths["LookoutPath"] = spline(lookout.PATH)
    paths["Trail"] = trail
    (OUTPUT / "paths.json").write_text(json.dumps({name: line[::5].round(2).tolist() for name, line in paths.items()}))
    picture(land, control).save(OUTPUT / "map.png")
    print(f"heights from {land.min():.1f} to {land.max():.1f} m, written to {OUTPUT}")
