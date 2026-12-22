"""Groomed snow with a classic ski track, for the App Store images.

The snow is a height map: soft undulation, the fine ridges a groomer leaves,
two parallel grooves, and grain. It is lit by a low sun,
so everything you see is light and shadow on the surface rather than drawing.
Needs NumPy and SciPy.
"""

import numpy as np
from scipy import ndimage
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree

# Real measures, in centimetres.
GROOVE_APART = 20.0
GROOVE_WIDTH = 6.6
GROOVE_DEPTH = 2.9
RIDGE_APART = 2.3
LANE_HALF = 58.0

LIT = np.array([252, 253, 255], np.float32)
BODY = np.array([231, 237, 246], np.float32)
SHADE = np.array([163, 184, 216], np.float32)


def noise(size, window, scale, rng):
    """Smooth random values about 0, features roughly `scale` pixels across.

    Cut from a field covering all of `size`, so neighbouring windows meet."""
    x0, y0, x1, y1 = window
    coarse = rng.standard_normal((int(size[1] / scale) + 5, int(size[0] / scale) + 5)).astype(np.float32)
    ys = (np.arange(y0, y1) / scale + 1.5).astype(np.float32)
    xs = (np.arange(x0, x1) / scale + 1.5).astype(np.float32)
    rows = ndimage.map_coordinates(coarse, np.meshgrid(ys, np.arange(coarse.shape[1]), indexing="ij"), order=3)
    return ndimage.map_coordinates(rows, np.meshgrid(np.arange(len(ys)), xs, indexing="ij"), order=3)


def smooth_path(knots, step=6.0):
    """A dense, even polyline through the knots."""
    knots = np.asarray(knots, np.float64)
    t = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(knots, axis=0).T))])
    curve = CubicSpline(t, knots)(np.linspace(0, t[-1], 6000))
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(curve, axis=0).T))])
    even = np.arange(0, along[-1], step)
    return np.column_stack([np.interp(even, along, curve[:, i]) for i in (0, 1)])


def distance_across(window, path, coarse=6):
    """Signed distance from the track's centre line."""
    x0, y0, x1, y1 = window
    h, w = y1 - y0, x1 - x0
    ys, xs = np.mgrid[y0 : y1 + coarse : coarse, x0 : x1 + coarse : coarse].astype(np.float32)
    tangent = np.gradient(path, axis=0)
    tangent /= np.hypot(*tangent.T)[:, None]
    _, nearest = cKDTree(path).query(np.column_stack([xs.ravel(), ys.ravel()]), workers=4)
    dx, dy = xs.ravel() - path[nearest, 0], ys.ravel() - path[nearest, 1]
    across = (dx * -tangent[nearest, 1] + dy * tangent[nearest, 0]).reshape(xs.shape)
    grid = np.meshgrid(np.arange(h) / coarse, np.arange(w) / coarse, indexing="ij")
    return ndimage.map_coordinates(across, grid, order=1).astype(np.float32)


def ramp(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def groomed_height(across, wobble, detail=1.0):
    """Height in cm for points `across` cm from the track's centre line."""
    d = across + wobble * 0.35
    lane = 1 - ramp(np.abs(d), LANE_HALF - 5, LANE_HALF + 4)
    ridges = np.cos(2 * np.pi * d / RIDGE_APART) * 0.17 * detail

    height = np.zeros_like(d)
    quiet = np.ones_like(d)
    for side in (-1, 1):
        g = np.abs(d - side * GROOVE_APART / 2)
        half = GROOVE_WIDTH / 2
        inside = 1 - ramp(g, half - 0.75, half + 0.55)
        height -= GROOVE_DEPTH * inside
        # The snow pressed up along the edge, and the ridge the ski's own groove leaves.
        height += 0.16 * np.exp(-(((g - half - 1.0) / 0.8) ** 2))
        height += 0.16 * np.exp(-((g / 0.42) ** 2)) * detail
        quiet *= 1 - (1 - ramp(g, half + 0.4, half + 2.2))
    height += ridges * lane * quiet
    height -= 0.9 * lane
    return height


def light(height, px_per_cm, sun=(-0.80, -0.60), low=0.42):
    """Shade a height map (cm) with a low sun and the sky's blue in the hollows."""
    gy, gx = np.gradient(height * px_per_cm)
    norm = np.sqrt(gx * gx + gy * gy + 1)
    direct = (-(gx * sun[0] + gy * sun[1]) + low) / norm / np.sqrt(low * low + 1)
    hollow = ndimage.gaussian_filter(height, 3.2 * px_per_cm) - height
    flat = low / np.sqrt(low * low + 1)
    return 0.70 + (direct - flat) * 0.62 - np.clip(hollow, 0, None) * 0.075


def tint(value):
    """0 is deep shade, 0.7 the open surface, 1 the brightest crest."""
    value = np.clip(value, 0, 1)[..., None]
    low, high = value / 0.70, (value - 0.70) / 0.30
    return np.where(value < 0.70, SHADE + (BODY - SHADE) * low, BODY + (LIT - BODY) * high)


def from_above(size, knots, px_per_cm, window=None, seed=3, detail=1.0):
    """Snow seen straight from above, as an RGB array.

    `knots` is the track's route in pixels. `window` (x0, y0, x1, y1) renders
    only that part of `size`; parts rendered one by one fit together. `detail`
    below 1 softens the groomer's fine ridges, for small or busy images."""
    w, h = size
    x0, y0, x1, y1 = window or (0, 0, w, h)
    edge = int(12 * px_per_cm)
    wide = (x0 - edge, y0 - edge, x1 + edge, y1 + edge)
    rng = np.random.default_rng(seed)
    wobble = noise((w + 2 * edge, h + 2 * edge), wide, 90 * px_per_cm, rng)
    swell = noise((w + 2 * edge, h + 2 * edge), wide, 60 * px_per_cm, rng)
    lumps = noise((w + 2 * edge, h + 2 * edge), wide, 7 * px_per_cm, rng)
    height = groomed_height(distance_across(wide, smooth_path(knots)) / px_per_cm, wobble, detail)
    height += swell * 1.3 + lumps * 0.09
    grain = np.random.default_rng([seed, x0]).standard_normal(height.shape).astype(np.float32)
    height += ndimage.gaussian_filter(grain, 1.1) * 0.055 * 7.5 / px_per_cm
    shaded = light(height, px_per_cm)[edge:-edge, edge:-edge]
    return np.clip(tint(shaded), 0, 255).astype(np.uint8)
