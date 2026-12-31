"""The forest floor and the marsh as height fields in metres. wild() is the ground itself: the bed of the marsh, the mossy bank in the west, the
terrace and the high ground of the sanctuary, the ravine with its brook, the hills the forest climbs. shore() tells how far a spot lies inside
the land (negative = in the water). x east, z south; the camera looks north-north-east, so everything low lies in the south."""
import numpy as np
from small import blur, sample, fbm, flat, curve, far_from
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
PAVED = .02                                                    # paving lies so much above its level
WALK = .06                                                     # the boards of the walk above level 0
MOSS, SILT, STONEY = np.array([.300, .400, .170]), np.array([.560, .570, .415]), np.array([.560, .590, .540])


def near(pts, x, z):
    """Metres to a line of points."""
    d = np.full(np.broadcast(x, z).shape, 1e9)
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]): ex, ez = bx - ax, bz - az; t = np.clip(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1); d = np.minimum(d, np.hypot(x - ax - t * ex, z - az - t * ez))
    return d


def inside(poly, x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); c = np.zeros(np.broadcast(x, z).shape, bool); P = np.asarray(poly, float)
    for (ax, az), (bx, bz) in zip(P, np.roll(P, -1, 0)): m = (az > z) != (bz > z); c ^= m & (x < (bx - ax) * (z - az) / (bz - az + 1e-12) + ax)
    return c


def rim(poly, x, z): P = np.asarray(poly, float); return near(np.concatenate([P, P[:1]]), x, z) * np.where(inside(poly, x, z), 1, -1)
def rect(x, z, x0, z0, x1, z1): dx, dz = np.maximum(x0 - x, x - x1), np.maximum(z0 - z, z - z1); return -(np.hypot(np.maximum(dx, 0), np.maximum(dz, 0)) + np.minimum(np.maximum(dx, dz), 0))


# --- the outlines ------------------------------------------------------------------------------------------------------------------------------
EAST1 = [(7, 11), (7, -13.0), (6.2, -20), (-60, -60), (-900, -400), (-900, -900), (900, -900), (900, 90), (120, 62), (70, 44), (48, 33), (38, 27.5), (33.4, 21.5), (30.6, 16.6), (27.8, 13.0), (25.4, 11.4), (24, 11)]          # the terrace
EAST2 = [(7, 5), (7, -13.0), (6.2, -20), (-60, -60), (-900, -400), (-900, -900), (900, -900), (900, 40), (120, 40), (60, 26), (42, 19), (35, 12.6), (30.5, 8.0), (27, 5.6), (24, 5)]          # the high ground
WEST1 = [(4, 6), (4, -13.0), (5.0, -20), (-60, -60), (-900, -400), (-900, 200), (-120, 52), (-52, 33), (-27, 25), (-16, 20.4), (-11.4, 15.2), (-9.6, 11.2), (-6.2, 8.2), (-2.6, 6.7), (0, 6)]
WEST2 = [(3.2, -5.0), (4, -13.0), (5.0, -20), (-60, -60), (-900, -400), (-900, 160), (-120, 40), (-52, 25), (-27, 16), (-16, 11.0), (-10.4, 6.6), (-6.0, 3.0), (-2.6, .2), (-1.0, -3.4)]
# islands in the marsh beyond the board: x, z, half width, half depth, height
ISLES = [(12.0, 18.35, 5.0, 1.15, .10), (-5.2, 12.6, 1.5, 1.0, .30), (-3.4, 18.8, 2.0, 1.1, .32), (2.6, 21.4, 2.4, 1.1, .26), (18.6, 20.2, 2.0, 1.0, .28), (26.6, 17.0, 1.6, 1.1, .34), (24.8, 23.6, 2.8, 1.4, .34), (10.4, 24.4, 2.6, 1.2, .28), (-10.0, 24.4, 3.2, 1.6, .40), (31.6, 27.0, 3.2, 1.8, .40), (17.2, 28.4, 3.4, 1.6, .34), (1.4, 28.6, 3.0, 1.4, .30)]
GRID = np.array([list(t) for t in ROWS])
SEE = {",": -.17, "f": -.17, "i": -.82, "~": -1.05, "w": -.42, "g": .05, "N": -.02, "S": -.17}         # how deep the bed lies under a tile of the marsh
_K = 8                                                          # texels a metre of the marsh of the board
_marsh, _shore = None, None


def symbols(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(np.broadcast(x, z).shape, " "); S[on] = GRID[j[on], i[on]]; return S


def outer_bed(x, z):
    """The bed of the marsh where no tiles lie: shelves, pools, tussocks."""
    n = fbm(flat(x, z, .19), 3, 41); y = -.16 - 1.0 * ST(n, .47, .62) - .5 * ST(z, 20, 34)
    w = fbm(flat(x, z, 1.1), 2, 43)
    for a, b, rx, rz, h in ISLES: q = np.hypot((x - a) / rx, (z - b) / rz) + (w - .5) * .5; y = np.where(q < 1.4, np.maximum(y, np.interp(q, [0, .55, .95, 1.35], [h, h * .8, -.05, -.9])), y)
    return y


def marsh(x, z):
    """The bed under the water, soft from tile to tile, a little out of line with the grid."""
    global _marsh
    if _marsh is None:
        g = (np.arange(-3 * _K, (W + 3) * _K) + .5) / _K; h = (np.arange(3 * _K, (H + 3) * _K) + .5) / _K; X, Z = np.meshgrid(g, h); wx, wz = (fbm(flat(X, Z, .9), 2, 61) - .5) * .52, (fbm(flat(X, Z, .9), 2, 62) - .5) * .46; S = symbols(X + wx, Z + wz); Y = outer_bed(X, Z); land_ = np.zeros(X.shape, bool)
        for s, v in SEE.items(): Y = np.where(S == s, v, Y)
        pool = (X > 4) & (X < 7) & (Z < 11); Y = np.where(pool & (Z < 7.2), -.62, Y); land_ = ~np.isin(S, list(SEE) + [" ", "r"]); Y = np.where(land_, -.20, Y); _marsh = blur(Y, .13 * _K * 1.4)
    y = sample(_marsh, (np.asarray(z, float) - 3) * _K - .5, (np.asarray(x, float) + 3) * _K - .5); q = rect(x, z, -2.6, 3.2, W + 2.6, H + 2.6); return np.where(q > 0, y, outer_bed(x, z))


def outside(x, z): return np.maximum(np.maximum(-x, x - W), np.maximum(-z, z - H))                                        # metres from the board
def hill(x, z):
    """How much the forest floor rises away from the board."""
    d = np.maximum(outside(x, z), 0); n = fbm(flat(x, z, 1 / 17), 3, 31); m = fbm(flat(x, z, 1 / 90), 3, 35); u = -z * .82 + x * .28
    return np.interp(d, [0, 1.5, 6, 16, 40, 90, 220, 600], [0, .02, .45, 1.7, 5.0, 13, 36, 70]) * (.42 + 1.15 * n) * (.45 + .55 * ST(u, -25, 25)) + ST(d, 90, 420) * 60 * np.maximum(m - .42, 0) * 2


def ravine(z):
    """Middle and half width of the brook, height of its bed."""
    k = ST(-z, 0, 13); return 5.5 + .55 * np.sin(z * .62) * ST(-z, 0, 4) + .5 * k, 1.5 - .75 * k, np.interp(z, [-20, -8.0, -7.7, -2.2, -1.95, 7, 9], [2.9, 2.0, 1.05, .92, -.62, -.62, -1.05])


FALLS = [(-7.85, 2.18, 1.22), (-2.05, 1.10, -.05)]                   # z, water above, water below: the brook falls here
STREAM = [(-15.0, -7.85, 2.18), (-7.85, -2.05, 1.10)]                # pieces of the brook above the marsh: z0, z1, level


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); P = flat(x, z); e1, e2, w1, w2 = rim(EAST1, x, z), rim(EAST2, x, z), rim(WEST1, x, z), rim(WEST2, x, z); on = (x >= 0) & (x < W) & (z >= 0) & (z < H); rough = (fbm(P * 1.1, 3, 51) - .5); up = hill(x, z); far_ = ST(outside(x, z), .2, 2.0)
    low = y = marsh(x, z)
    # the east: walls of stone carry it where the board is, banks of earth and boulders beside it
    built = (x > 6.99) & (x < W + .01); bank = lambda s, lo, hi, w: lo + (hi - lo) * SM(np.clip((s + rough * 1.5 * far_) / w, 0, 1))
    t1 = np.where(built, np.where(z < 11, L1, -9), np.where(e1 > -.4, bank(e1 + .1, y, L1 + .0, 1.5), -9)); t2 = np.where(built, np.where(z < 5, L2, -9), np.where(e2 > -.4, bank(e2, L1, L2, 1.7), -9)); y = np.maximum(y, np.where(e1 > -.35, t1, -9)); y = np.maximum(y, np.where(e2 > -.35, t2, -9)); y = y + up * (e2 > 0) * ST(e2, 0, 5) + .30 * rough * far_ * (e1 > .5)
    # the west: moss from the water up to the first trees
    s1 = np.where(w1 > -.4, bank(w1 + .1, low, L1, np.where(on, .55, 1.6)), -9); m = np.maximum(low, s1) + (L2 - L1) * SM(np.clip((w2 + rough * 1.2) / 3.2, 0, 1)) * (w2 > -1) + up * (w2 > 0) * ST(w2, 0, 5) + .30 * rough * far_ * (w1 > .5); y = np.where(x < 5.5, np.where(w1 > -.35, m, low), y)
    # the ravine cuts them apart
    cx, hw, bed = ravine(z); q = np.abs(x - cx) - hw - np.where(z < -.3, rough * .5, 0); n = (fbm(P * 1.7, 3, 52) - .5); side = np.interp(q, [-hw.max() if np.ndim(hw) else -hw, -.35, -.02, .02], [0, .02, .10, 1]); cut = (q < .02) & (z < 7.0) & (z > -16); lip = y; y = np.where(cut, np.minimum(y, bed + .16 * n + np.maximum(q + .45, 0) * .9 * (z < 0)), lip); return y


def _raster():
    global _shore
    if _shore is None: k = 4.0; X, Z = np.meshgrid(-45 + (np.arange(440) + .5) / k, -75 + (np.arange(480) + .5) / k); dry = wild(X, Z) > WATER; _shore = (far_from(~dry, 44) - far_from(dry, 44)) / k
    return _shore


def shore(x, z):
    """Metres to the edge of the land, negative in the water."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return sample(_raster(), (z + 75) * 4 - .5, (x + 45) * 4 - .5) if np.ndim(x) else float(sample(_raster(), np.array([(z + 75) * 4 - .5]), np.array([(x + 45) * 4 - .5]))[0])


def bridge(x):
    """The back of the root that joins the bank and the sanctuary: from level 1 in the west to level 2 in the east."""
    return L1 + .03 + (L2 - L1) * SM(np.clip((np.asarray(x, float) - 4.55) / 1.9, 0, 1))


def surface(x, z, wade=False):
    """Heights of whatever one stands on, stairs left out. wade: the bed of the marsh and not its water."""
    x, z = np.asarray(x, float), np.asarray(z, float); S = symbols(x, z); y = wild(x, z)
    y = np.where(np.isin(S, list("=AH")), L1 + PAVED, y); y = np.where(np.isin(S, list("2OR")), L2 + PAVED, y); y = np.where(S == "P", L2 + .05, y); y = np.where(S == "w", WALK, y); y = np.where(np.isin(S, list("bkd")), bridge(x), y); y = np.where((S == "H") & (z < 5), L2 + PAVED, y)
    return y if wade else np.where(np.isin(S, list(",fi~N")), np.maximum(y, WATER + .012), y)


def normal(f, x, z, e=.12): gx, gz = (f(x + e, z) - f(x - e, z)) / (2 * e), (f(x, z + e) - f(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ------------------------------------------------------------------------------------------------------------------------------------
STEPS = dict(s=5, S=5, L=5)


def feet(x, z, wade=True):
    """Heights of whatever people walk on (metres), for many spots at once."""
    x, z = np.asarray(x, float).ravel(), np.asarray(z, float).ravel(); out = surface(x, z, wade)
    for i, j in ((i, j) for j in range(H) for i in range(W) if sym(i, j) in STEPS):
        m = (np.floor(x) == i) & (np.floor(z) == j)
        if m.any(): lo, hi = levels(i, j); dx, dz = rise(i, j); a, b = x[m], z[m]; t = (a - i if dx > 0 else i + 1 - a) if dx else (b - j if dz > 0 else j + 1 - b); out[m] = lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    return out


def seats(tiles):
    """The planes tile panes lie on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); U, V = (a.ravel() for a in np.meshgrid(g, g)); T = np.array(tiles, float); Y = surface(T[:, :1] + U, T[:, 1:] + V); A = np.linalg.pinv(np.stack([np.ones(36), U - .5, V - .5], 1)); C = Y @ A.T; out = {}
    for (i, j), c in zip(tiles, C):
        if sym(i, j) in STEPS: lo, hi = levels(i, j); dx, dz = rise(i, j); c = [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
        elif sym(i, j) not in " bkd": c = [c[0], 0.0, 0.0]
        out[(i, j)] = [float(v) for v in c]
    return out


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -14, -14, 60, 46, 14), ("far", -240, -360, 520, 460, 1.4)):
        zz, xx = np.mgrid[0:int(h * res), 0:int(w * res)]; X, Z = x0 + xx / res, z0 + zz / res; Y = wild(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.55, .65, .52]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = MOSS * (.3 + 1.0 * s[..., None]) * np.where(Y > 1.5, 1.35, 1.0)[..., None]; d = WATER - Y
        c = np.where((d > 0)[..., None], SILT * np.exp(-np.maximum(d, 0)[..., None] * [1.8, .7, .8]) + np.array([.02, .16, .15]) * (1 - np.exp(-np.maximum(d, 0)[..., None])), c)
        if name == "near":
            for k in range(W + 1): i = int((k - x0) * res); c[int(-z0 * res):int((H - z0) * res), i] *= .8
            for k in range(H + 1): i = int((k - z0) * res); c[i, int(-x0 * res):int((W - x0) * res)] *= .8
        print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if LEGEND[sym(x, z)]["passable"]["infantry"]]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T) if sym(*t) not in "sSLk"], reverse=True)[:8]); print("shore", shore(5.5, 3), shore(12, 3), shore(2.0, 9.0))
