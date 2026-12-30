"""The land of the bell bridge as height fields in metres. wild() is the ground itself: the hill of the tower, the road on its bank, fields, the
river with its ford and its gravel island, and a country that runs on past every edge of the picture. deck() is the back of the bridge. shore()
tells where the river begins at mean water. x east, z south; the camera looks north-north-east."""
import numpy as np
from small import blur, sample, fbm, flat, curve
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
PAVED = .02                                                    # paving lies so much above its level
TURF = np.array([.494, .604, .290])                            # the grass of the meadows, #7e9a4a
BX0, BX1, BZ0, BZ1 = 5.0, 19.0, 7.92, 10.08                    # the bridge from end to end

# --- the river ---------------------------------------------------------------------------------------------------------------------------
_Z = [-420, -260, -140, -90, -56, -36, -20, -8, 0, 6, 9, 11.5, 13.4, 15, 16.6, 18.2, 26, 38, 55, 90, 160]
_X = [120, 74, 46, 33, 21, 21.5, 16.4, 12.2, 11.2, 11.1, 11.9, 12.0, 11.9, 11.7, 12.0, 12.4, 12.4, 8.0, 2.4, -12, -40]
_W = [9, 7.5, 6, 5.2, 4.6, 4.2, 3.9, 3.6, 3.35, 3.4, 3.5, 3.6, 3.7, 4.65, 3.8, 3.6, 3.8, 4.2, 4.8, 6, 8]


def _soft(ys):
    f = curve(_Z, ys) if all(np.diff(ys) > 0) or all(np.diff(ys) < 0) else None; q = np.linspace(-420, 160, 2901); y = np.interp(q, _Z, ys) if f is None else f(q); k = np.exp(-.5 * (np.arange(-30, 31) / 10.0) ** 2); k /= k.sum(); y = np.convolve(np.pad(y, 30, mode="edge"), k, "valid"); return lambda z: np.interp(z, q, y)


_cx, _hw = _soft(_X), _soft(_W)
def mid(z): return _cx(z)
def flow(x, z): d = (_cx(np.asarray(z, float) + .5) - _cx(np.asarray(z, float) - .5)); v = np.stack([d, np.ones_like(d)], -1); return v / np.linalg.norm(v, axis=-1, keepdims=True)      # it runs south


def shore(x, z):
    """Metres to the edge of the river at mean water, negative in it. The quay of the town cuts its east bank short."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); c, w = _cx(z), _hw(z); lean = 1 / np.sqrt(1 + (_cx(z + .5) - _cx(z - .5)) ** 2); P = flat(x, z); near_ = 1 - ST(np.maximum(np.abs(x - 12) - 14, np.abs(z - 9) - 11), 0, 12)
    wob = (fbm(P / 1.9, 2, 12) - .5) * .55 * near_ + (fbm(P / 7, 3, 13) - .5) * 3.4 * (1 - near_) + (fbm(P / .7, 1, 14) - .5) * .12; s = np.abs(x - c) * lean - w + wob * np.where((z > 7) & (z < 11), .35, 1); q = ST(z, -8.5, -6.5) * (z < BZ0 + .02); return np.where((x > c) & (z < BZ0 + .02), s * (1 - q) + q * (x - 15.0), s)


# --- ways ----------------------------------------------------------------------------------------------------------------------------------
ROAD = [(-60, 22), (-34, 15.5), (-18, 11.0), (-8, 9.2), (0, 9.0), (5.2, 9.0)]                                               # 街道: from the west to the bridge
ROAD_E = [(18.8, 9.0), (24, 9.0), (32, 8.6), (44, 5), (58, -4), (74, -10)]
WAYS = [([(3.0, 9.6), (3.0, 11.2), (5.4, 13.4), (7.4, 14.9), (9, 15)], .42), ([(16, 15), (17.6, 14.6), (17.6, 12.6), (18.8, 12.5), (20.3, 12.6)], .42), ([(20.5, 10.6), (20.5, 18.5), (21.5, 24), (27, 32)], .62), ([(4, 7), (4, 5.4), (3.6, 4.6)], .8), ([(5.4, 13.4), (6.6, 17), (5.4, 22), (1, 30)], .40), ([(17.6, 12.6), (17.0, 11)], .3), ([(16.6, 6), (18.4, 4), (17.6, 1.4)], .45), ([(3.6, 4.6), (.8, 5.0), (-4, 5.4), (-9, 8.6)], .32)]


def near(pts, x, z):
    """Metres to a line of points."""
    d = np.full(np.broadcast(x, z).shape, 1e9)
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]): ex, ez = bx - ax, bz - az; t = np.clip(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1); d = np.minimum(d, np.hypot(x - ax - t * ex, z - az - t * ez))
    return d


def road(x, z):
    """How much a spot belongs to the paved road, 0..1 (west of the bridge and far in the east)."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); n = (fbm(flat(x, z, 1.4), 2, 21) - .5) * .5; return np.maximum(1 - ST(near(ROAD, x, z) + n, .78, 1.10), (1 - ST(near(ROAD_E, x, z) + n, .9, 1.25)) * (x > 23.5))


def way(x, z):
    """How much a spot is trodden, 0..1."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); n = fbm(flat(x, z, 1.7), 2, 22) - .5; k = road(x, z)
    for pts, w in WAYS: k = np.maximum(k, 1 - ST(near(pts, x, z) + n * .55, w * .45, w * 1.35))
    return k


# --- fields ---------------------------------------------------------------------------------------------------------------------------------
# name: corners (x, z), direction of the drills in degrees, what grows there
FIELDS = [("wheat", [(-3.3, 11.5), (-.2, 10.95), (4.95, 10.95), (4.95, 16.95), (3.02, 17.1), (3.0, 20.6), (-3.5, 21.3)], 84), ("wheat", [(21.02, 12.02), (23.98, 12.02), (24.15, 17.2), (24.0, 21.2), (21.05, 20.8)], 88), ("wheat", [(-14.5, 12.8), (-4.6, 11.9), (-4.8, 21.6), (-3.8, 27.6), (-10.5, 28.5), (-15.5, 20)], 80),
          ("stubble", [(-30, 17.4), (-16.6, 13.6), (-16.8, 20), (-12, 28.6), (-22, 34)], 40), ("green", [(14.4, 21.5), (20.6, 20.6), (23, 26), (28, 34), (17, 34)], 20), ("wheat", [(4.2, 27), (-9, 29.4), (-6, 41), (1, 40)], 60),
          ("wheat", [(-34, -1), (-17, .5), (-16, 8.2), (-32, 12)], 12), ("green", [(-36, -20), (-18, -17), (-17.5, -1), (-35, -3)], 30), ("wheat", [(-14, -30), (2.5, -26), (4, -13.5), (-13, -13)], -24), ("green", [(-14, -52), (6, -46), (8, -29), (-13, -32.5)], 14), ("stubble", [(-40, -52), (-17, -50), (-16, -33), (-38, -23)], 66),
          ("wheat", [(27, -62), (58, -66), (56, -42), (29, -38)], 8), ("green", [(29, -36), (52, -39), (50, -24), (30, -22)], 40), ("stubble", [(60, -64), (88, -58), (84, -34), (59, -40)], 75), ("wheat", [(56, -30), (84, -30), (88, -12), (62, -14)], 24), ("wheat", [(-10, -98), (18, -96), (13, -60), (-12, -58)], 50), ("green", [(-46, -100), (-14, -98), (-16, -60), (-44, -58)], 5),
          ("wheat", [(40, -108), (84, -112), (80, -74), (42, -74)], 62), ("green", [(90, -110), (140, -96), (128, -60), (92, -66)], 30), ("wheat", [(-84, -80), (-50, -92), (-48, -46), (-80, -40)], 80), ("stubble", [(-6, -150), (28, -148), (30, -104), (-8, -104)], 20), ("wheat", [(58, -168), (120, -160), (112, -120), (56, -118)], 10), ("wheat", [(-70, -160), (-14, -156), (-14, -106), (-66, -108)], 34),
          ("green", [(46, 16), (70, 10), (76, 30), (50, 36)], 20), ("wheat", [(34, 20), (45, 17), (49, 37), (34, 40)], 70), ("wheat", [(66, -8), (92, -6), (90, 12), (72, 8)], 44)]


def inside(poly, x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); c = np.zeros(np.broadcast(x, z).shape, bool); P = np.asarray(poly, float)
    for (ax, az), (bx, bz) in zip(P, np.roll(P, -1, 0)): m = (az > z) != (bz > z); c ^= m & (x < (bx - ax) * (z - az) / (bz - az + 1e-12) + ax)
    return c


def rim(poly, x, z): P = np.asarray(poly, float); return near(np.concatenate([P, P[:1]]), x, z) * np.where(inside(poly, x, z), 1, -1)


def crop(x, z):
    """What grows on a spot: number of the field + 1, 0 for none."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); out = np.zeros(x.shape, int)
    for i, (_, P, _) in enumerate(FIELDS): out[(out == 0) & inside(P, x, z)] = i + 1
    free = (shore(x, z) > 1.0) & (road(x, z) < .05); return out * free


# --- heights ---------------------------------------------------------------------------------------------------------------------------------
def outside(x, z): return np.maximum(np.maximum(-x, x - W), np.maximum(-z, z - H))                                        # metres from the board


def _edge(v, at, w): return 1 - ST(v, at - w, at + w * .55)


def _tier(x, z):
    """The steps the masons made: hill 2, road and town 1, river meadows 0. Walls stand in front of the sharp edges, farther out they turn into banks."""
    w = .03 + 2.6 * ST(-x, 1.8, 6); hill = _edge(z, 6.90, w) * _edge(x, 7.15, .45); bank = _edge(z, np.where(x > BX0, 7.75, 9.90), .03 + 1.5 * ST(-x, 1.8, 6)) * _edge(x, 7.2, .4); s_ = .03 + 2.2 * ST(z, 18.4, 23); n_ = .03 + 2.0 * ST(-z, 5, 8)
    town = np.where(z < BZ0 - .04, 1 - _edge(x, 15.10, n_), 1 - _edge(x, 19.10, s_)); field = .20 * _edge(x, 5.1, .7) * ST(z, 10.0, 10.6); return np.maximum(np.maximum(hill * L2, bank * L1), np.maximum(town * L1, field))


def _far(x, z, s):
    P = flat(x, z); u, v = .5 * (x - 12) - .866 * (z - 9), .866 * (x - 12) + .5 * (z - 9); h = np.interp(u, [-60, -8, 6, 20, 46, 90, 160, 280, 420, 700], [.2, .25, 1.0, 1.5, 3.2, 8, 19, 40, 52, 60]) * (.62 + .76 * fbm(P / 62 + 3, 3, 31)); h = h + (fbm(P / 9, 2, 33) - .5) * .7 * ST(np.abs(u) + np.abs(v), 14, 40)
    h = h + 2.6 * np.exp(-(((x + 5) / 15) ** 2 + ((z + 4) / 13) ** 2)); valley = -.02 + .055 * np.maximum(s, 0) ** 1.25; return np.minimum(h, valley + 3.2 * ST(s, 6, 30) + 60 * ST(s, 14, 90))


def bed(x, z, s):
    """The river bed: deep below the arches, gravel at the ford, an island in front of it."""
    b = np.interp(-s, [0, .5, 1.2, 2.2, 4], [-.35, -.62, -.94, -1.16, -1.30]); n = (fbm(flat(x, z, 1.1), 3, 41) - .5); zz = z + 1.6 * (fbm(flat(x, z, .62), 2, 43) - .5) + 1.7 * (fbm(flat(x, z, 1.9), 2, 46) - .5); xx = x + 1.6 * (fbm(flat(x, z, .62), 2, 45) - .5) + 1.4 * (fbm(flat(x, z, 1.9), 2, 47) - .5); k = ST(zz, 13.0, 14.0) * (1 - .5 * ST(zz, 15.8, 17.3)); b = np.maximum(b, -.50 + n * .16 - 2.0 * (1 - k)); k2 = np.maximum(ST(zz, 11.3, 12.05) * (1 - ST(zz, 14, 14.4)), ST(zz, 15.7, 16.0) * (1 - ST(zz, 16.85, 17.4))) * ST(xx, 8.6, 9.2) * (1 - ST(xx, 14.8, 15.4)); b = np.maximum(b, -.80 + n * .10 - 2 * (1 - k2))
    q = (np.abs((x - 12.0) / 1.02) ** 3 + np.abs((z - 13.0) / 1.04) ** 3) ** (1 / 3) + n * .22; return np.maximum(b, np.interp(q, [0, .7, 1.0, 1.25, 1.9, 2.4], [-.13, -.17, -.25, -.42, -.85, -3]))


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = shore(x, z); P = flat(x, z); out = outside(x, z); k = ST(out, .8, 10.0); t = _tier(x, z); h = t * (1 - k) + np.maximum(_far(x, z, s), -.1) * k
    h = h + ((fbm(P * .42, 3, 5) - .5) * (.05 + .22 * ST(out, 0, 4)) + (fbm(P * 1.7, 2, 6) - .5) * .045) * ST(s, .2, 1.2) * (1 - .8 * way(x, z)); steep = (z < 7.6) * (x < 11) * ST(z, -14, -5); bank_ = np.interp(s, [0, .08, .55, .9, 3], [-.35, .1, 1.6, 2.6, 20]) * steep + np.interp(s, [0, .35, .9, 1.7, 3.2, 6, 20], [-.35, -.17, -.02, .06, 1.0, 4, 30]) * (1 - steep)
    quay = (x > _cx(z)) & (z < BZ0 + .02) & (z > -6.5); return np.where(s < 0, bed(x, z, s), np.where(quay, h, np.minimum(h, bank_)))


def deck(x): return L1 + PAVED + ST(x, 7.7, 10.3) - ST(x, 13.7, 16.3)


def surface(x, z):
    """Heights of whatever one stands on, stairs left out."""
    x, z = np.asarray(x, float), np.asarray(z, float); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(x.shape, " "); G = np.array([list(t) for t in ROWS]); S[on] = G[j[on], i[on]]; y = wild(x, z)
    y = np.where(np.isin(S, list("BabCcd")), deck(x), y); y = np.where(np.isin(S, list("=DkA")), L1 + PAVED, y); return np.where(S == "p", L2 + PAVED, y)


def normal(f, x, z, e=.12): gx, gz = (f(x + e, z) - f(x - e, z)) / (2 * e), (f(x, z + e) - f(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ------------------------------------------------------------------------------------------------------------------------------------
def feet(x, z):
    """Heights of whatever people walk on (metres), for many spots at once."""
    x, z = np.asarray(x, float).ravel(), np.asarray(z, float).ravel(); out = surface(x, z)
    for i, j in ((i, j) for j in range(H) for i in range(W) if sym(i, j) in "sS"):
        m = (np.floor(x) == i) & (np.floor(z) == j)
        if m.any(): lo, hi = levels(i, j); dx, dz = rise(i, j); a, b = x[m], z[m]; t = (a - i if dx > 0 else i + 1 - a) if dx else (b - j if dz > 0 else j + 1 - b); out[m] = lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    return out


def seats(tiles):
    """The planes tile panes lie on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); U, V = (a.ravel() for a in np.meshgrid(g, g)); T = np.array(tiles, float); Y = surface(T[:, :1] + U, T[:, 1:] + V); A = np.linalg.pinv(np.stack([np.ones(36), U - .5, V - .5], 1)); C = Y @ A.T; out = {}
    for (i, j), c in zip(tiles, C):
        if sym(i, j) in "sS": lo, hi = levels(i, j); dx, dz = rise(i, j); c = [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
        out[(i, j)] = [float(v) for v in c]
    return out


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -12, -10, 48, 38, 12), ("far", -140, -260, 300, 330, 1.4)):
        zz, xx = np.mgrid[0:int(h * res), 0:int(w * res)]; X, Z = x0 + xx / res, z0 + zz / res; Y = wild(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.70, .55, .30]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); C = crop(X, Z); kinds = np.array(["none"] + [f[0] for f in FIELDS])[C]
        c = np.full(X.shape + (3,), [.50, .60, .30]); c[kinds == "wheat"] = [.85, .69, .30]; c[kinds == "green"] = [.42, .58, .28]; c[kinds == "stubble"] = [.80, .70, .48]; r = road(X, Z)[..., None]; w_ = way(X, Z)[..., None]; c = c * (1 - .5 * w_) + np.array([.6, .5, .36]) * .5 * w_; c = c * (1 - r) + np.array([.72, .69, .60]) * r; c = c * (.3 + 1.0 * s[..., None]); d = WATER - Y
        c = np.where((d > 0)[..., None], np.array([.25, .50, .56]) * np.clip(1.1 - d * .6, .3, 1)[..., None], c); c = np.where(((Y < FLOOD) & (d <= 0) & (shore(X, Z) < 6))[..., None], c * [.7, .85, 1.1], c)
        if name == "near":
            for k in range(W + 1): i = int((k - x0) * res); c[int(-z0 * res):int((H - z0) * res), i] *= .8
            for k in range(H + 1): i = int((k - z0) * res); c[i, int(-x0 * res):int((W - x0) * res)] *= .8
        print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if LEGEND[sym(x, z)]["passable"]["infantry"]]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T) if sym(*t) not in "sS"], reverse=True)[:14])
