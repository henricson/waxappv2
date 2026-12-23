"""A groomed ski trail through snowy spruces, seen from a drone, for the App Store images.

Everything is built as real geometry, in metres, and lit by a path tracer
(pathtrace.swift) with a low sun and a blue sky. x runs right in the image, z
down it, and y up from the snow. The camera leans a little so trees and skiers
show some height. Needs NumPy and SciPy, and a Mac with Metal ray tracing.
"""

import json
import pathlib
import subprocess

import numpy as np
from scipy import ndimage

from snow import noise, ramp, smooth_path
from scipy.spatial import cKDTree

HERE = pathlib.Path(__file__).resolve().parent
TILT = np.radians(13)
SUN_HEIGHT, SUN_FROM = np.radians(36), np.array([-0.80, -0.60])
TRAIL_HALF = 1.75
TRACK_AT, GROOVE_APART, GROOVE_WIDTH = 0.92, 0.21, 0.068
SNOW, NEEDLE = 1.0, 2.0  # how the tracer treats a surface; 0 is anything else


# --- Meshes: (points, normals, colours, kinds, triangles)

def mesh(points, faces, color, kind=0.0, normals=None):
    points = np.asarray(points, np.float32).reshape(-1, 3)
    faces = np.asarray(faces, np.int64).reshape(-1, 3)
    if normals is None:
        a, b, c = (points[faces[:, i]] for i in range(3))
        flat = np.cross(b - a, c - a)
        normals = np.zeros_like(points)
        for i in range(3):
            for k in range(3):
                normals[:, k] += np.bincount(faces[:, i], flat[:, k], len(points))
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    return (points, np.asarray(normals, np.float32), np.broadcast_to(np.asarray(color, np.float32), points.shape),
            np.full(len(points), kind, np.float32), faces)


def join(parts):
    start = np.cumsum([0] + [len(p[0]) for p in parts[:-1]])
    return tuple(np.concatenate([p[i] for p in parts]) for i in range(4)) + (
        np.concatenate([p[4] + s for p, s in zip(parts, start)]),)


def grid_faces(rows, cols):
    i = np.arange(rows * cols).reshape(rows, cols)
    a, b, c, d = i[:-1, :-1], i[:-1, 1:], i[1:, :-1], i[1:, 1:]
    return np.concatenate([np.stack([a, c, b], -1).reshape(-1, 3), np.stack([b, c, d], -1).reshape(-1, 3)])


# --- Spruce

def spruce(seed, tall, wide, snow=0.6):
    """Whorls of drooping branches with side twigs and needles, under a load of snow."""
    rng = np.random.default_rng(seed)
    twigs, loads = [], []
    lean = rng.normal(0, 0.012, 2)
    heights = np.arange(0.22, tall - 0.10, 0.155) + rng.normal(0, 0.02, len(np.arange(0.22, tall - 0.10, 0.155)))
    turn = 0.0
    for level in heights:
        share = 1 - level / tall
        reach = wide * share ** 0.86 + 0.06
        count = int(rng.integers(5, 8))
        turn += rng.uniform(0.3, 0.9)
        for k in range(count):
            angle = turn + 2 * np.pi * k / count + rng.normal(0, 0.10)
            length = reach * rng.uniform(0.66, 1.18)
            rise, sag = 0.34 - 0.30 * share + rng.normal(0, 0.05), 0.42 * share + 0.16 + rng.normal(0, 0.05)
            out, side = np.array([np.cos(angle), 0, np.sin(angle)]), np.array([-np.sin(angle), 0, np.cos(angle)])
            bend = rng.normal(0, 0.10)

            def along(u, v=0.0, out=out, side=side, length=length, level=level, rise=rise, sag=sag, bend=bend):
                u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float))
                drop = level + length * (rise * u - sag * u * u) - 0.35 * np.abs(v)
                p = out * (u * length)[..., None] + side * (v + bend * length * u * u)[..., None]
                p[..., 1] = drop
                p[..., 0] += lean[0] * drop
                p[..., 2] += lean[1] * drop
                return p

            half = lambda u, length=length: 0.40 * length * (np.clip(1.02 - u, 0, 1) ** 0.75) * ramp(u, -0.10, 0.30) + 0.035

            # Side twigs, swept forward, each a line of needles; the branch itself ends in one.
            u0 = np.arange(0.10, 1.0, 0.022 / length)
            u0 = u0 + rng.normal(0, 0.006, len(u0))
            hand = np.where(np.arange(len(u0)) % 2, 1.0, -1.0)
            size = half(u0) * rng.uniform(0.75, 1.15, len(u0))
            starts, ends = along(u0), along(np.minimum(u0 + size * 0.75 / length, 1.10), hand * size)
            ends[:, 1] -= 0.10 * size + rng.uniform(0, 0.02, len(u0))
            twigs.append(np.stack([starts, ends], 1))
            twigs.append(np.stack([along([0.0, 0.5]), along([0.5, 1.06])], 1))

            # Snow lies in a lumpy strip along the branch, wider where it is flat.
            if rng.random() < 0.30 - 0.25 * snow:
                continue
            rows, cols = max(12, int(length / 0.030)), 13
            u = np.linspace(rng.uniform(0.0, 0.12), rng.uniform(0.74, 0.97), rows)
            s = np.linspace(-1, 1, cols)
            # Clumps of a hand's width, with needles showing where it has slid off.
            clump = lambda reach: ndimage.gaussian_filter1d(rng.standard_normal((2, rows)), reach, axis=1) * np.sqrt(3.5 * reach)
            edge = np.clip(0.95 + 0.30 * clump(1.6) + 0.22 * clump(4.0), 0.10, 1.5)
            t = np.linspace(0, 1, rows)
            cover = (half(u) * 0.55 + 0.030 + 0.03 * share) * rng.uniform(0.55, 1.25) * (0.65 + 0.6 * snow)
            cover *= np.clip(1 - np.abs(2 * t - 1) ** 3.2, 0, 1) ** 0.5
            v = np.where(s < 0, edge[0][:, None], edge[1][:, None]) * cover[:, None] * s
            lumps = ndimage.gaussian_filter(rng.standard_normal((rows, cols)), 1.7) * 6.0
            deep = np.clip(0.040 + 0.030 * share + 0.013 * lumps, 0.012, None) * np.clip(cover[:, None] / 0.05, 0, 1)
            deep = deep * np.clip(1 - s**4, 0, 1) ** 0.7
            p = along(u[:, None], v)
            p[..., 1] += deep + 0.012
            p[..., 1] -= 0.03 * (np.abs(s) > 0.99)
            loads.append(mesh(p, grid_faces(rows, cols), (0.86, 0.885, 0.92)))
    twigs = np.concatenate(twigs)

    # Needles: thin blades all round each twig.
    span = np.linalg.norm(twigs[:, 1] - twigs[:, 0], axis=1)
    count = np.maximum((span / 0.0048).astype(int), 3)
    which = np.repeat(np.arange(len(twigs)), count)
    n = len(which)
    t = rng.random(n)
    way = (twigs[:, 1] - twigs[:, 0])[which] / span[which][:, None]
    root = twigs[which, 0] + (twigs[which, 1] - twigs[which, 0]) * t[:, None]
    spread = rng.standard_normal((n, 3))
    spread -= way * np.sum(spread * way, 1, keepdims=True)
    spread /= np.linalg.norm(spread, axis=1, keepdims=True)
    tip = root + (way * 0.75 + spread * 0.75) * rng.uniform(0.016, 0.030, n)[:, None]
    broad = np.cross(way, spread) * 0.0040
    points = np.stack([root - broad, root + broad, tip], 1).reshape(-1, 3)
    shade = rng.uniform(0.6, 1.35, n)[:, None] * np.array([0.052, 0.088, 0.040])
    normal = np.repeat(spread * 0.8 + [0, 0.6, 0], 3, 0)
    normal /= np.linalg.norm(normal, axis=1, keepdims=True)
    needles = (points.astype(np.float32), normal.astype(np.float32), np.repeat(shade, 3, 0).astype(np.float32),
               np.full(n * 3, NEEDLE, np.float32), np.arange(n * 3).reshape(-1, 3))
    # A soft cap on the leader.
    cap = blob([(np.array([lean[0] * h, h, lean[1] * h]), r) for h, r in ((tall - 0.05, 0.045), (tall - 0.16, 0.075), (tall - 0.30, 0.10))],
               0.018, 0.05, (0.87, 0.89, 0.925), rng)
    return join([needles, cap] + loads)


# --- Smooth solids, from distance fields

def surface(field, origin, cell):
    """Surface nets: one point per cell the surface crosses, joined into quads."""
    inside = field < 0
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    size = np.array(field.shape) - 1
    cut = lambda f, c: f[c[0] : c[0] + size[0], c[1] : c[1] + size[1], c[2] : c[2] + size[2]]
    filled = sum(cut(inside, c).astype(np.int8) for c in corners)
    crossed = (filled > 0) & (filled < 8)
    total, hits = np.zeros((*size, 3), np.float32), np.zeros(size, np.float32)
    for a in corners:
        for axis in range(3):
            if a[axis]:
                continue
            b = tuple(1 if i == axis else a[i] for i in range(3))
            fa, fb = cut(field, a), cut(field, b)
            cross = (fa < 0) != (fb < 0)
            t = np.where(cross, fa / np.where(cross, fa - fb, 1), 0)
            for i in range(3):
                total[..., i] += cross * (a[i] + (t if i == axis else 0))
            hits += cross
    index = np.full(size, -1)
    index[crossed] = np.arange(crossed.sum())
    points = (np.argwhere(crossed) + total[crossed] / hits[crossed][:, None]) * cell + origin
    faces = []
    for axis in range(3):
        o1, o2 = [i for i in range(3) if i != axis]
        head = [slice(1, -1)] * 3
        head[axis] = slice(0, -1)
        here = inside[tuple(head)]
        head[axis] = slice(1, None)
        there = inside[tuple(head)]
        at = np.argwhere(here != there)
        flip = here[tuple(at.T)]
        base = at.copy()
        base[:, o1] += 1
        base[:, o2] += 1
        def cell_index(d1, d2):
            p = base.copy()
            p[:, o1] -= d1
            p[:, o2] -= d2
            return index[tuple(p.T)]
        q = np.stack([cell_index(0, 0), cell_index(1, 0), cell_index(1, 1), cell_index(0, 1)], 1)
        turned = flip if axis != 1 else ~flip
        q[~turned] = q[~turned][:, ::-1]
        q = q[(q >= 0).all(1)]
        faces += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return points, np.concatenate(faces)


def limb(p, a, b, ra, rb):
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def solid(limbs, cell, soft, rough=0.0, rng=None):
    """Tapered limbs (from, to, radius, radius, colour) melted together."""
    ends = np.array([e for l in limbs for e in l[:2]], np.float32)
    fat = max(max(l[2:4]) for l in limbs) + 3 * cell
    low = ends.min(0) - fat
    shape = np.ceil((ends.max(0) + fat - low) / cell).astype(int) + 1
    p = np.stack(np.meshgrid(*[np.arange(n) * cell + o for n, o in zip(shape, low)], indexing="ij"), -1).astype(np.float32)
    field = None
    for l in limbs:
        d = limb(p, *l[:4])
        if field is None:
            field = d
        else:
            h = np.clip(0.5 + 0.5 * (field - d) / soft, 0, 1)
            field = field * (1 - h) + d * h - soft * h * (1 - h)
    if rough:
        field = field + ndimage.gaussian_filter(rng.standard_normal(field.shape).astype(np.float32), 2.2) * rough * 9
    points, faces = surface(field, low, cell)
    each = np.stack([limb(points.astype(np.float32), *l[:4]) for l in limbs])
    colors = np.array([l[4] for l in limbs], np.float32)[each.argmin(0)]
    made = mesh(points, faces, (1, 1, 1))
    return made[0], made[1], colors, made[3], made[4]


def blob(balls, cell, soft, color, rng):
    return solid([(c, c + 1e-4, r, r, color) for c, r in balls], cell, soft, 0.004, rng)


def bar(a, b, width, thick, color, up=(0, 1, 0)):
    """A flat bar from a to b: skis, straps, planks."""
    a, b, up = (np.asarray(v, float) for v in (a, b, up))
    way = (b - a) / np.linalg.norm(b - a)
    side = np.cross(way, up)
    side /= np.linalg.norm(side)
    lift = np.cross(side, way)
    c = [e + side * s * width / 2 + lift * t * thick / 2 for e in (a, b) for s in (-1, 1) for t in (-1, 1)]
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    points = np.array([c[i] for q in quads for i in q])
    faces = [(4 * i + x, 4 * i + y, 4 * i + z) for i in range(6) for x, y, z in ((0, 1, 2), (0, 2, 3))]
    return mesh(points, faces, color)


# --- Skiers, mid-stride in the diagonal stride, heading along +x

SKIN, DARK = (0.52, 0.33, 0.24), (0.025, 0.027, 0.034)


def skier(jacket, trousers, hat, skis, trim, pack=None, flip=1, reach=1.0, seed=0):
    rng = np.random.default_rng(seed)
    f = lambda x, y, z: np.array([x, y, z * flip])
    hip, chest, neck = f(-0.03, 0.90, 0), f(0.30, 1.24, 0), f(0.40, 1.36, 0)
    front_knee, front_ankle, front_toe = f(0.30, 0.50, 0.105), f(0.14 * reach, 0.13, 0.105), f(0.36 * reach, 0.075, 0.105)
    back_knee, back_ankle, back_toe = f(-0.24, 0.52, -0.105), f(-0.70 * reach, 0.35, -0.105), f(-0.56 * reach, 0.16, -0.105)
    near_elbow, near_hand = f(0.60, 1.05, -0.27), f(0.86, 1.13, -0.22)
    far_elbow, far_hand = f(-0.03, 1.04, 0.31), f(-0.36, 0.95, 0.30)
    body = solid([
        (hip, chest, 0.135, 0.15, jacket), (f(0.27, 1.23, -0.13), f(0.27, 1.23, 0.13), 0.105, 0.105, jacket),
        (chest, neck, 0.10, 0.065, jacket),
        (f(0.29, 1.25, -0.17), near_elbow, 0.074, 0.056, jacket), (near_elbow, near_hand, 0.056, 0.042, jacket),
        (f(0.25, 1.24, 0.17), far_elbow, 0.074, 0.056, jacket), (far_elbow, far_hand, 0.056, 0.042, jacket),
        (f(-0.04, 0.88, 0.07), front_knee, 0.115, 0.072, trousers), (front_knee, front_ankle, 0.070, 0.050, trousers),
        (f(-0.06, 0.88, -0.07), back_knee, 0.115, 0.072, trousers), (back_knee, back_ankle, 0.070, 0.050, trousers),
    ], 0.011, 0.040, 0.0030, rng)
    # Folds across the sleeves and legs, side panels and a pale stripe over the shoulders.
    points, normals, colors, kinds, faces = body
    cloth = np.sin(points @ np.array([38.0, 21.0, 9.0]) + 2.2 * np.sin(points @ np.array([9.0, -14.0, 23.0])))
    points = points + normals * (cloth * 0.0032)[:, None]
    colors = colors * (0.90 + 0.10 * cloth[:, None])
    top = np.abs(colors - np.array(jacket)).sum(1) < np.abs(colors - np.array(trousers)).sum(1)
    side = np.abs(points[:, 2]) - 0.105 - 0.03 * np.clip(points[:, 0], 0, 1)
    torso = top & (points[:, 0] > -0.15) & (points[:, 0] < 0.34) & (points[:, 1] > 0.80)
    colors[torso & (side > 0) & (side < 0.05)] = np.array(trim) * 0.9
    body = mesh(points, faces, (1, 1, 1))
    body = (body[0], body[1], colors.astype(np.float32), body[3], body[4])
    head = solid([
        (f(0.50, 1.47, 0), f(0.47, 1.52, 0), 0.098, 0.100, hat), (f(0.545, 1.42, 0), f(0.55, 1.40, 0), 0.080, 0.070, SKIN),
    ], 0.012, 0.012)
    ends = solid([
        (near_hand, near_hand + f(0.05, 0.0, 0), 0.050, 0.046, DARK), (far_hand, far_hand + f(-0.03, -0.03, 0), 0.050, 0.046, DARK),
        (front_ankle, front_toe, 0.058, 0.044, DARK), (back_ankle, back_toe, 0.058, 0.044, DARK),
    ], 0.012, 0.01)
    parts = [body, head, ends]
    for toe, lift in ((front_toe, 0.0), (back_toe, 0.13)):
        z, y = toe[2], toe[1] - 0.060
        way = np.array([np.cos(lift), -np.sin(lift), 0])
        at = np.array([toe[0], y, z])
        tail, tip = at - way * 0.92, at + way * 0.86
        parts += [bar(tail, tip, 0.046, 0.016, skis),
                  bar(at - way * 0.10, at + way * 0.20, 0.048, 0.022, DARK),
                  bar(tip, tip + way * 0.10 + [0, 0.030, 0], 0.042, 0.010, skis),
                  bar(tip + way * 0.10 + [0, 0.030, 0], tip + way * 0.17 + [0, 0.085, 0], 0.028, 0.008, skis)]
    for hand, foot in ((near_hand, f(0.42, 0.0, -0.30)), (far_hand, f(-1.36, 0.30, 0.36))):
        way = (foot - hand) / np.linalg.norm(foot - hand)
        parts += [solid([(hand - way * 0.10, foot, 0.0095, 0.007, (0.05, 0.05, 0.055))], 0.006, 0.004),
                  solid([(foot - way * 0.05, foot - way * 0.045, 0.024, 0.024, (0.05, 0.05, 0.055))], 0.007, 0.004)]
    if pack:
        parts.append(solid([(f(0.02, 1.14, -0.05), f(0.20, 1.35, -0.05), 0.105, 0.095, pack),
                            (f(0.02, 1.14, 0.05), f(0.20, 1.35, 0.05), 0.105, 0.095, pack)], 0.013, 0.05, 0.003, rng))
    return join(parts)


# --- The ground

class Ground:
    """Open snow with a groomed trail, for an image `size` pixels across at `ppm` pixels per metre."""

    def __init__(self, size, ppm, routes, seed=3):
        """`routes` are lists of pixels; the first is the main trail, the others branch off it."""
        self.size, self.ppm = size, ppm
        w, h = size[0], int(size[1] / np.cos(TILT)) + 1
        self.shape = (h, w)
        rng = np.random.default_rng(seed)
        window = (0, 0, w, h)
        rough = lambda metres: noise((w, h), window, metres * ppm, rng)
        self.paths, tracks = [], []
        lane, relief = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
        wander, wear = rough(2.2) * 0.03, 0.6 + 0.4 * np.clip(rough(1.6) + 0.5, 0, 1)
        for route in routes:
            path = smooth_path(np.asarray(route, float) / [1, np.cos(TILT)], 4.0)
            tangent = np.gradient(path, axis=0)
            tangent /= np.hypot(*tangent.T)[:, None]
            self.paths.append((path, tangent))
            d, s = self.along(path, tangent)
            own = 1 - ramp(np.abs(d + wander), TRAIL_HALF - 0.10, TRAIL_HALF + 0.22)
            # Where trails meet, the main one was groomed last.
            relief += self.groomed(d + wander, s, own, wear, rng) * (1 - lane)
            lane = np.maximum(lane, own)
        self.tree = cKDTree(np.concatenate([p for p, _ in self.paths]))
        drifts = rough(3.4) * 0.085 + rough(1.1) * 0.022
        self.coarse = drifts * (1 - 0.86 * lane) - 0.07 * lane
        # Fine relief: what the groomer, the skiers and the wind leave.
        fluff = rough(0.30) * 0.0055 + rough(0.11) * 0.0020
        grain = ndimage.gaussian_filter(rng.standard_normal((h, w)).astype(np.float32), 0.8) * 0.0011
        self.detail = (fluff * (1 - 0.72 * lane) + relief + grain).astype(np.float32)

    def along(self, path, tangent, c=6):
        """Metres across from and along a trail, for every pixel."""
        h, w = self.shape
        ys, xs = np.mgrid[0 : h + c : c, 0 : w + c : c].astype(np.float32)
        _, near = cKDTree(path).query(np.column_stack([xs.ravel(), ys.ravel()]), workers=6)
        dx, dy = xs.ravel() - path[near, 0], ys.ravel() - path[near, 1]
        across = dx * -tangent[near, 1] + dy * tangent[near, 0]
        fine = np.meshgrid(np.arange(h, dtype=np.float32) / c, np.arange(w, dtype=np.float32) / c, indexing="ij")
        spread = lambda v: ndimage.map_coordinates(v.astype(np.float32).reshape(xs.shape), fine, order=1, output=np.float32)
        return spread(across) / self.ppm, spread(near * 4.0 / self.ppm)

    @staticmethod
    def groomed(d, s, lane, wear, rng):
        """The groomer's streaks, two classic tracks and the pole holes beside them."""
        streaks = np.interp(d, np.linspace(-2.5, 2.5, 1400), ndimage.gaussian_filter1d(rng.standard_normal(1400), 5) * 0.011)
        relief = (streaks * lane * wear).astype(np.float32)
        for side in (-1, 1):
            for g in (-0.5, 0.5):
                off = np.abs(d - side * TRACK_AT - g * GROOVE_APART)
                relief -= 0.030 * (1 - ramp(off, GROOVE_WIDTH / 2 - 0.012, GROOVE_WIDTH / 2 + 0.010))
                relief += 0.004 * np.exp(-(((off - 0.055) / 0.016) ** 2))
            for hand in (-1, 1):  # one side and then the other
                step, shift = 2.15, 0.25 if hand > 0 else 0.75
                n = np.floor(s / step + shift)
                jitter = np.sin(n * 12.9898 + hand * 4.1 + side) * 43758.5453
                jitter -= np.floor(jitter)
                off = s - (n - shift + 0.5 + 0.22 * (jitter - 0.5)) * step
                across = d - side * TRACK_AT - hand * (0.42 + 0.10 * (jitter - 0.5))
                relief -= 0.030 * np.exp(-((off / 0.050) ** 2 + (across / 0.028) ** 2))
        return relief

    def height(self, x, z):
        return ndimage.map_coordinates(self.coarse, [np.atleast_1d(z) * self.ppm, np.atleast_1d(x) * self.ppm], order=1, mode="nearest")

    def from_trail(self, x, z):
        return self.tree.query(np.stack([x, z], -1) * self.ppm)[0] / self.ppm

    def on_trail(self, at, side):
        """Place and heading in a track of the main trail near `at` (pixels). People keep right,
        so the track on the other side (-1) runs the other way."""
        path, tangent = self.paths[0]
        i = cKDTree(path).query(np.asarray(at, float) / [1, np.cos(TILT)])[1]
        t = tangent[i]
        return path[i] / self.ppm + np.array([-t[1], t[0]]) * TRACK_AT * side, t * side

    def mesh(self, step=0.07):
        """The coarse shape as triangles, run past the edges so light and shadow stay right there."""
        h, w = self.shape
        pad = 4.0
        xs, zs = np.arange(-pad, w / self.ppm + pad, step), np.arange(-pad, h / self.ppm + pad, step)
        gz, gx = np.meshgrid(zs, xs, indexing="ij")
        y = ndimage.map_coordinates(self.coarse, [gz * self.ppm, gx * self.ppm], order=1, mode="nearest")
        return mesh(np.stack([gx, y, gz], -1), grid_faces(len(zs), len(xs)), (0.875, 0.895, 0.93), SNOW)


def turned(at, heading=0.0, scale=1.0):
    c, s = np.cos(heading) * scale, np.sin(heading) * scale
    return [c, 0, s, 0, scale, 0, -s, 0, c, *(float(v) for v in at)]


def trace(folder, size, ppm, ground, meshes, placed, views, samples, hidden=(0, 0, 0, 0)):
    """Light the scene; returns each view as linear float RGB. The box `hidden` of every view is left out."""
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    meshes = [ground.mesh()] + meshes
    placed = [(0, turned((0, 0, 0)))] + [(m + 1, t) for m, t in placed]
    listing, points, corners, first, base = [], [], [], 0, 0
    for p, n, c, k, f in meshes:
        points.append(np.column_stack([p, n, c, k]).astype(np.float32))
        corners.append((f + base).astype(np.uint32).ravel())
        listing.append({"firstIndex": first, "count": int(f.size)})
        first, base = first + int(f.size), base + len(p)
    np.concatenate(points).tofile(folder / "vertices.bin")
    np.concatenate(corners).tofile(folder / "indices.bin")
    ground.detail.tofile(folder / "detail.bin")
    away = SUN_FROM / np.hypot(*SUN_FROM) * np.cos(SUN_HEIGHT)
    (folder / "scene.json").write_text(json.dumps({
        "meshes": listing, "instances": [{"mesh": m, "transform": [float(v) for v in t]} for m, t in placed],
        "views": [{"name": n, "x0": x, "y0": y, "width": w, "height": h, "hidden": [int(v) for v in hidden]} for n, (x, y, w, h) in views.items()],
        "sun": [away[0], np.sin(SUN_HEIGHT), away[1], 0.011], "sunColor": [3.30, 2.92, 2.46],
        "zenith": [0.40, 0.61, 1.06], "horizon": [0.92, 1.04, 1.20],
        "pixelsPerMetre": ppm, "tilt": float(TILT), "width": size[0], "height": size[1],
        "detailWidth": ground.shape[1], "detailHeight": ground.shape[0]}))
    tool, source = folder / "pathtrace", HERE / "pathtrace.swift"
    if not tool.exists() or tool.stat().st_mtime < source.stat().st_mtime:
        subprocess.run(["swiftc", "-O", str(source), "-o", str(tool)], check=True)
    subprocess.run([str(tool), str(folder), str(samples)], check=True)
    out = {}
    for name, (_, _, w, h) in views.items():
        data = np.fromfile(folder / f"{name}.rgba", np.float32).reshape(h, w, 4)
        out[name] = data[..., :3] / np.maximum(data[..., 3:], 1)
        (folder / f"{name}.rgba").unlink()
    return out


HAZE, HAZE_COLOUR = 0.34, np.array([0.945, 0.960, 0.985])


def develop(linear, haze=HAZE, exposure=0.46):
    """Linear light to a finished picture: bright snow, and a light haze that keeps the landscape behind the text and device."""
    x = np.clip(linear * exposure, 0, None)
    x = np.where(x < 0.6, x, 0.6 + 0.4 * (1 - np.exp(-(x - 0.6) / 0.4)))
    s = np.where(x <= 0.0031308, 12.92 * x, 1.055 * np.power(np.maximum(x, 1e-6), 1 / 2.4) - 0.055)
    s = np.clip(s, 0, 1) * (1 - haze) + HAZE_COLOUR * haze
    return (s * 255 + 0.5).astype(np.uint8)


# --- The whole landscape

SIZES = [(1.3, 0.50, 0.10), (1.9, 0.70, 0.40), (2.5, 0.88, 0.15), (3.1, 1.04, 0.50), (3.6, 1.18, 0.20),
         (4.2, 1.34, 0.45), (4.8, 1.48, 0.25), (5.4, 1.62, 0.50)]  # height, crown radius, snow load
SKIERS = [
    dict(jacket=(0.40, 0.030, 0.028), trousers=(0.025, 0.028, 0.040), hat=(0.030, 0.045, 0.12), skis=(0.62, 0.60, 0.57), trim=(0.6, 0.58, 0.56)),
    dict(jacket=(0.035, 0.10, 0.24), trousers=(0.022, 0.022, 0.026), hat=(0.50, 0.38, 0.09), skis=(0.42, 0.04, 0.045), trim=(0.5, 0.52, 0.56), pack=(0.50, 0.20, 0.035), flip=-1, reach=0.95),
    dict(jacket=(0.46, 0.27, 0.035), trousers=(0.040, 0.050, 0.075), hat=(0.34, 0.035, 0.035), skis=(0.05, 0.09, 0.20), trim=(0.05, 0.06, 0.08), flip=-1),
    dict(jacket=(0.045, 0.17, 0.15), trousers=(0.024, 0.026, 0.032), hat=(0.55, 0.54, 0.52), skis=(0.55, 0.53, 0.50), trim=(0.55, 0.54, 0.52), reach=0.93),
]


def hare(ground, points):
    """A hare's tracks: two hind feet side by side ahead of two front feet in line, hop after hop."""
    route = smooth_path(np.asarray(points, float) / [1, np.cos(TILT)], 2.0) / ground.ppm
    way = np.gradient(route, axis=0)
    way /= np.hypot(*way.T)[:, None]
    rng = np.random.default_rng(len(points))
    ppm, i = ground.ppm, 0
    while i < len(route):
        t = way[i]
        side = np.array([-t[1], t[0]])
        for ahead, off, long, broad in ((0.20, 0.075, 0.060, 0.026), (0.20, -0.075, 0.060, 0.026), (-0.02, 0.012, 0.030, 0.022), (-0.16, -0.012, 0.030, 0.022)):
            p = route[i] + t * ahead + side * off + rng.normal(0, 0.008, 2)
            x, z, r = p[0] * ppm, p[1] * ppm, int(0.2 * ppm) + 2
            if r < x < ground.shape[1] - r and r < z < ground.shape[0] - r:
                a, b = np.mgrid[int(z) - r : int(z) + r, int(x) - r : int(x) + r].astype(np.float32)
                d = np.stack([b - x, a - z], -1) / ppm
                hole = np.exp(-(((d @ t) / long) ** 2 + ((d @ side) / broad) ** 2) ** 1.5)
                ground.detail[int(z) - r : int(z) + r, int(x) - r : int(x) + r] -= 0.030 * hole
        i += int((0.95 + rng.normal(0, 0.10)) * ppm / 2.0)


def forest(ground, clear, seed, apart=2.6, wild=0.07):
    """Where spruces stand: a few small groups in open snow, with neither crown nor shadow on the trail or on `clear` (pixel boxes)."""
    rng = np.random.default_rng(seed)
    ppm, (h, w) = ground.ppm, ground.shape
    groups = ndimage.zoom(rng.standard_normal((int(h / ppm / 5) + 4, int(w / ppm / 5) + 4)), 10, order=3)
    boxes = np.array(clear, float).reshape(-1, 4) / ppm
    shadow = -SUN_FROM / np.hypot(*SUN_FROM) / np.tan(SUN_HEIGHT)
    stand, placed = [], []
    for _ in range(9000):
        x, z = rng.uniform(-3, w / ppm + 3), rng.uniform(-3, h / ppm + 3)
        thick = groups[int((z + 3) / 5 * 10) % groups.shape[0], int((x + 3) / 5 * 10) % groups.shape[1]]
        if rng.random() > ramp(thick, 0.8, 1.6) * wild + 0.0012:
            continue
        for kind in sorted(rng.choice(len(SIZES), 3, replace=False), reverse=True):
            tall, wide, _ = SIZES[kind]
            size = rng.uniform(0.88, 1.12)
            tall, wide = tall * size, wide * size
            if ground.from_trail(x, z) < TRAIL_HALF + wide + 0.6:
                continue
            lean = np.linspace(0, tall * np.tan(TILT), 5)  # the crown, as the tilted camera sees it
            if (ground.from_trail(np.full(5, x), z - lean) < TRAIL_HALF + 0.3 + wide * np.linspace(1, 0.1, 5)).any():
                continue
            reach = np.linspace(0, 1, 12)
            if (ground.from_trail(x + shadow[0] * tall * reach, z + shadow[1] * tall * reach) < TRAIL_HALF + 0.15 + wide * (1 - reach * 0.95)).any():
                continue
            if any((x - a) ** 2 + (z - b) ** 2 < (max(apart, (wide + c) * 0.92)) ** 2 for a, b, c in stand):
                continue
            # The crown leans up the image with its height; its shadow narrows to the tip.
            along = np.linspace(0, 1, 9)
            sx, sz, sr = x + shadow[0] * tall * along, (z + shadow[1] * tall * along) * np.cos(TILT), wide * (1 - along * 0.95)
            cx, cz = np.append(sx, [x, x]), np.append(sz, [z * np.cos(TILT), z * np.cos(TILT) - tall * np.sin(TILT)])
            cr = np.append(sr, [wide, wide * 0.3])
            if any(((np.maximum(np.maximum(b[0] - cx, cx - b[2]), 0) ** 2 + np.maximum(np.maximum(b[1] - cz, cz - b[3]), 0) ** 2) < cr**2).any() for b in boxes):
                continue
            stand.append((x, z, wide))
            placed.append((int(kind), turned((x, ground.height(x, z)[0] - 0.06, z), rng.uniform(0, 6.28), size)))
            break
    return placed


def landscape(folder, size, ppm, routes, clear, people, hares, views, samples=96, seed=5, hidden=(0, 0, 0, 0), haze=HAZE, **woods):
    """Trail, spruces, skiers and tracks for an image of `size`; returns finished pictures per view."""
    ground = Ground(size, ppm, routes)
    for line in hares:
        hare(ground, line)
    placed = forest(ground, clear, seed, **woods)
    meshes = [spruce(40 + i, *s) for i, s in enumerate(SIZES)] + [skier(**s, seed=i) for i, s in enumerate(SKIERS)]
    for at, side, who in people:
        p, t = ground.on_trail(at, side)
        placed.append((len(SIZES) + who, turned((p[0], ground.height(*p)[0], p[1]), np.arctan2(t[1], t[0]))))
    return {name: develop(v, haze) for name, v in trace(folder, size, ppm, ground, meshes, placed, views, samples, hidden).items()}
