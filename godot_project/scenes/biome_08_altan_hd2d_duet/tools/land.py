"""The steppe as a height field in metres. wild() is the ground itself: the plain at 0 with its slow swells, the two terraces of the camp in the
north-east, the knoll of rock in the north-west, the river with its ford, and the hills out to the horizon. Steep banks are drawn by
steppe.crag() along the edges of the terraces; the field only has to disappear behind them. x east, z south; the camera looks north-north-east,
so everything low lies in the south."""
import numpy as np
from small import blur, sample, fbm, flat, curve, far_from
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
TURF, SAND, EARTH, GRAVEL = np.array([.545, .520, .235]), np.array([.640, .565, .420]), np.array([.560, .440, .300]), np.array([.600, .560, .475])
'''TURF: grass at the end of summer, gold over green.'''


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


# --- the river: a line of points with half a width each. It comes out of the north-west, swings round the foot of the camp and leaves to the south ----------
RIVER = np.array([(150, -235, 7), (96, -190, 6.5), (88, -150, 6), (48, -128, 5.5), (46, -98, 5), (4, -88, 5), (2, -62, 4.6), (-26, -56, 4.2), (-30, -34, 3.6), (-46, -22, 3.2), (-40, -4, 2.8), (-26, -1.5, 2.4), (-15, 5.2, 2.0), (-6, 7.9, 1.65), (0, 7.5, 1.55), (4.4, 7.5, 1.55), (7.4, 7.75, 1.5), (10.0, 8.95, 1.52), (10.6, 11.0, 1.56), (11, 13.0, 2.0), (11, 15.6, 2.0), (10.95, 18, 1.95), (9.8, 21.5, 2.1), (10.6, 26, 2.3), (16, 31, 2.5), (26, 33, 2.7), (40, 40, 3.0), (60, 60, 3.4)], float)


def _flowing(P, n=3):
    for _ in range(n): q = np.stack([P[:-1] * .75 + P[1:] * .25, P[:-1] * .25 + P[1:] * .75], 1).reshape(-1, P.shape[1]); P = np.concatenate([P[:1], q[1:-1], P[-1:]])
    return P


COURSE = _flowing(RIVER, 3)


def _along(x, z, P):
    d = np.full(x.shape, 1e9); h = np.ones(x.shape); s = np.ones(x.shape)
    for a, b in zip(P[:-1], P[1:]):
        ex, ez = b[0] - a[0], b[1] - a[1]; L = ex * ex + ez * ez; t = np.clip(((x - a[0]) * ex + (z - a[1]) * ez) / L, 0, 1); px, pz = x - a[0] - t * ex, z - a[1] - t * ez; q = px * px + pz * pz; m = q < d; d = np.where(m, q, d); h = np.where(m, a[2] + (b[2] - a[2]) * t, h); s = np.where(m, np.sign(ex * pz - ez * px), s)
    return np.sqrt(d), h, s


_maps = {}
def _map(name, x0, z0, w, h, k):
    """The river drawn once on a grid, so that every later question is only a look at it: signed distance, half width, and distance with soft creases."""
    if name not in _maps:
        X, Z = np.meshgrid(x0 + (np.arange(int(w * k)) + .5) / k, z0 + (np.arange(int(h * k)) + .5) / k); m = (COURSE[:, 0] > x0 - 15) & (COURSE[:, 0] < x0 + w + 15) & (COURSE[:, 1] > z0 - 15) & (COURSE[:, 1] < z0 + h + 15); i = np.nonzero(m)[0]; P = COURSE[i[0]:i[-1] + 1]; d, hw, s = _along(X, Z, P); _maps[name] = np.stack([d * s, hw, blur(d - hw, 3.0 * k)], -1)
    return lambda x, z: sample(_maps[name], (np.asarray(z) - z0) * k - .5, (np.asarray(x) - x0) * k - .5)


def river(x, z):
    """Metres to the middle of the river, its half width there, the side: -1 left bank, 1 right bank (looking downstream), and metres to the water with soft creases."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); shape = x.shape; x, z = np.atleast_1d(x), np.atleast_1d(z); near_ = (x > -19) & (x < 47) & (z > -23) & (z < 37); out = np.empty(x.shape + (3,))
    if near_.any(): out[near_] = _map("near", -20, -24, 68, 62, 7.0)(x[near_], z[near_])
    if (~near_).any(): out[~near_] = _map("far", -230, -330, 560, 480, .8)(x[~near_], z[~near_])
    out = out.reshape(shape + (3,)); return np.abs(out[..., 0]), out[..., 1], np.where(out[..., 0] < 0, -1.0, 1.0), out[..., 2]


def ford(x, z): return np.maximum(ST(-np.maximum(np.abs(x - 11.0) - 3.2, np.abs(z - 14.5) - 2.75), -.55, .25), ST(-np.maximum(np.abs(x - 4.5) - 1.15, np.abs(z - 7.5) - 2.6), -.5, .2))          # 1 on the two fords


# --- terraces and slopes ----------------------------------------------------------------------------------------------------------------------------
E1 = np.concatenate([[(12.0, 9.0), (12.0, 0.0)], soft([(12.0, 0.0), (11.3, -2.6), (8.0, -5.4), (9.6, -10.5), (17.0, -15.5), (29.0, -14.6), (40.0, -7.0), (43.0, 3.0), (37.0, 10.4), (30.4, 12.2), (26.6, 10.6), (24.0, 11.0)])[1:-1], [(24.0, 11.0), (16.0, 11.0), (16.0, 9.0)]])
E2 = np.concatenate([[(12.0, 4.0), (12.0, 0.0)], soft([(12.0, 0.0), (12.2, -3.2), (10.8, -6.2), (14.4, -11.0), (24.0, -12.2), (33.6, -9.0), (37.6, -2.0), (34.0, 4.4), (28.0, 5.0), (25.6, 3.4), (24.0, 4.0)])[1:-1], [(24.0, 4.0)]])
W1 = np.concatenate([[(4.0, 4.0), (4.0, 0.0)], soft([(4.0, 0.0), (4.8, -2.8), (2.4, -7.0), (-6.0, -8.6), (-12.4, -4.6), (-11.0, 1.4), (-5.4, 4.6), (-2.0, 3.4), (0.0, 4.0)])[1:-1], [(0.0, 4.0)]])
RAMPS = [((1.0, 4.0, 3.0, 6.0), "n", 0.0, L1), ((10.0, 4.0, 12.0, 6.0), "e", 0.0, L1), ((16.0, 4.0, 19.0, 6.0), "n", L1, L2), ((12.0, 9.0, 16.0, 11.0), "n", 0.0, L1), ((18.0, 11.0, 20.0, 13.0), "n", 0.0, L1)]
GRID = np.array([list(t) for t in ROWS])


def symbols(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(np.broadcast(x, z).shape, " "); S[on] = GRID[j[on], i[on]]; return S


def outside(x, z): return np.maximum(np.maximum(-x, x - W), np.maximum(-z, z - H))                                        # metres from the board


HILLS = [(4, -34, 19, 9, 1.8), (34, -46, 30, 16, 2.6), (-34, -52, 26, 15, 2.4), (62, -18, 24, 20, 3.0), (70, -84, 44, 24, 3.6), (10, -112, 52, 26, 3.4), (-74, -96, 48, 30, 4.4), (-62, -12, 20, 18, 2.8), (120, -60, 40, 44, 4.6), (56, 22, 22, 15, 2.4), (-40, 28, 20, 14, 2.0), (110, -170, 90, 46, 6.0), (-20, -210, 110, 50, 5.6), (-150, -190, 90, 60, 8.0), (210, -130, 80, 70, 8.0)]      # x, z, half widths along and across the picture, height


def plain(x, z):
    """The steppe without river and terraces: level where people fight, slow swells round it, hills that rise towards the horizon."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); o = outside(x, z); off = ST(o, .2, 6); n = fbm(flat(x, z, .11), 3, 31) - .5; m = fbm(flat(x, z, .020), 3, 34) - .5; y = n * 1.5 * off + m * 6.0 * ST(o, 8, 60) * (1 + np.minimum(np.maximum(o - 60, 0) / 300, 1))
    for cx, cz, a, b, h in HILLS: u = (x - cx) * .866 + (z - cz) * .5; v = (x - cx) * .5 - (z - cz) * .866; y = y + h * np.exp(-((u / a) ** 2 + (v / b) ** 2)) * (1 + .5 * m)
    return y


def ramps(x, z):
    """Height of the grassy slopes, and metres to the nearest of them (negative on it)."""
    y = np.full(np.broadcast(x, z).shape, -9.0); d = np.full(y.shape, 99.0)
    for (x0, z0, x1, z1), way, lo, hi in RAMPS: q = -rect(x, z, x0, z0, x1, z1); t = np.clip((z1 - z) / (z1 - z0), 0, 1) if way == "n" else np.clip((x - x0) / (x1 - x0), 0, 1); m = q < d; y = np.where(m, lo + (hi - lo) * t, y); d = np.where(m, q, d)
    return y, d


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); o = outside(x, z); y = plain(x, z); d, h, s, soft_ = river(x, z); n = fbm(flat(x, z, 1.1), 3, 51) - .5
    y = y * ST(soft_, .5, 26) * (d > h)                                        # the river has made its own valley floor
    e1, e2, w1 = rim(E1, x, z), rim(E2, x, z), rim(W1, x, z); soft1 = ST(np.maximum(np.maximum(x - 27, -3.5 - z), 0) + np.maximum(-2.5 - x, 0), .5, 7); step = lambda e: ST(e, -soft1 * 5 - 1e-9, soft1 * 5 + 1e-6) if True else 0; off = ST(o, .1, 2.5); near1 = ST(o, 0, 9)
    roll = (fbm(flat(x, z, .24), 3, 33) - .5) * off; q = step(w1); y = y * (1 - q) + (L1 + roll * 1.2 + near1 * .35 * ST(w1, .5, 4)) * q; q = step(e1); y = y * (1 - q) + (L1 + roll * 1.3 + near1 * .5 * ST(e1, 1, 6)) * q; q = step(e2); y = y * (1 - q) + (L2 + roll * 1.4 + near1 * .9 * ST(e2, 1, 8)) * q
    ry_, rd = ramps(x, z); on = rd <= .001; y = np.where(on, ry_, np.where(rd < 1.2, np.maximum(y, ry_ - rd * 2.1 - .5 * rd * rd), y))
    # banks and bed: a clean cut on the outer side of the bend (left bank), gravel that runs out gently on the inner one
    q = d - h; f = ford(x, z); deep = WATER - np.interp(-q, [0, .25, .7, 1.4, 9], [0, .22, .62, 1.05, 1.5]); shallow = WATER - .115 + .05 * n; b = deep * (1 - f) + shallow * f
    lip = np.where(s < 0, .30, 1.05) * (1 - f) + 1.0 * f; bank = WATER - WATER * np.clip(q / lip, 0, 1) ** .85; flatland = y < .8
    return np.where(q < 0, b + .05 * n, np.where(flatland & (q < lip), np.minimum(np.maximum(bank, WATER) + .03 * n, np.maximum(y, WATER + .02)), y))


def shore(x, z): d, h, s, _ = river(x, z); return d - h                                          # metres to the edge of the water, negative in it


def surface(x, z, wade=False):
    """Heights of whatever one stands on."""
    return wild(np.asarray(x, float), np.asarray(z, float))


def normal(f, x, z, e=.12): gx, gz = (f(x + e, z) - f(x - e, z)) / (2 * e), (f(x, z + e) - f(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ------------------------------------------------------------------------------------------------------------------------------------
SLOPES = "abcdCD"


def feet(x, z, wade=True): x, z = np.asarray(x, float).ravel(), np.asarray(z, float).ravel(); return surface(x, z, wade)


def seats(tiles):
    """The planes tile panes lie on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); U, V = (a.ravel() for a in np.meshgrid(g, g)); T = np.array(tiles, float); Y = surface(T[:, :1] + U, T[:, 1:] + V); A = np.linalg.pinv(np.stack([np.ones(36), U - .5, V - .5], 1)); C = Y @ A.T; out = {}
    for (i, j), c in zip(tiles, C): out[(i, j)] = [float(v) for v in (c if sym(i, j) in SLOPES else [max(c[0], WATER + .01), 0.0, 0.0])]
    return out


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -16, -20, 60, 50, 16), ("far", -150, -240, 380, 330, 3)):
        zz, xx = np.mgrid[0:int(h * res), 0:int(w * res)]; X, Z = x0 + xx / res, z0 + zz / res; Y = wild(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.55, .65, .52]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = (TURF * (.3 + 1.0 * s[..., None])) * np.clip(1 + Y[..., None] * .05, .3, 1.5); c = np.where((shore(X, Z) < 0)[..., None], [.3, .55, .7] + .4 * np.clip(Y[..., None] - WATER + .1, -.5, .3), c)
        if name == "near":
            for k in range(W + 1): i = int((k - x0) * res); c[int(-z0 * res):int((H - z0) * res), i] *= .8
            for k in range(H + 1): i = int((k - z0) * res); c[i, int(-x0 * res):int((W - x0) * res)] *= .8
        print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if LEGEND[sym(x, z)]["passable"]["infantry"]]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T)], reverse=True)[:12]); wet = [(t, sym(*t)) for t in T if float(shore(t[0] + .5, t[1] + .5)) < -.1 and sym(*t) != "w"]; dry = [(x, z) for z in range(H) for x in range(W) if sym(x, z) in "w~" and float(shore(x + .5, z + .5)) > -.1]; print("wet feet", wet, "dry water", dry)
