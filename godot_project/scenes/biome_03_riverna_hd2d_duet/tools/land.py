"""The coast as height fields in metres. wild() is the ground itself: the white headland of the lighthouse, the quays, the hill the town climbs,
the bed of the canal and of the sea, islands far out. shore() tells how far a spot lies inside the land (negative = in the water).
x east, z south; the camera looks north-north-east. Nothing here moves: only the bridge, the plank and the ship do, and those are pieces."""
import numpy as np
from small import blur, sample, fbm, flat, curve
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
L1, L2 = 1 * E, 2 * E
PAVED = .02                                                    # paving lies so much above its level
CX0, CX1, QZ = 7.0, 11.0, 13.0                                 # the canal from wall to wall, the south edge of both quays
SCRUB, SAND, CHALK = np.array([.470, .500, .270]), np.array([.835, .770, .590]), np.array([.865, .850, .800])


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


# --- the coast -------------------------------------------------------------------------------------------------------------------------------
ROCK = [(-4.6, 6.6), (-5.6, 3.2), (-5.2, .2), (-3.6, -2.4), (-.8, -4.0), (2.2, -4.3), (4.8, -3.3), (6.3, -1.2), (6.75, 1.4), (6.8, 4.0), (6.95, 6.6)]
TOWN = [(11.0, 13.0), (11.0, -24.0), (14.0, -31.0), (22, -38), (34, -52), (52, -66), (84, -84), (150, -120), (330, -190), (900, -300), (900, 400), (180, 120), (96, 58), (62, 30), (50, 19), (42.0, 13.0)]
ISLES = [(-46, -84, 15, 7, 7.5), (-20, -128, 24, 9, 12.0), (-96, -120, 30, 12, 15.0), (24, -176, 30, 13, 17.0), (-64, -250, 60, 22, 32.0), (-190, -210, 60, 20, 26.0), (60, -330, 90, 26, 44.0), (-10, -56, 3.4, 2.2, 1.7), (-31, -45, 2.6, 1.8, 1.2)]
REEF = [(-6.6, 8.6, .9), (-7.6, 6.0, 1.1), (-6.9, 2.0, .9), (-5.0, -3.6, 1.0), (-1.6, -5.4, .9), (3.4, -5.0, .8), (6.6, -3.2, .6)]


def built(x, z): return np.maximum(rect(x, z, -4.0, 6.0, CX0, QZ), rim(TOWN, x, z))
def rock(x, z): n = (fbm(flat(x, z, .62), 3, 12) - .5) * 1.1 + (fbm(flat(x, z, 1.7), 2, 14) - .5) * .5; return rim(ROCK, x, z) + n * ST(6.9 - x, .1, 1.2)


def shore(x, z):
    """Metres to the edge of the land, negative in the water."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = np.maximum(built(x, z), rock(x, z))
    for a, b, rx, rz, h in ISLES: q = np.hypot((x - a) / rx, (z - b) / rz) + (fbm(flat(x, z, 1.6 / rx), 3, int(rx)) - .5) * .5; s = np.maximum(s, (1 - q) * min(rx, rz))
    for a, b, r in REEF: s = np.maximum(s, r - np.hypot(x - a, z - b))
    return s


def outside(x, z): return np.maximum(np.maximum(-x, x - W), np.maximum(-z, z - H))                                        # metres from the board
def hill(x, z):
    """The slope the town climbs, seen along the camera: metres above the sea."""
    u, v = .5 * (x - 24) - .866 * (z - 3), .866 * (x - 24) + .5 * (z - 3); q = np.maximum(u, 0); h = np.interp(u, [-60, -4, 2, 14, 30, 52, 90, 170, 420], [L1, L1, L1 + .4, 5.6, 10.5, 16, 25, 44, 74]) * (.82 + .36 * fbm(flat(x, z, 1 / 46), 3, 31)); east = ST(v, 26, 90); h = h * (1 - .55 * east) + 6 * east * fbm(flat(x, z, 1 / 60), 2, 35)
    north = ST(-z, 5, 30) * (1 - ST(x, 14, 40)); return np.maximum(h * (1 - .60 * north), L1 * (1 - ST(-z, 20, 40) * .4))


def bed(x, z, s):
    """The sea floor: a shelf of pale sand along the quays, then it falls away, blue green."""
    d = -s; b = np.interp(d, [0, .8, 3, 7, 14, 30, 80], [-1.18, -1.30, -1.55, -2.15, -2.9, -3.6, -3.9]); soft = np.interp(d, [0, .4, 1.4, 3, 7, 14, 30, 80], [-.10, -.55, -1.05, -1.5, -2.15, -2.9, -3.6, -3.9]); n = np.maximum(built(x, z), -99); k = np.clip((rock(x, z) - n) * .8 + .5, 0, 1); b = b * (1 - k) + soft * k
    canal = (x > CX0 - .2) & (x < CX1 + .2) & (z < QZ) & (z > -26); b = np.where(canal, np.maximum(b, -1.62), b); return b + (fbm(flat(x, z, .55), 3, 41) - .5) * .34 + (fbm(flat(x, z, 1.9), 2, 42) - .5) * .10


def wild(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); s = shore(x, z); P = flat(x, z)
    r = rock(x, z); head = np.interp(r, [0, .25, .7, 1.2, 2.0], [-.4, .55, 1.35, 1.86, L2]) + (fbm(P * 1.3, 3, 51) - .5) * .5 * ST(1.9 - r, 0, .9); head = np.minimum(head, np.interp(z, [5.25, 5.9], [2.4, L1 - .03]) + 9 * (z >= 6.02)); q = rect(x, z, -4.0, 6.0, CX0, QZ); t = rim(TOWN, x, z); y = np.where(q > 0, L1, -9.0); y = np.where((r > 0) & (z < 6.02), np.maximum(y, head), y); y = np.where((r > 0) & (z >= 6.02) & (q <= 0), np.maximum(y, np.minimum(head, 1.3)), y)
    on = (x >= 11) & (x < 24.02) & (z >= 0) & (z < 13); up = (x >= 13) & (z < 6); town_ = np.where(on, np.where(up, L2, L1), np.where(z < 0, np.where(x >= 13, np.maximum(hill(x, z), L2 * ST(z, -14, -8)), L1), np.where((z < 6), np.maximum(hill(x, z), L2 - .02), hill(x, z)))); y = np.where(t > 0, np.maximum(y, town_), y)
    for a, b, rx, rz, h in ISLES: e = np.hypot((x - a) / rx, (z - b) / rz) + (fbm(flat(x, z, 1.6 / rx), 3, int(rx)) - .5) * .5; k = np.clip(1 - e, 0, 1); y = np.maximum(y, np.where(k > 0, h * (np.minimum(k * 3.2, 1) * .55 + .45 * k) * (.7 + .6 * fbm(flat(x, z, 3 / rx), 3, 7)) - .2, -9))
    for a, b, r_ in REEF: y = np.maximum(y, np.interp(np.hypot(x - a, z - b), [0, r_ * .6, r_], [.15, -.05, -.45]) if np.ndim(x) == 0 else np.interp(np.hypot(x - a, z - b), [0, r_ * .6, r_, r_ + .02], [.15, -.05, -.45, -9]))
    n = (fbm(P * .5, 3, 5) - .5) * .8 * ST(outside(x, z), 6, 16) * (t > 0); return np.where((s < 0) | (y < -1), np.maximum(bed(x, z, np.minimum(s, -.02)), y), y + n)


def surface(x, z):
    """Heights of whatever one stands on, stairs left out."""
    x, z = np.asarray(x, float), np.asarray(z, float); i, j = np.floor(x).astype(int), np.floor(z).astype(int); on = (i >= 0) & (i < W) & (j >= 0) & (j < H); S = np.full(x.shape, " "); G = np.array([list(t) for t in ROWS]); S[on] = G[j[on], i[on]]; y = wild(x, z)
    y = np.where(np.isin(S, list("=bBfmCcnWF")), L1 + PAVED, y); y = np.where(np.isin(S, list("dP")), L1 + .03, y); y = np.where(np.isin(S, list("w")), .02, y); return np.where(np.isin(S, list("2HKL")), L2 + PAVED, y)


def normal(f, x, z, e=.12): gx, gz = (f(x + e, z) - f(x - e, z)) / (2 * e), (f(x, z + e) - f(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ------------------------------------------------------------------------------------------------------------------------------------
def feet(x, z):
    """Heights of whatever people walk on (metres), for many spots at once."""
    x, z = np.asarray(x, float).ravel(), np.asarray(z, float).ravel(); out = surface(x, z)
    for i, j in ((i, j) for j in range(H) for i in range(W) if sym(i, j) in "sSg"):
        m = (np.floor(x) == i) & (np.floor(z) == j)
        if m.any(): lo, hi = levels(i, j); dx, dz = rise(i, j); a, b = x[m], z[m]; t = (a - i if dx > 0 else i + 1 - a) if dx else (b - j if dz > 0 else j + 1 - b); out[m] = lo + (hi - lo) * (t if sym(i, j) == "g" else (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5) + (.03 if sym(i, j) == "g" else 0)
    return out


def seats(tiles):
    """The planes tile panes lie on: height in the middle and slopes along x and z."""
    g = np.linspace(.12, .88, 6); U, V = (a.ravel() for a in np.meshgrid(g, g)); T = np.array(tiles, float); Y = surface(T[:, :1] + U, T[:, 1:] + V); A = np.linalg.pinv(np.stack([np.ones(36), U - .5, V - .5], 1)); C = Y @ A.T; out = {}
    for (i, j), c in zip(tiles, C):
        if sym(i, j) in "sSg": lo, hi = levels(i, j); dx, dz = rise(i, j); c = [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
        elif sym(i, j) != " ": c = [c[0], 0.0, 0.0]
        out[(i, j)] = [float(v) for v in c]
    return out


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -14, -14, 60, 40, 9), ("far", -240, -360, 520, 460, .9)):
        zz, xx = np.mgrid[0:int(h * res), 0:int(w * res)]; X, Z = x0 + xx / res, z0 + zz / res; Y = wild(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.55, .65, .52]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = np.where((rock(X, Z) > 0)[..., None], CHALK, SCRUB) * (.3 + 1.0 * s[..., None]); d = WATER - Y
        c = np.where((d > 0)[..., None], SAND * np.exp(-np.maximum(d, 0)[..., None] * [1.4, .40, .36]) + np.array([.02, .20, .20]) * (1 - np.exp(-np.maximum(d, 0)[..., None])), c)
        if name == "near":
            for k in range(W + 1): i = int((k - x0) * res); c[int(-z0 * res):int((H - z0) * res), i] *= .8
            for k in range(H + 1): i = int((k - z0) * res); c[i, int(-x0 * res):int((W - x0) * res)] *= .8
        print(name, Y.min().round(2), Y.max().round(2)); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
    T = [(x, z) for z in range(H) for x in range(W) if LEGEND[sym(x, z)]["passable"]["infantry"]]; d = feet([x + .5 for x, z in T], [z + .5 for x, z in T]) - [level(x, z) for x, z in T]
    print("feet off their level:", sorted([(round(abs(float(v)), 3), t, sym(*t)) for v, t in zip(d, T) if sym(*t) not in "sSg"], reverse=True)[:6])
