"""The mountain as height fields in metres. wild() is the ground itself: the pass and its rock shelf in the west, the terraces of the fort in the
east, the slope behind it, the gorge with its torrent between them, and the drop on all sides that ends below the clouds. The steep faces
themselves are drawn by granite.crag() along RIMS; the field only has to disappear behind them. x east, z south; the camera looks
north-north-east, so everything low lies in the south."""
import numpy as np
from small import blur, sample, fbm, flat, curve, far_from
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
PAVED = .02                                                    # paving lies so much above its level
CLOUDS, DEEP = -8.6, -15.0                                     # the top of the sea of clouds, and where the ground ends below it
BED = -5.75                                                    # the bed of the torrent
TURF, GRAVEL, SCREE = np.array([.400, .420, .235]), np.array([.530, .515, .480]), np.array([.480, .485, .490])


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
def soft(P, n=3):
    """Rounds the corners of a line, its ends stay (Chaikin)."""
    P = np.asarray(P, float)
    for _ in range(n): q = np.stack([P[:-1] * .75 + P[1:] * .25, P[:-1] * .25 + P[1:] * .75], 1).reshape(-1, 2); P = np.concatenate([P[:1], q[1:-1], P[-1:]])
    return P


# --- the outlines ------------------------------------------------------------------------------------------------------------------------------
# the gorge: straight where the board is, bending with the line of sight behind it, opening to the clouds at both ends
GORGE_W = np.concatenate([[[7.0, 18.0], [7.0, 0.0]], soft([(7.0, 0.0), (7.3, -3.2), (9.3, -7.5), (12.6, -13.0), (14.6, -18.5)])[1:]])
GORGE_E = np.concatenate([[[13.0, 18.0], [13.0, 0.0]], soft([(13.0, 0.0), (13.4, -2.8), (15.6, -7.4), (19.0, -12.6), (21.5, -17.0)])[1:]])
WEST_RIM = soft([(7.0, 18.0), (6.7, 19.3), (4.4, 20.2), (1.8, 19.5), (-1.0, 20.6), (-3.4, 18.8), (-3.0, 15.8), (-5.0, 13.0), (-4.2, 9.6), (-6.2, 6.8), (-5.6, 3.4), (-8.4, .6), (-9.4, -4.2), (-7.0, -9.4), (-2.0, -12.2), (4.6, -14.4), (10.0, -18.0), (14.6, -18.5)])
EAST_RIM = soft([(13.0, 18.0), (13.2, 19.2), (15.6, 20.3), (18.6, 19.6), (21.4, 21.0), (24.8, 20.2), (27.4, 22.4), (31.0, 22.0), (35.5, 25.6), (43.0, 27.0), (52.0, 33.0), (72.0, 41.0), (110.0, 60.0)])
NORTH_RIM = soft([(110.0, -40.0), (84.0, -34.0), (62.0, -25.0), (46.0, -22.0), (38.0, -17.6), (32.0, -17.4), (27.0, -14.6), (24.0, -16.4), (21.5, -17.0)])
WEST = np.concatenate([GORGE_W[::-1], WEST_RIM[1:-1]]); EAST = np.concatenate([GORGE_E[::-1], EAST_RIM[1:], NORTH_RIM[:-1]])
CRAG1, CRAG2 = 4.35, 6.6                                       # the two steps of rock behind the pass
STEP1 = np.array([(-30.0, 3.4), (-7.0, 3.4), (-4.2, 2.7), (-2.4, 3.3), (0.0, 3.0), (3.0, 3.0), (3.0, 2.0), (7.4, 2.0), (30.0, 2.0)]); STEP2 = np.concatenate([[(-30.0, -2.2)], soft([(-9.0, -2.2), (-5.6, -1.0), (-3.4, -2.6), (-.6, -1.4), (2.2, -2.9), (4.6, -2.2), (6.6, -4.4), (9.4, -6.6), (13.0, -11.0)]), [(30.0, -14.0)]])
SHELF1, SHELF2 = (np.concatenate([p, [(30.0, -60.0), (-30.0, -60.0)]]) for p in (STEP1, STEP2))
GRID = np.array([list(t) for t in ROWS])


def symbols(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(np.broadcast(x, z).shape, " "); S[on] = GRID[j[on], i[on]]; return S


def outside(x, z): return np.maximum(np.maximum(-x, x - W), np.maximum(-z, z - H))                                        # metres from the board


def middle(z):
    """Middle of the gorge and its half width at the rim."""
    z = np.asarray(z, float); a = np.interp(z, GORGE_W[::-1, 1], GORGE_W[::-1, 0]); b = np.interp(z, GORGE_E[::-1, 1], GORGE_E[::-1, 0]); return (a + b) / 2, (b - a) / 2 + np.maximum(z - 18, 0) * .55


LIP = 22.6                                                     # here the torrent falls into the clouds
HEAD = -8.2                                                    # and here it comes over the head of the gorge
def bed(z): return np.interp(z, [-17, HEAD - .1, HEAD + .1, -1, 12, LIP - .2, LIP + .2], [-2.35, -1.9, BED + .5, BED + .25, BED, BED - .15, DEEP])
def torrent(z): z = np.asarray(z, float); c, h = middle(z); return c + .32 * np.sin(z * .55) + .16 * np.sin(z * 1.3 + 1), 1.05 + .16 * np.sin(z * .8) + np.maximum(z - 15, 0) * .05        # middle and half width of the water


def west_top(x, z):
    """The pass: meadow at 0, the road at 1, the shelf at 2, and behind them the rock climbs in two great steps."""
    y = np.where(z >= 11, 0.0, np.where((z < 5) & (x >= 3), L2, L1)); n = fbm(flat(x, z, .45), 3, 31) - .5; off = ST(outside(x, z), .05, 1.6); y = y + n * .7 * off + np.where((z < 11) & (x < 0), -.12 * np.minimum(-x, 6) * off, 0)
    top = CRAG1 + 1.1 * n + .05 * np.maximum(-z, 0); y = np.where(rim(SHELF1, x, z) > 0, top, y); return np.where(rim(SHELF2, x, z) > 0, CRAG2 + 1.5 * n, y)


def east_top(x, z):
    """The fort: yard at 0, wards at 1 and 2; beyond it the mountain goes on rising to the east."""
    y = np.where((z < 5) | ((x >= 21) & (z < 11)), L2, np.where(z < 11, L1, 0.0)); n = fbm(flat(x, z, .30), 3, 33) - .5; m = fbm(flat(x, z, .085), 3, 34) - .5; e = np.maximum(x - W, 0); s = ST(z, 9.0, 13.0); b = np.where(x > W, L2 * (1 - s), y)
    rise = np.interp(e, [0, 1.2, 3.5, 7, 13, 24, 45, 90], [0, .25, 1.1, 2.7, 6.0, 12.5, 24, 42]) * (.80 + 1.1 * m + .5 * n) * (1 - .55 * ST(z, 14, 34)); back_ = np.maximum(-z, 0); rise = rise + np.interp(back_, [0, .8, 3, 7, 14, 24], [0, .3, 1.7, 2.6, 2.2, 1.6]) * (1 + 1.0 * n) * ST(x, 12, 15)
    stepped = np.floor(rise / 1.35 + n * .8) * 1.35; rise = np.where(rise > .5, rise * .45 + np.maximum(stepped, 0) * .55, rise); return b + rise + n * .5 * ST(outside(x, z), .1, 1.8)


def gorge(x, z):
    """How deep in the gorge a spot lies: 1 at the torrent, 0 at the rim, below 0 outside."""
    c, h = middle(z); return 1 - np.abs(x - c) / h


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); w, e = rim(WEST, x, z), rim(EAST, x, z); g = gorge(x, z); n = fbm(flat(x, z, 1.4), 3, 51) - .5; y = np.where(np.maximum(w, e) > -(4.6 + 3.2 * (fbm(flat(x, z, .21), 2, 57) - .5)), -6.9 + 1.5 * n, DEEP)
    tc, th = torrent(z); q = np.abs(x - tc) - th; floor_ = bed(z) + np.clip(q + .1, 0, 9) * .62 + np.where(q > 0, .55, .30) * n + np.where(q < 0, .14, 0); y = np.where((g > 0) & (z > -18.5) & (z < 27), floor_, y)
    y = np.where(w > 0, west_top(x, z), y); return np.where(e > 0, east_top(x, z), y)


STREAM = [(-15.0, HEAD, -1.72), (HEAD + .1, LIP, None)]                # pieces of the torrent: z0, z1, level (None = WATER)
_shore = None


def _raster():
    global _shore
    if _shore is None: k = 8.0; X, Z = np.meshgrid(1 + (np.arange(160) + .5) / k, -13 + (np.arange(320) + .5) / k); dry = (wild(X, Z) > WATER) | (gorge(X, Z) <= 0) | (Z < HEAD) | (Z > LIP); _shore = (far_from(~dry, 64) - far_from(dry, 64)) / k
    return _shore


def shore(x, z):
    """Metres to the edge of the land, negative in the torrent."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return sample(_raster(), (z + 13) * 8 - .5, (x - 1) * 8 - .5) if np.ndim(x) else float(sample(_raster(), np.array([(z + 13) * 8 - .5]), np.array([(x - 1) * 8 - .5]))[0])


SAG = .34
def ropeway(x): return .03 - SAG * (1 - ((np.asarray(x, float) - 10.0) / 3.05) ** 2)                 # the planks of the rope bridge


def surface(x, z, wade=False):
    """Heights of whatever one stands on, stairs left out."""
    x, z = np.asarray(x, float), np.asarray(z, float); S = symbols(x, z); y = wild(x, z)
    y = np.where(np.isin(S, list("2WT")), L2 + PAVED, y); y = np.where(np.isin(S, list("=yxB")), L1 + PAVED, y); y = np.where(S == "u", ropeway(x), y); y = np.where(S == "U", .05, y); y = np.where(S == "c", L1 + .06 + np.clip(6 - z, 0, 1) * E, y)
    return y


def normal(f, x, z, e=.12): gx, gz = (f(x + e, z) - f(x - e, z)) / (2 * e), (f(x, z + e) - f(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ------------------------------------------------------------------------------------------------------------------------------------
STEPS = dict(s=5, S=5)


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
        elif sym(i, j) not in " cu": c = [c[0], 0.0, 0.0]
        out[(i, j)] = [float(v) for v in c]
    return out


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -16, -22, 60, 52, 14), ("far", -100, -140, 300, 240, 3)):
        zz, xx = np.mgrid[0:int(h * res), 0:int(w * res)]; X, Z = x0 + xx / res, z0 + zz / res; Y = wild(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.55, .65, .52]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = (TURF * (.3 + 1.0 * s[..., None])) * np.clip(1 + Y[..., None] * .06, .3, 1.6); c = np.where((Y < CLOUDS)[..., None], [.86, .90, .95], c); c = np.where((np.abs(X - torrent(Z)[0]) < torrent(Z)[1])[..., None] & (Y > -8)[..., None] & (Y < -1)[..., None], [.3, .6, .65], c)
        if name == "near":
            for k in range(W + 1): i = int((k - x0) * res); c[int(-z0 * res):int((H - z0) * res), i] *= .8
            for k in range(H + 1): i = int((k - z0) * res); c[i, int(-x0 * res):int((W - x0) * res)] *= .8
        print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if LEGEND[sym(x, z)]["passable"]["infantry"]]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T) if sym(*t) not in "sS"], reverse=True)[:8])
