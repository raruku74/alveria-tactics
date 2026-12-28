"""The ground of the bay as one height field in metres: beach, mudflat, sandbar, sea bed and the open coast round the board.
Everything that has to know where the water stands (mesh, floor light, water depth, feet of the figures) asks bed()."""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.interpolate import PchipInterpolator
from mason import fbm, noise3
from board import *

GX0, GZ0, GW, GH = -34.0, -36.0, 96.0, 84.0           # raster of the height field
DEEP = -2.3 * E
STRUCT = "123SFcCeEkKv"                                        # tiles that stand on masonry


def coast_w(z):
    """Where the western beach ends (x), north and south of the board."""
    z = np.asarray(z, float); n, s = np.clip(-z, 0, 60), np.clip(z - 16, 0, 60); return 7 - .30 * n ** 1.12 - 1.15 * np.minimum(s, 3.0) - .55 * np.clip(s - 3, 0, 60) + .5 * np.sin(z * .62 + 1) * np.clip((n + s) / 3, 0, 1)


def coast_e(z):
    z = np.asarray(z, float); n, s = np.clip(-z, 0, 60), np.clip(z - 16, 0, 60); return 20 + .85 * n ** 1.25 + 1.3 * s ** 1.12 + .5 * np.sin(z * .7 + 2) * np.clip((n + s) / 3, 0, 1) - 2.6 * np.sin(np.clip(n - 2.5, 0, 60) * .42) * np.clip((n - 2.5) / 3, 0, 1)


def _want(x, z):
    """The height every spot would like to have, before it is worn smooth."""
    ix, iz = np.floor(x).astype(int), np.floor(z).astype(int); on = (ix >= 0) & (ix < W) & (iz >= 0) & (iz < H)
    tab = np.zeros((H, W))
    for j in range(H):
        for i in range(W):
            s = sym(i, j)
            if s in "uA": v = BAR
            elif s == "t": v = FLAT
            elif s == "~": v = BED
            elif s == "d": v = -1.02 * E
            elif s == "r": v = BAR if j in (8, 9, 10) else FLAT
            elif s in "bj": v = BED if 7 <= i < 20 else 0.0
            elif 12 <= i <= 14 and j <= 5: v = BED
            elif s in "123SFcCeEkKvs": v = -.03
            else: v = 0.0
            tab[j, i] = v
    out = np.where((x > coast_w(z)) & (x < coast_e(z)), DEEP + (BED - DEEP) * np.exp(-np.minimum(np.abs(x - coast_w(z)), np.abs(x - coast_e(z))) / 3.0) * 1.0, 0.0)
    return np.where(on, tab[np.clip(iz, 0, H - 1), np.clip(ix, 0, W - 1)], out)


def _raster(x0, z0, w, h, res, hold):
    zz, xx = np.mgrid[0:int(h * res) + 1, 0:int(w * res) + 1]; X, Z = x0 + xx / res, z0 + zz / res; P = np.stack([X, 0 * X, Z], -1)
    wx, wz = (fbm(P * .85, 3, 3) - .5) * .44, (fbm(P * .85, 3, 7) - .5) * .44; f = gaussian_filter(_want(X + wx, Z + wz), .20 * res)
    wet = np.clip(f / -.10, 0, 1); f += (fbm(P * .55, 3, 21) - .5) * .13 * wet + (fbm(P * 1.9, 2, 22) - .5) * .045 * wet
    d = np.maximum(np.maximum(-X - .5, X - 28.5), np.maximum(Z - 16.5, -Z - .5)); f += (1 - wet) * np.clip(d / 5, 0, 1) * (fbm(P * .22, 3, 5) - .25) * .95 + (1 - wet) * .035 * (fbm(P * 1.3, 2, 9) - .5)
    if hold:                              # the picture must not contradict the rules: inside every tile the ground keeps to its side of the water line
        lo, hi = np.full(f.shape, -9.0), np.full(f.shape, 9.0); e = .08
        for j in range(H):
            for i in range(W):
                s = sym(i, j); r = {"u": (-.51, -.17), "A": (-.51, -.17), "t": (-.83, -.61), "~": (-9, -1.02)}.get(s, (-.03, .06) if s in ".loBnfp" else None)
                if r is not None: sl = np.s_[int(np.ceil((j + e - z0) * res - 1e-6)):int((j + 1 - e - z0) * res) + 1, int(np.ceil((i + e - x0) * res - 1e-6)):int((i + 1 - e - x0) * res) + 1]; lo[sl], hi[sl] = r[0] * E, r[1] * E
        f = np.clip(f, lo, hi); f = np.clip(gaussian_filter(f, .07 * res), lo, hi)
    return f


NEAR = (-4.0, -4.0, 36.0, 24.0, 20); FAR = (GX0, GZ0, GW, GH, 5); _near, _far = _raster(*NEAR, True), _raster(*FAR, False)


def _read(f, box, x, z): return map_coordinates(f, [np.clip((z - box[1]) * box[4], 0, f.shape[0] - 1), np.clip((x - box[0]) * box[4], 0, f.shape[1] - 1)], order=1, mode="nearest")


def bed(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = x.shape; x, z = x.reshape(-1), z.reshape(-1); k = np.clip(np.minimum(np.minimum(x + 4, 32 - x), np.minimum(z + 4, 20 - z)), 0, 1)
    return (_read(_near, NEAR, x, z) * k + _read(_far, FAR, x, z) * (1 - k)).reshape(s)


# --- bridges: height of the boards along x ----------------------------------------------------------------------------------------
_bw = PchipInterpolator([6.9, 7.0, 7.45, 8.0, 8.8, 9.6, 10.6, 11.4, 12.0, 12.2], np.array([.03, .05, .50, .92, 1.24, 1.36, 1.28, 1.12, 1.03, 1.03]) * E)
def deck_west(x): return float(_bw(np.clip(x, 6.9, 12.2)))
def deck_east(x): return deck_west(27.0 - x)                    # the same bridge the other way round: x 15 .. 20


def foot(x, z):
    """Height of whatever people walk on at a spot of the board (metres)."""
    i, j = int(np.floor(x)), int(np.floor(z)); s = sym(i, j)
    if s in "bj": return deck_west(x) if j == 2 else deck_east(x)
    if s in "sv":
        lo, hi = levels(i, j); dx, dz = rise(i, j); t = (x - i if dx > 0 else i + 1 - x) if dx else (z - j if dz > 0 else j + 1 - z); return lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    if s == "p": return .04
    if s == "F": return level(i, j) + .135
    if s == "r": return .03
    if s in "123SFcCeEkK": return level(i, j) + .02
    return float(bed(x, z))


def seat(i, j):
    """The plane a tile pane lies on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); X, Z = np.meshgrid(i + g, j + g); Y = np.array([foot(a, b) for a, b in zip(X.ravel(), Z.ravel())]); A = np.stack([np.ones(36), X.ravel() - i - .5, Z.ravel() - j - .5], 1); c, *_ = np.linalg.lstsq(A, Y, rcond=None)
    s = sym(i, j)
    if s in "sv":
        lo, hi = levels(i, j); dx, dz = rise(i, j); return [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
    if s in "123SFcCeEkKpr": return [foot(i + .5, j + .5), 0.0, 0.0]
    return [float(v) for v in c]
