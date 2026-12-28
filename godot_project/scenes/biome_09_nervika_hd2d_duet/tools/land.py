"""The snow-covered ground as height fields in metres. wild() is everything nature laid down: terrace, slide, shore, the frozen lake with
its winter road, islands and hills that run on past every edge of the picture. plaza() is the snow that the brooms left on the paving of
level 1. shore() tells where the lake begins. x east, z south; the camera looks north-north-east."""
import numpy as np
from small import blur, sample, fbm, flat, curve
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
PAVED = .02                                                    # the paving lies so much above its level

# --- the lake ----------------------------------------------------------------------------------------------------------------------------
COAST = np.array([(12.4, 12.4), (13.6, 11.4), (26, 11.4), (27.4, 13.0), (34, 15.4), (46, 14), (60, 20), (90, 26), (150, 30), (320, 60), (420, -60), (420, -420), (170, -420), (150, -300), (124, -214), (100, -160), (82, -120), (64, -84), (50, -61), (40, -45), (30, -33), (20, -24.5), (10, -18), (0, -13.5),
                  (-7, -9.5), (-11, -3), (-12.6, 4), (-13, 10), (-14, 16), (-15, 22), (-12, 27), (-6, 28.6), (-1, 27), (2.6, 23.4), (5.2, 19.6), (6.9, 16.8), (8.1, 15.0), (9.4, 13.9), (10.9, 13.2)], float)
ISLES = ((-20, -44, 6.5), (3, -70, 10), (-46, -34, 9), (24, -104, 9), (-6, -150, 27), (-62, -112, 17), (52, -196, 15), (-104, -64, 15), (-34, 22, 6), (-30, -230, 22))
TOWN = (-6.0, -150.0)                                         # the island of lights


def _poly(x, z):
    """Metres to the main coast, negative on the lake."""
    d = np.full(x.shape, 1e9); inside = np.zeros(x.shape, bool); P = COAST; Q = np.roll(P, -1, 0)
    for (ax, az), (bx, bz) in zip(P, Q):
        ex, ez = bx - ax, bz - az; t = np.clip(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1); d = np.minimum(d, (x - ax - t * ex) ** 2 + (z - az - t * ez) ** 2); c = (az > z) != (bz > z); inside ^= c & (x < (bx - ax) * (z - az) / (bz - az + 1e-12) + ax)
    return np.sqrt(d) * np.where(inside, 1, -1)


def shore(x, z):
    """Metres to the edge of the lake, negative on the ice."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = _poly(x, z); P = flat(x, z); on = 1 - ST(np.maximum(np.abs(x - 13) - 14, np.abs(z - 13) - 6), 0, 9); s = s + (fbm(P / 9, 3, 12) - .5) * (.9 * on + 5.0 * (1 - on)) * ST(np.abs(s), 60, 0) * np.where((x > 13.5) & (x < 27) & (z > 8) & (z < 13), 0, 1)
    for i, (cx, cz, r) in enumerate(ISLES): d = r - np.hypot(x - cx, (z - cz) * (1.5 if r < 20 else 1.15)) + (fbm(P / 13 + i, 2, 14) - .5) * r * .7; s = np.maximum(s, d)
    return np.maximum(s, np.maximum(-262 - z, -300 - x) + (fbm(P / 60, 2, 15) - .5) * 60)


# --- ways -----------------------------------------------------------------------------------------------------------------------------------
WAYS = [([(-9, 12.6), (-2, 13.2), (3, 12.8), (8, 12.4)], .85), ([(3.4, 12.8), (6, 13.6), (5.6, 16), (3.4, 20), (-3, 25)], .8), ([(2.5, 10.2), (3.0, 12.6)], .95), ([(2.4, 5.2), (2.5, 6)], 1.1), ([(2.4, 5.2), (8, 5.4), (12.9, 5.7), (16.6, 5.4)], .75), ([(8.9, 5.4), (8.9, .5), (16.4, .5), (16.4, 5.4)], .62), ([(6.4, 5.3), (6.4, 4.2)], .6), ([(8.9, .5), (4, .3), (-3, -4), (-10, -12)], .55), ([(4.2, 5.2), (3.2, 3.2), (3.6, .8)], .55), ([(12.5, 6.4), (12.8, 5.2)], 1.3)]
ROAD = [(5.6, 13.6), (8.6, 14.35), (11, 14.75), (14, 15.45), (18, 16.6), (24, 18.0), (34, 19.5), (60, 26)]                 # 冬の道: the marked road over the ice
FAR_ROAD = [(-6, -12.5), (-9, -28), (-8, -60), (-13, -100), (-9, -124)]                                                     # and its sister to the island of lights
TRACKS = [[(2.15, 3.4), (2.15, 6), (2.05, 9.2), (2.5, 11.2), (4.4, 13.0), (7.4, 14.0), (11, 14.75), (14, 15.45), (18, 16.6), (25, 18.1)], [(1.55, 5.2), (1.6, 7), (1.7, 9.4), (1.3, 11.6), (-3, 13.0)], [(15.6, 6.2), (13.9, 6.35), (10.6, 5.9), (6, 5.2), (3.4, 4.9), (2.9, 5.6), (2.8, 7.5), (2.9, 9.6), (3.3, 11.4), (7.8, 12.6)], [(20.8, 9.6), (18, 8.8), (15.8, 9.6), (13.2, 9.7)]]


def near(pts, x, z):
    """Metres to a line of points."""
    d = np.full(np.broadcast(x, z).shape, 1e9)
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]): ex, ez = bx - ax, bz - az; t = np.clip(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1); d = np.minimum(d, np.hypot(x - ax - t * ex, z - az - t * ez))
    return d


def way(x, z):
    """How much a spot is trodden, 0..1."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); n = fbm(flat(x, z, 1.7), 2, 21) - .5; k = np.zeros(x.shape)
    for pts, w in WAYS: k = np.maximum(k, 1 - ST(near(pts, x, z) + n * .7, w * .5, w * 1.15))
    slide = ST(x, .95, 1.35) * (1 - ST(x, 3.65, 4.05)) * ST(z, 5.6, 6.2) * (1 - ST(z, 9.6, 10.6)); return np.maximum(np.maximum(k, slide), 1 - ST(near(ROAD, x, z) + n * .35, .42, .80))


def bare(x, z):
    """Where the paving of the plaza is swept, 1 .. 0 under snow. Zero everywhere else."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); P = flat(x, z); n = (fbm(P * .95, 3, 23) - .5) * 1.5 + (fbm(P * 3.4, 2, 24) - .5) * .5; d = np.hypot((x - 10.9) / 4.6, (z - 9.35) / 1.62) * 1.9 - 2.1
    for pts, w in (([(12.5, 6.8), (12.4, 8.4), (10.5, 9.4)], 1.35), ([(10.5, 9.4), (8.1, 10.2), (8.0, 12.2)], .95), ([(10.5, 9.4), (17.2, 9.0)], .75), ([(12.4, 9.5), (13.0, 12.2)], .80), ([(14.0, 8.4), (15.2, 8.0)], .8)): d = np.minimum(d, near(pts, x, z) - w)
    return (1 - ST(d + n, -.35, .35)) * ((z > 6.9) & (z < 12.05) & (x > 5) & (x < 17.0))


# --- heights ---------------------------------------------------------------------------------------------------------------------------------
def _tier(x, z):
    """Level of the hill as it was before the masons came: terrace, slide, shore, the bed of the brook."""
    slide = 2 - np.clip(z - 6, 0, 4) * .5; slide = np.where((z > 5.7) & (z < 6.3), 2 - (z - 5.7) ** 2 * .4167, slide); slide = np.where((z > 9.6) & (z < 10.4), (10.4 - z) ** 2 * .3125, slide)       # a real slope, softly rounded at head and foot
    edge = np.where(z < 7.02, 2.0, slide * .6 + .42 * (1 - ST(z, 9.6, 11.4))); k = ST(x, 4.0, 4.95); h = np.where(x < 5.0, slide * (1 - k) + edge * k, np.where(z < 7.02, 2.0, 0.0)); return (h + .17 * np.exp(-((x - 4.16) / .20) ** 2) * ST(z, 6.2, 6.9) * (1 - ST(z, 9.0, 10.0))) * E      # the rim of the slide, then the snow that leans against the wall of the plaza


def _far(x, z, s):
    """The land away from the village: a low bank at the lake, meadows, wooded hills in the north-east."""
    P = flat(x, z); h = np.interp(s, [-6, -1.2, -.3, 0, .6, 2.0, 6, 16, 45, 110, 240], [-1.2, -.42, -.13, -.05, .06, .14, .40, 1.5, 4.0, 10, 24]); u = (x - 26) * .62 - (z + 14) * .78; hill = 30 * ST(u, 14, 150) * (.45 + 1.1 * fbm(P / 52, 3, 31)) * ST(s, 3, 60); return h + hill + (fbm(P / 6, 2, 33) - .5) * .5 * ST(s, 1, 8)


def outside(x, z): return np.maximum(np.maximum(-x, x - 27.0), np.maximum(-z, z - 16.0))      # metres from the board


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = shore(x, z); P = flat(x, z); out = outside(x, z); t = _tier(x, z)
    east = ST(x, 18.6, 19.6); t = np.where(z < 7.2, t * (1 - east) + (1 + .95 * (1 - ST(z, 1.0, 6.4))) * E * east, t); lake = np.clip(np.interp(s, [-6, -1.2, -.3, 0, .6, 2.0], [-1.2, -.42, -.13, -.05, .05, .08]), -2, 9); low = z > 11.4; t = np.where(low & (x > 4.9), lake, t + np.minimum(lake, .06 + 9 * (lake < 0)) * ST(z, 9.6, 11.6))
    f = _far(x, z, s); k = ST(out, .6, 9.0); h = t * (1 - k) + f * k; w = way(x, z); near_ = 1 - ST(out, 2, 12)
    h = h + ((fbm(P * .42, 3, 5) - .5) * (.13 + .10 * ST(out, 0, 2)) + (fbm(P * 1.5, 2, 6) - .5) * .07 * (1 - w)) * np.where(s > .3, 1, ST(s, -.8, .3)) * (1 - .45 * ST(out, 1.5, -1.5)) - .055 * w * (s > 0) * near_
    for x0, z0, x1, z1, top, r in ((4.95, .9, 7.95, 3.95, .42, .55), (9.6, .6, 16.3, 4.9, .16, .5), (19.0, 2.2, 24, 7.6, .45, .7)):                                     # drifts at the foot of the buildings, higher on the windward side
        dx, dz = np.maximum(np.maximum(x0 - x, x - x1), 0), np.maximum(np.maximum(z0 - z, z - z1), 0); d = np.hypot(dx, dz); wind = .45 + .9 * ST((x0 - x) + .6 * (z0 - z), -.4, .5); h = h + top * wind * np.exp(-(d / r) ** 1.5) * (.6 + .8 * fbm(P * 1.1, 2, 8)) * (1 - .92 * w) * (z < 7)
    c = np.abs(x - 18 - .16 * np.sin(z * .9)); bed = BROOK_HIGH - .12; k = (1 - ST(c, .50, 1.22)) * (z < 5.08) * (1 - ST(-z, 14, 20)); h = h * (1 - k) + np.minimum(bed - np.maximum(-z - 8, 0) * .16, h) * k      # the brook comes out of the wood
    k = (1 - ST(x, 19.15, 20.2)) * ST(x, 18.4, 18.9) * ST(z, 3.4, 4.9) * (z < 7.4); h = h * (1 - k) + np.where(z < 5.08, np.minimum(h, 1.42), 1.42) * k
    d = near(ROAD, x, z) + (fbm(P * 1.3, 2, 9) - .5) * .5; road = np.interp(d, [0, .62, .86, 1.05, 1.5], [.045, .035, .085, -.02, -.5]) + .03 * (fbm(P * 2.2, 2, 10) - .5); h = np.where(s < .5, np.maximum(h, WATER + road), h)
    d = near(FAR_ROAD, x, z); h = np.where(s < .5, np.maximum(h, WATER + np.interp(d, [0, 1.4, 1.9, 3], [.06, .08, .02, -.6])), h)
    tongue = (fbm(np.stack([(x * .8 + z * .55) * .16, 0 * x, (x * -.55 + z * .8) * .62], -1), 3, 41) - .56) * 1.1 + np.interp(s, [-30, -6, -1.5, 0], [-.10, -.05, .03, .2]) - 1.2 * ST(np.hypot(x - 11, z - 8), 24, 38) * (s < -1); return np.where(s < .2, np.maximum(h, WATER + np.clip(tongue, -.5, .10)), h)      # blown snow lies on the ice in long tongues


def plaza(x, z):
    """Snow on level 1. Where it dips below the paving, the paving shows; so every patch ends in a real edge."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); P = flat(x, z); b = bare(x, z); w = way(x, z); n = fbm(P * 1.2, 3, 6) - .5; h = L1 + PAVED + .135 + .11 * n - .22 * ST(b, .30, .72); wall = np.minimum(np.abs(z - 7.0), np.where(x < 17, np.abs(x - 5.0) + (z > 10) * 9, 9)); h = h + .13 * np.exp(-(wall / .26) ** 1.6) * (.4 + 1.2 * fbm(P * .8, 2, 7)) * (1 - ST(b, .2, .6)) * (np.abs(x - 13) > 2.05)
    east = x > 18.9; h = np.where(east, L1 + .05 + .16 * n + .30 * np.exp(-((z - 7.5) / .6) ** 2) * ST(x, 19.2, 19.8) + .10 * ST(x, 21.6, 25) * (x - 21), h); lap = (1 - ST(z, 7.0, 7.9)) * east; h = h * (1 - lap) + wild(x, np.minimum(z, 7.0)) * lap; return h - .05 * ST(near([(18.8, 9), (22, 9.7)], x, z), .9, .5) * east


def surface(x, z):
    """What people stand on, wherever that is."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(x.shape, " "); G = np.array([list(t) for t in ROWS]); S[on] = G[j[on], i[on]]; top = np.maximum(wild(x, z), WATER); pl = (z >= 7) & (z < 12) & (x >= 5)
    top = np.where(pl, np.where(x < 17, np.maximum(plaza(x, z), L1 + PAVED), plaza(x, z)), top); top = np.where((S == "J") | (S == "="), L1 + .03, top); return np.where(S == "~", np.where(z < 5, BROOK_HIGH, BROOK), top)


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
    for name, x0, z0, w, h, res in (("near", -10, -10, 42, 34, 14), ("far", -140, -260, 340, 300, 2)):
        zz, xx = np.mgrid[0:h * res, 0:w * res]; X, Z = x0 + xx / res, z0 + zz / res; Y = np.maximum(wild(X, Z), WATER)
        if name == "near": Y = np.where((Z >= 7) & (Z < 12) & (X >= 5) & (X < 27), np.maximum(plaza(X, Z), L1 + PAVED), Y)
        gz, gx = np.gradient(Y, 1 / res); l = np.array([-.70, .55, .30]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = np.array([.86, .90, .98]) * (.3 + 1.1 * s[..., None]); c = np.where((Y <= WATER + 1e-6)[..., None], [.20, .42, .55], c); c = np.where(((bare(X, Z) > .5) & (Y < L1 + PAVED + .001))[..., None] if name == "near" else False, c * [.6, .6, .62], c); print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if sym(x, z) not in "f#Hh~nmF"]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T) if sym(*t) not in "sS"], reverse=True)[:10])
