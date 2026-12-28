"""The natural ground as one height field in metres: the oasis, the ledge behind the plaza, the terrace of the gate, dunes that run on
past every edge of the picture, and the wide valley in the north-east where a distant city lies."""
import numpy as np
from small import blur, sample, fbm, flat, far_from
from board import *

SM = lambda a: a * a * (3 - 2 * a)
ST = lambda x, a, b: SM(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
WIND = np.array([.866, .5])                                  # over the ground, from the left of the picture to its right
LEE = .62                                                     # slope of the slip face


def crest(p, sharp=.74):
    """One dune in profile: a long climb, a sharp crest, a short slip face. p counts dunes, result 0..1."""
    t = p - np.floor(p); return np.where(t < sharp, SM(np.clip(t / sharp, 0, 1)) * .35 + (t / sharp) ** 1.35 * .65, 1 - (t - sharp) / (1 - sharp))


def dunes(x, z):
    """Long dunes that wander, with smaller ones on their backs."""
    P = flat(x, z); u, v = x * WIND[0] + z * WIND[1], -x * WIND[1] + z * WIND[0]; w1, w2 = fbm(P / 62, 3, 51) - .5, fbm(P / 27, 2, 53) - .5; big = crest(u / 58 + 1.45 * w1 + .20 * w2 + .36, .72); a1 = 8.4 * ST(fbm(P / 85, 2, 55), .22, .62)
    q = fbm(P / 23, 2, 57) - .5; small = crest(u / 17.5 + 1.15 * w2 + .55 * q + .05 * v / 10, .76); a2 = 2.0 * ST(fbm(P / 36, 2, 59), .32, .62) * (.25 + .75 * np.clip(1 - big, 0, 1)); return big * a1 + small * a2 + (fbm(P / 7, 2, 61) - .5) * .25


def _steps(x, z):
    """Level of the land the board is cut into: 0 west and south, the ledge at 1, the gate terrace at 2. The steps soften to the north."""
    # built edges change their level a hand's breadth inside the stones, where no sand is laid
    n = np.clip(-np.asarray(z, float) - .8, 0, 60); w = .10 + n * .55; a = ST(x, 4.0 - w * 1.2, 4.0 + w * .3); k = np.clip(n * 4, 0, 1); b = ST(x, 9.06 * (1 - k) + (9.0 - w) * k, 9.18 * (1 - k) + (9.0 + w * .4) * k); down = 1 - ST(z, 5.72, 5.88); mid = ST(x, 4.08, 4.18) * (1 - down) * (1 - ST(z, 10.72, 10.88)); return ((a + b) * down + mid) * E


def _want(x, z):
    """The height every spot would like to have, before it is worn smooth (only the lowest level and the pool)."""
    ix, iz = np.floor(x).astype(int), np.floor(z).astype(int); on = (ix >= 0) & (ix < W) & (iz >= 0) & (iz < H); tab = np.array([[{"~": DEEP, "k": DEEP * .9, "w": SHELF}.get(sym(i, j), 0.0) for i in range(W)] for j in range(H)]); tab[11, 12:16] = SHELF; tab[11, 10:12] = np.where(np.arange(2) == 1, 0.0, 0.0)
    q = np.hypot((x - 11.2) / 8.6, (z - 14.6) / 5.4); out = np.where(q < .80, DEEP, np.where(q < 1.0, SHELF, 0.0)); return np.where(on, tab[np.clip(iz, 0, H - 1), np.clip(ix, 0, W - 1)], out)


def _raster(x0, z0, w, h, res):
    zz, xx = np.mgrid[0:int(h * res) + 1, 0:int(w * res) + 1]; X, Z = x0 + xx / res, z0 + zz / res; P = flat(X, Z); wx, wz = (fbm(P * .85, 3, 3) - .5) * .50, (fbm(P * .85, 3, 7) - .5) * .50; f = blur(_want(X + wx, Z + wz), .30 * res); wet = np.clip(f / -.10, 0, 1); f += (fbm(P * .55, 3, 21) - .5) * .16 * wet + (1 - wet) * .035 * (fbm(P * 1.3, 2, 9) - .5)
    lo, hi = np.full(f.shape, -9.0), np.full(f.shape, 9.0)                                      # the picture must not contradict the rules
    for j in range(H):
        for i in range(W):
            r = {"~": (-9, -.72), "w": (-.62, -.42), "k": (-9, -.72)}.get(sym(i, j), (-.05, .06) if sym(i, j) in ".,gP" else None)
            e = .30 if sym(i, j) in "wg" or any(sym(i + a, j + b) in "wg~" for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) else .10
            if r is not None: sl = np.s_[int(np.ceil((j + e - z0) * res - 1e-6)):int((j + 1 - e - z0) * res) + 1, int(np.ceil((i + e - x0) * res - 1e-6)):int((i + 1 - e - x0) * res) + 1]; lo[sl], hi[sl] = r[0] * E, r[1] * E
    f = np.clip(f, lo, hi); return np.clip(blur(f, .14 * res), lo - .03, hi + .03)


BOX = (-8.0, 4.0, 40.0, 22.0, 16); _low = _raster(*BOX); _water = far_from(_low[::2, ::2] < WATER) / 8.0; _dry = far_from(_low[::2, ::2] >= WATER) / 8.0


def pool(x, z):
    """Metres to the edge of the water, negative inside."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); i, j = (z - BOX[1]) * 8, (x - BOX[0]) * 8; out = np.maximum(np.maximum(BOX[0] - x, x - BOX[0] - BOX[2]), np.maximum(BOX[1] - z, z - BOX[1] - BOX[3])); return sample(_water, i, j) - sample(_dry, i, j) + np.maximum(out, 0)


def away(x, z): return np.maximum(np.maximum(-2.0 - x, x - 33.0), np.maximum(-5.0 - z, z - 20.5))      # metres from the inhabited part


def bed(x, z):
    """Height of the natural ground. Under the masonry it lies a hand below the stones."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); inside = (x > BOX[0]) & (x < BOX[0] + BOX[2]) & (z > BOX[1]) & (z < BOX[1] + BOX[3]); low = np.where(inside, sample(_low, (z - BOX[1]) * BOX[4], (x - BOX[0]) * BOX[4]), 0.0); step = _steps(x, z); s = np.where(step > .001, step, low)
    ramp = ST(z, 1.75, 2.1) * (1 - ST(z, 3.9, 4.25)); t = np.clip(x - 3.0, 0, 1); s = np.where((x > 2.6) & (x < 4.4), s * (1 - ramp) + t * E * ramp, s)
    d = away(x, z); east = ST(x, 22, 24) * (E * ST(z, 14.2, 11.0) + E * ST(z, 7.0, 5.5)); s = np.where(east > .001, np.maximum(s, east * (1 - ST(x, 36, 48))), s)
    P = flat(x, z); s = s + (1 - ST(-d, -.5, 2.5)) * 0 + np.clip(d / 5 + .15, 0, 1) * .5 * (fbm(P * .22, 3, 5) - .5) * ST(d, -2, 2)
    k = ST(d, .5, 17); valley = -21.0 * ST((x - 14) * .5 - (z + 6) * .866, 8, 62) * ST((x - 14) * -.866 - z * .5, 84, 44); hill = dunes(x, z); return s * (1 - ST(d, 6, 40) * .5) + k * hill * (1 - .72 * ST(-valley, 6, 16)) + valley


def normal(x, z, e=.25):
    gx, gz = (bed(x + e, z) - bed(x - e, z)) / (2 * e), (bed(x, z + e) - bed(x, z - e)) / (2 * e); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- feet ---------------------------------------------------------------------------------------------------------------------------------
def foot(x, z):
    """Height of whatever people walk on at a spot of the board (metres)."""
    i, j = int(np.floor(x)), int(np.floor(z)); s = sym(i, j)
    if s in "sS":
        lo, hi = levels(i, j); dx, dz = rise(i, j); t = (x - i if dx > 0 else i + 1 - x) if dx else (z - j if dz > 0 else j + 1 - z); return lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    if s == "k": return .02
    if s in "TMlc2LG": return level(i, j) + .02
    return float(bed(x, z))


def seat(i, j):
    """The plane a tile pane lies on: height in the middle and slopes along x and z."""
    s = sym(i, j)
    if s in "sSr": lo, hi = levels(i, j); dx, dz = rise(i, j); return [(lo + hi) / 2 + .02, (hi - lo) * dx, (hi - lo) * dz]
    if s in "kTMlc2LG": return [foot(i + .5, j + .5), 0.0, 0.0]
    g = np.linspace(.12, .88, 6); X, Z = np.meshgrid(i + g, j + g); Y = bed(X, Z).ravel(); A = np.stack([np.ones(36), X.ravel() - i - .5, Z.ravel() - j - .5], 1); c, *_ = np.linalg.lstsq(A, Y, rcond=None); return [float(v) for v in c]


if __name__ == "__main__":
    import sys
    from PIL import Image
    for name, x0, z0, w, h, res in (("near", -12, -10, 46, 40, 20), ("far", -160, -220, 340, 280, 3)):
        zz, xx = np.mgrid[0:h * res, 0:w * res]; X, Z = x0 + xx / res, z0 + zz / res; Y = bed(X, Z); gz, gx = np.gradient(Y, 1 / res); l = np.array([-.55, 1.0, .42]); l /= np.linalg.norm(l); n = np.stack([-gx, 1 + 0 * gx, -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ l, 0, 1); c = np.array([.87, .72, .47]) * (.3 + .8 * s[..., None]); wt = Y < WATER; c = np.where((wt & (Z > 4) & (abs(X) < 40))[..., None], [.1, .5, .55], c); c = c * np.clip(1 + Y[..., None] * .015, .5, 1.3); print(name, Y.min(), Y.max()); Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "land_%s.png" % name)
