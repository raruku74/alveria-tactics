"""The ground of the bay as one height field in metres: beach, mudflat, sandbar, sea bed, open coast, the wooded slope behind the
shrine. Everything that has to know where the water stands (mesh, floor light, depth of the sea, feet of the figures) asks bed()."""
import numpy as np
from small import blur, sample, curve, fbm, noise3, flat
from board import *

GX0, GZ0, GW, GH = -60.0, -90.0, 150.0, 150.0
DEEP = -2.6 * E
STRUCT = "123SFcCeEkKv"                                        # tiles that stand on masonry


def coast_w(z):
    """Where the western land ends (x), north and south of the board."""
    z = np.asarray(z, float); n, s = np.clip(-z, 0, 90), np.clip(z - 16, 0, 60); return 7 - .34 * n ** 1.10 - 1.10 * np.minimum(s, 3.0) - .42 * np.clip(s - 3, 0, 60) + .7 * np.sin(z * .52 + 1) * np.clip((n + s) / 4, 0, 1) + 1.6 * np.sin(z * .17) * np.clip((n - 6) / 6, 0, 1)


def coast_e(z):
    z = np.asarray(z, float); n, s = np.clip(-z, 0, 90), np.clip(z - 16, 0, 60); return 20 + .62 * n ** 1.18 + 1.25 * s ** 1.10 + .6 * np.sin(z * .6 + 2) * np.clip((n + s) / 3, 0, 1) - 2.2 * np.sin(np.clip(n - 2.5, 0, 90) * .33) * np.clip((n - 2.5) / 3, 0, 1)


def _want(x, z):
    """The height every spot would like to have, before it is worn smooth."""
    ix, iz = np.floor(x).astype(int), np.floor(z).astype(int); on = (ix >= 0) & (ix < W) & (iz >= 0) & (iz < H); tab = np.zeros((H, W))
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
    out = np.where((x > coast_w(z)) & (x < coast_e(z)), DEEP + (BED - DEEP) * np.exp(-np.minimum(np.abs(x - coast_w(z)), np.abs(x - coast_e(z))) / 3.0), 0.0)
    return np.where(on, tab[np.clip(iz, 0, H - 1), np.clip(ix, 0, W - 1)], out)


def _raster(x0, z0, w, h, res, hold):
    zz, xx = np.mgrid[0:int(h * res) + 1, 0:int(w * res) + 1]; X, Z = x0 + xx / res, z0 + zz / res; P = flat(X, Z)
    wx, wz = (fbm(P * .85, 3, 3) - .5) * .44, (fbm(P * .85, 3, 7) - .5) * .44; f = blur(_want(X + wx, Z + wz), .20 * res)
    wet = np.clip(f / -.10, 0, 1); f += (fbm(P * .55, 3, 21) - .5) * .13 * wet + (fbm(P * 1.9, 2, 22) - .5) * .045 * wet
    d = np.maximum(np.maximum(-X - .5, X - 28.5), np.maximum(Z - 16.5, -Z - .5)); f += (1 - wet) * np.clip(d / 6, 0, 1) * (fbm(P * .16, 3, 5) - .22) * 1.5 + (1 - wet) * .030 * (fbm(P * 1.3, 2, 9) - .5)
    f += (1 - wet) * np.clip((-X - 12) / 26, 0, 1) ** 1.3 * 9.0 * (.55 + .9 * fbm(P * .055, 3, 15))                       # the western land climbs into hills
    if hold:                              # the picture must not contradict the rules: inside every tile the ground keeps to its side of the water line
        lo, hi = np.full(f.shape, -9.0), np.full(f.shape, 9.0); e = .08
        for j in range(H):
            for i in range(W):
                s = sym(i, j); r = {"u": (-.51, -.17), "A": (-.51, -.17), "t": (-.83, -.61), "~": (-9, -1.02)}.get(s, (-.03, .06) if s in ".loBnfp" else None)
                if r is not None: sl = np.s_[int(np.ceil((j + e - z0) * res - 1e-6)):int((j + 1 - e - z0) * res) + 1, int(np.ceil((i + e - x0) * res - 1e-6)):int((i + 1 - e - x0) * res) + 1]; lo[sl], hi[sl] = r[0] * E, r[1] * E
        f = np.clip(f, lo, hi); f = np.clip(blur(f, .07 * res), lo, hi)
    return f


NEAR = (-4.0, -4.0, 36.0, 24.0, 20); FAR = (GX0, GZ0, GW, GH, 3); _near, _far = _raster(*NEAR, True), _raster(*FAR, False)


def _read(f, box, x, z): return sample(f, (z - box[1]) * box[4], (x - box[0]) * box[4])


def bed(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); k = np.clip(np.minimum(np.minimum(x + 4, 32 - x), np.minimum(z + 4, 20 - z)), 0, 1)
    return _read(_near, NEAR, x, z) * k + _read(_far, FAR, x, z) * (1 - k)


def hill(x, z):
    """The mountain behind the shrine. The hall stands on a levelled court; behind it the wood climbs, north and south it falls to the beach."""
    x, z = np.asarray(x, float), np.asarray(z, float); P = flat(x, z); st = lambda a: a * a * (3 - 2 * a); H1, H2 = E, 2 * E
    up = st(np.clip((z - 2.6) / .5, 0, 1)) * st(np.clip((11.5 - z) / .5, 0, 1)); court = st(np.clip((z + .2) / 1.6, 0, 1)) * st(np.clip((14.2 - z) / 1.6, 0, 1)); base = H1 + (H2 - H1) * np.maximum(up, np.clip((x - 28.6) / 2.0, 0, 1)); start = 28.6 + 7.4 * court
    k = np.clip((x - start) / 14, 0, 3); core = base * .985 + 8.5 * k ** 1.15 + (fbm(P * .16, 3, 41) - .5) * 4.0 * np.clip(k * 3, 0, 1) + (fbm(P * .9, 2, 43) - .5) * .22 * np.clip((x - start) * 2, 0, 1)
    w = st(np.clip((z + 2.5) / 3.4, 0, 1)) * st(np.clip((18.5 - z) / 4.0, 0, 1)); d = np.clip(x - coast_e(z) - 2.8 - 9 * st(np.clip((z - 13) / 5, 0, 1)), 0, 60); land = bed(x, z) + np.minimum(d * .62, 3.5 + d * .36) * (.8 + .5 * fbm(P * .09, 2, 47)) * st(np.clip((x - 28) / 5, 0, 1)); return core * w + np.minimum(core + 3 * (1 - w), land) * (1 - w)


# --- bridges: height of the boards along x ----------------------------------------------------------------------------------------
_bw = curve([6.9, 7.0, 7.45, 8.0, 8.8, 9.6, 10.6, 11.4, 12.0, 12.2], np.array([.03, .05, .50, .92, 1.24, 1.36, 1.28, 1.12, 1.03, 1.03]) * E)
def deck_west(x): return _bw(np.clip(x, 6.9, 12.2))
def deck_east(x): return deck_west(27.0 - np.asarray(x, float))        # the same bridge the other way round: x 15 .. 20


def foot(x, z):
    """Height of whatever people walk on at a spot of the board (metres)."""
    i, j = int(np.floor(x)), int(np.floor(z)); s = sym(i, j)
    if s in "bj": return float(deck_west(x) if j == 2 else deck_east(x))
    if s in "sv":
        lo, hi = levels(i, j); dx, dz = rise(i, j); t = (x - i if dx > 0 else i + 1 - x) if dx else (z - j if dz > 0 else j + 1 - z); return lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    if s == "p": return .04
    if s == "F": return level(i, j) + .135
    if s == "r": return .03
    if s in "123SFcCeEkK": return level(i, j) + .02
    return float(bed(x, z))


def seat(i, j):
    """The plane a tile pane lies on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); X, Z = np.meshgrid(i + g, j + g); Y = np.array([foot(a, b) for a, b in zip(X.ravel(), Z.ravel())]); A = np.stack([np.ones(36), X.ravel() - i - .5, Z.ravel() - j - .5], 1); c, *_ = np.linalg.lstsq(A, Y, rcond=None); s = sym(i, j)
    if s in "sv": lo, hi = levels(i, j); dx, dz = rise(i, j); return [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
    if s in "123SFcCeEkKpr": return [foot(i + .5, j + .5), 0.0, 0.0]
    return [float(v) for v in c]
