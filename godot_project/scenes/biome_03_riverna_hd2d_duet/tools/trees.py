"""Cypresses, olive trees with silver leaves, laurels, lemon trees in pots, bougainvillea on walls, beds of flowers, dry grass, and the trees that
run on over the hills. Foliage is cut from one sheet of small pixel drawings. A crown is many small cards that lean every way, but the light
sees round cushions, because each card carries the normal of the cushion and of the whole crown."""
import numpy as np
from kit import *

WHITE_ = np.array([.60, .60, .60])                                            # with this tint a drawing shows its own colours
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
CELL, SHEET = 64, 1024                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(linden=(0, 0, 1, 1, 6), hedge=(6, 0, 1, 1, 4), bush=(10, 0, 1, 1, 3), ivy=(13, 0, 1, 1, 3), grass=(0, 1, 1, 1, 5), tall=(5, 1, 1, 1, 3), flower=(8, 1, 1, 1, 5), box=(13, 1, 1, 1, 3), reed=(0, 2, 1, 2, 5), poplar=(5, 2, 2, 5, 2), far=(9, 2, 2, 2, 3), row=(9, 4, 3, 1, 2), olive=(0, 4, 1, 1, 5), lemon=(0, 5, 1, 1, 5), net=(0, 6, 1, 1, 4), rose=(9, 5, 1, 1, 3))
r_ = np.random.default_rng(4)


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def cone(c, prof, n=9, turn=0.0):
    """A plain body of rings: prof = (height, radius) from below, closed at the top."""
    a = np.arange(n) * 2 * np.pi / n + turn; c = np.asarray(c, float); V = np.concatenate([np.stack([r * np.sin(a), 0 * a + y, r * np.cos(a)], 1) for y, r in prof] + [[[0, prof[-1][0] + .02, 0]]]) + c; F = []
    for i in range(len(prof) - 1):
        for j in range(n): k = (j + 1) % n; F += [[i * n + j, i * n + k, i * n + n + k], [i * n + j, i * n + n + k, i * n + n + j]]
    m = (len(prof) - 1) * n; return V, np.array(F + [[m + j, m + (j + 1) % n, len(V) - 1] for j in range(n)])


# --- foliage --------------------------------------------------------------------------------------------------------------------------------
def tuft(M, c, size, name, tint, n, w=(.62, .95), g="leaf", low=.46, sway=.30, r=None, face=.66, heart=None, lum=1.0, open_=.40, roll=180, inner=.18):
    """A cushion of foliage: n cards over the ellipsoid `size`, dark below and inside, light on top. heart: middle of the crown it belongs to."""
    r = r or r_; c, size = np.asarray(c, float), np.asarray(size, float); i = np.arange(n) + .5; a = i * 2.39996 + r.uniform(0, 6.28); y = np.clip(1 - 1.86 * i / n + r.uniform(-.1, .1, n), -.86, 1); q = np.sqrt(np.clip(1 - y * y, 0, 1)); d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1); k = np.where(r.random(n) < inner, r.uniform(.25, .6, n), r.uniform(.74, 1.02, n))[:, None]; p = c + d * size / 2 * k
    nn = unit(d / size * size.mean()); nn = unit(nn * .8 + UP * .25 + (unit(p - heart) * .95 if heart is not None else 0)); see = (d @ BACK) * .6 + d[:, 1] * .4; yaw = np.radians(np.where(r.random(n) < face, r.uniform(-30, 30, n), r.uniform(-85, 85, n))); tilt = np.radians(r.uniform(-14, 40, n) + 30 * np.clip(d[:, 1], 0, 1)); ro = np.radians(r.uniform(-roll, roll, n))
    R0 = RIGHT * np.cos(yaw)[:, None] + BACK * np.sin(yaw)[:, None]; F0 = np.cross(R0, UP); U0 = UP * np.cos(tilt)[:, None] - F0 * np.sin(tilt)[:, None]; rt = R0 * np.cos(ro)[:, None] + U0 * np.sin(ro)[:, None]; ut = U0 * np.cos(ro)[:, None] - R0 * np.sin(ro)[:, None]
    s = r.uniform(*w, n) * (1 - .15 * (k[:, 0] < .65)); cl = cell(name, r.integers(0, 12, n)); cl = np.where((r.random(n) < .5)[:, None], cl, cl[:, [2, 1, 0, 3]]); lu = (low + (1.08 - low) * np.clip(.52 + .50 * d[:, 1], 0, 1)) * np.where(k[:, 0] < .65, .62, 1.0) * lum; t = np.asarray(tint, float) * (lu * r.uniform(.86, 1.14, n))[:, None] * (1 + r.normal(0, .035, n)[:, None] * np.array([1.0, .2, -.8]))
    o = np.argsort(p @ BACK); M.cards(p[o], nn[o], rt[o], ut[o], np.stack([s, s], 1)[o], cl[o], t[o], (sway * (.45 + .55 * np.clip(d[:, 1] * .5 + .5, 0, 1)))[o], g); M.ghost(c, size * .92, open_)


def body(M, c, size, near=True):
    """What a cushion does to the sun: a plain lump, and the stage finds out with it who stands behind the crown."""
    v, f = ICO[1]; was = M.tag; M.tag = "leaf."; M.cast(v * np.asarray(size, float) / 2 * .86 + np.asarray(c, float), f, "shade" if near else "shadefar"); M.tag = was


def limb(M, a, b, r0, r1, bend=.0, seed=0, g="world", seg=8, n=7, tint=None):
    r = np.random.default_rng(seed); a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, n); L = np.linalg.norm(b - a); side = unit(np.cross(b - a, UP) + 1e-6); P = a + (b - a) * t[:, None] + np.outer(np.sin(np.pi * t) * bend * L, UP) + np.outer(np.sin(t * 5 + seed) * .03 * L * np.sin(np.pi * t), side); M.tube("bark", P, r0 + (r1 - r0) * t ** .8, tone(rgb("#75624e"), .06) if tint is None else tint, seg, g=g, wob=.05); return P


def broad(M, c, h=6.0, seed=0, wide=1.0, near=True, first=.24, dens=1.0, col=None, lean=(0, 0), art="linden"):
    """月桂樹、オリーブ: a stout stem with roots, limbs that rise steeply, a broad crown. All round, for any place and any turn. art: which drawing its leaves have."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); g, w = ("leaf", "world") if near else ("farleaf", "town"); k = h / 6.0; bark = tone(rgb("#75624e"), .05); f0 = h * first; R0 = h * .30 * wide; mid = c + UP * (f0 + (h - f0) * .47) + np.array([lean[0], 0, lean[1]]) * h * .12; top = c + UP * f0 * 1.15; t = np.linspace(0, 1, 7)
    M.tube("bark", c + np.outer(t * f0 * 1.2 - .12, UP) + np.outer(np.sin(t * 3 + seed) * .03 * k, RIGHT), np.interp(t, [0, .10, .25, .6, 1], [.34, .255, .215, .195, .20]) * k ** .85, bark, 12 if near else 7, g=w, wob=.07, shadow=False)
    if near:
        for q in range(6): a = q * 1.047 + r.uniform(-.25, .25); d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("bark", [c + d * .10 * k + UP * .34 * k, c + d * .26 * k + UP * .11 * k, c + d * .52 * k ** .8 - UP * .05], np.array([.10, .085, .022]) * k ** .8, bark * .94, 6, g=w, shadow=False)
    M.cast(*cone(c - UP * .1, [(0, .26 * k), (f0 * 1.2, .18 * k)], 6), "shade" if near else "shadefar")
    # cushions: a ring at the widest place, a ring above it, the cap, some that hang low
    spots = [(0, 1.0, .0, 1.05)]; m0 = 6 if h > 3.4 else 5; m1 = 4 if h > 3.4 else 3
    for q in range(m0): spots.append((q * 6.283 / m0 + r.uniform(-.2, .2), .74 + r.uniform(-.06, .06), -.24 + r.uniform(-.10, .10), r.uniform(.84, 1.0)))
    for q in range(m1): spots.append((q * 6.283 / m1 + .6 + r.uniform(-.25, .25), .50, .34 + r.uniform(-.07, .07), r.uniform(.80, .96)))
    spots.append((r.uniform(0, 6), .14, .72, .78)); H_ = (h - f0) * .5; P = []
    for i, (a, e, y, z) in enumerate(spots): e = 0 if i == 0 else e; P.append((mid + np.array([np.cos(a) * e * R0, y * H_, np.sin(a) * e * R0]), z))
    for i, (p, z) in enumerate(P[1:]):
        if near or i % 2 == 0: limb(M, top - UP * .1 * k * (i % 3), p - UP * .10 * h * z, (.125 - .05 * (i > m0)) * k ** .85, .030 * k, .06, seed * 7 + i, w, 7 if near else 4, 6 if near else 4, bark * .92)
    base = np.ones(3) if col is None else np.asarray(col); s0 = h * (.38 if h > 3.4 else .46) * wide ** .7; cw = np.array([.105, .165]) * h ** .72 * 1.32 + .12; cw = np.array([.62, .98]) * np.clip(k ** .45, .62, 1.15)
    for i, (p, z) in enumerate(P):
        size = np.array([s0, s0 * .74, s0]) * z * (1.12 if i == 0 else 1); n = int((34 if i else 26) * dens * z * np.clip(k ** .8, .45, 1.35)) if near else 9; tuft(M, p, size, art, WHITE_ * base, n, cw if near else cw * 1.7, g, r=r, heart=mid - UP * H_ * .35, sway=.26, inner=.16 if i else .6); body(M, p, size, near)
    return mid


def olive(M, c, h=3.0, seed=0, near=True): return broad(M, c, h, seed, 1.12, near, first=.26, dens=.86, col=[1.0, 1.0, 1.0], art="olive")


def cypress(M, c, h=5.0, seed=0, near=True):
    """糸杉: a dark flame that never spreads."""
    r = np.random.default_rng(seed + 300); c = np.asarray(c, float); g, w = ("leaf", "world") if near else ("farleaf", "town"); M.tube("bark", [c - UP * .1, c + UP * h * .16, c + UP * h * .6], np.array([.030, .022, .008]) * h, tone(rgb("#7d6a55"), .05), 7 if near else 5, g=w, shadow=False); m = 6 if near else 3
    for i in range(m):
        f = i / (m - 1); y = h * (.17 + .70 * f); q = h * .150 * np.interp(f, [0, .25, .6, 1], [.82, 1, .80, .40]) + .10; p = c + UP * y; size = (q, h * (.30 if near else .50), q); tuft(M, p, size, "hedge", WHITE_ * [1.12, 1.20, 1.0], 22 if near else 8, (.34, .56) if near else (.7, 1.1), g, r=r, heart=c + UP * h * .42, sway=.30, face=.8, low=.55); body(M, p, size, near)


def pot(M, c, s=.42, kind="lemon", seed=0, tint=None):
    """A clay pot with a lemon tree, a laurel ball or flowers."""
    c = np.asarray(c, float); t = tone(rgb("#c56a45") if tint is None else tint, .06); M.lathe("tile", c, np.array([(0, .30), (.06, .34), (.55, .46), (.64, .52), (.72, .52), (.74, .44)]) * s, t, 12); r = np.random.default_rng(seed + 9)
    if kind == "flowers": tuft(M, c + UP * s * .98, np.array([1.25, .75, 1.25]) * s, "box", WHITE_, 9, (s * .7, s * 1.0), roll=20, r=r, sway=.08); return
    M.tube("bark", [c + UP * s * .6, c + UP * s * 1.5, c + UP * s * 2.0], .035, rgb("#7d6a55"), 5, shadow=False); size = np.array([1.5, 1.35, 1.5]) * s; tuft(M, c + UP * s * 2.45, size, kind, WHITE_, 20, (s * .8, s * 1.15), r=r, sway=.14); body(M, c + UP * s * 2.45, size)


def bloom(M, fr, pts, seed=0, s=(.24, .40), g="leaf", name="rose", d=(.05, .16)):
    """Bougainvillea on a wall: drifts of flowers that hang over the edge of the lime. pts = (s, y) in the frame."""
    r = np.random.default_rng(seed + 70); P = np.asarray(pts, float); n = len(P); p = fr(P[:, 0], P[:, 1], r.uniform(*d, n)); ro = r.uniform(0, 6.28, n); rt = np.cos(ro)[:, None] * fr.r + np.sin(ro)[:, None] * UP; ut = -np.sin(ro)[:, None] * fr.r + np.cos(ro)[:, None] * UP; z = r.uniform(*s, n); M.cards(p, unit(fr.out + UP * .3 + r.normal(0, .25, (n, 3))), rt, ut, np.stack([z, z], 1), cell(name, r.integers(0, 3, n)), WHITE_ * r.uniform(.84, 1.14, (n, 1)), .05, g)


# --- hedges, shrubs ------------------------------------------------------------------------------------------------------------------------
def hedge(M, a, b, h=.85, d=.55, seed=0, g="leaf", ground=None, bloom=False, dens=1.0):
    """生垣: clipped hornbeam, square-shouldered, a little uneven."""
    r = np.random.default_rng(seed + 40); a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm((b - a)[[0, 2]]); dr = unit((b - a) * [1, 0, 1]); sd = np.cross(dr, UP); n = int(L * 34 * dens * (h + d)); u = r.uniform(-.02, 1.02, n); q = r.random(n); y = np.where(q < .42, h * r.uniform(.90, 1.04, n), h * r.uniform(.06, .96, n)); e = np.where(q < .42, r.uniform(-.5, .5, n), np.where(q < .92, .5, -.5) * np.sign(sd @ BACK)) * d * r.uniform(.86, 1.06, n); gy = (lambda p: 0 * p[:, 0] + a[1] + (b[1] - a[1]) * u) if ground is None else (lambda p: ground(p[:, 0], p[:, 2])); p = a + (b - a) * u[:, None] + sd * e[:, None]; p[:, 1] = gy(p) + y; nn = unit(np.where((q < .42)[:, None], UP * 1.0, sd * np.sign(e)[:, None] + UP * .15) + r.normal(0, .22, (n, 3)))
    ya = np.radians(r.uniform(-34, 34, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; tl = np.radians(np.where(q < .42, r.uniform(25, 60, n), r.uniform(-10, 20, n))); U0 = UP * np.cos(tl)[:, None] - np.cross(R0, UP) * np.sin(tl)[:, None]; s = r.uniform(.34, .52, n); cl = cell("hedge", r.integers(0, 9, n)); o = np.argsort(p @ BACK); lum = (.52 + .56 * np.clip(y / h, 0, 1)) * r.uniform(.86, 1.14, n); M.cards(p[o], nn[o], R0[o], U0[o], np.stack([s, s], 1)[o], cl[o], (WHITE_ * lum[:, None])[o], .06, g)
    if bloom: m = int(L * 9); u = r.random(m); p = a + (b - a) * u[:, None] + sd * (np.sign(sd @ BACK) * d * .52); p[:, 1] = gy(p) + h * r.uniform(.3, 1.0, m); M.cards(p, np.repeat(unit(BACK + UP)[None], m, 0), np.repeat(RIGHT[None], m, 0), np.repeat(UP[None], m, 0), np.repeat(r.uniform(.22, .36, m)[:, None], 2, 1), cell("rose", r.integers(0, 3, m)), WHITE_ * 1.05, .08, g)
    m = max(1, int(L / 1.2)); f = np.array([[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1], [3, 2, 6], [3, 6, 7], [1, 5, 6], [1, 6, 2], [0, 3, 7], [0, 7, 4]])
    for i in range(m): q0, q1 = a + (b - a) * i / m, a + (b - a) * (i + 1) / m; y0, y1 = (q0[1], q1[1]) if ground is None else (float(ground(q0[0], q0[2])), float(ground(q1[0], q1[2]))); e = sd * d * .40; V = np.array([[*(q0 - e)[[0]], y0, (q0 - e)[2]], [(q1 - e)[0], y1, (q1 - e)[2]], [(q1 - e)[0], y1 + h * .92, (q1 - e)[2]], [(q0 - e)[0], y0 + h * .92, (q0 - e)[2]], [(q0 + e)[0], y0, (q0 + e)[2]], [(q1 + e)[0], y1, (q1 + e)[2]], [(q1 + e)[0], y1 + h * .92, (q1 + e)[2]], [(q0 + e)[0], y0 + h * .92, (q0 + e)[2]]]); M.cast(V, f, "shade" if g == "leaf" else "shadefar"); M.ghosts.append((V if M.at is None else V @ M.at[0].T + M.at[1], f, .12))
    # the dark heart behind the leaves
    M.box("bark", (a + b) / 2 + UP * (h * .42) + (0 if ground is None else UP * (float(ground((a + b)[0] / 2, (a + b)[2] / 2)) - (a + b)[1] / 2)), (L * .98, h * .80, d * .62), rgb("#2c3a1c"), np.stack([dr, UP, -sd], 1), bevel=0, g="world" if g == "leaf" else "town", shadow=False) if abs(b[1] - a[1]) < .05 and ground is None or L < 1.6 else None


def shrub(M, c, s=.8, seed=0, g="leaf", name="bush", n=15, col=None): c = np.asarray(c, float); r = np.random.default_rng(seed + 60); tuft(M, c + UP * s * .36, np.array([1.1, .86, 1.1]) * s, name, WHITE_ if col is None else col, n, (s * .52, s * .80), g, r=r, roll=26, sway=.12, open_=.3, face=.9); body(M, c + UP * s * .34, np.array([1.0, .8, 1.0]) * s, g == "leaf")


def ivy(M, fr, pts, seed=0, s=(.20, .34), g="leaf"):
    """Ivy or roses on a wall: small cards that lie on it. pts = (s, y) in the frame."""
    r = np.random.default_rng(seed + 70); P = np.asarray(pts, float); n = len(P); p = fr(P[:, 0], P[:, 1], r.uniform(.03, .10, n)); ro = r.uniform(0, 6.28, n); rt = np.cos(ro)[:, None] * fr.r + np.sin(ro)[:, None] * UP; ut = -np.sin(ro)[:, None] * fr.r + np.cos(ro)[:, None] * UP; z = r.uniform(*s, n); M.cards(p, unit(fr.out + UP * .3 + r.normal(0, .25, (n, 3))), rt, ut, np.stack([z, z], 1), cell("ivy", r.integers(0, 3, n)), WHITE_ * r.uniform(.78, 1.12, (n, 1)), .04, g)


# --- low things ----------------------------------------------------------------------------------------------------------------------------
def blades(M, c, s=.4, name="grass", col=WHITE_, g="sprig", n=2, sway=.6, k=None, aspect=1.0):
    """Grass, flowers, reeds: cards that stand with their foot at c."""
    r = r_; c = np.asarray(c, float); k = r.integers(0, 9, n) if k is None else np.full(n, k); ya = np.radians(r.uniform(-30, 30, n) + np.arange(n) * 55 * (n > 1)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; sz = s * r.uniform(.85, 1.15, n); U = unit(UP + np.cross(R0, UP) * r.uniform(-.05, .25, (n, 1))); p = c + U * (sz * aspect * .47)[:, None] + BACK * (np.arange(n) * .02)[:, None]; cl = cell(name, k); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]])
    M.cards(p, np.repeat(unit(UP + BACK * .25)[None], n, 0), R0, U, np.stack([sz, sz * aspect], 1), cl, np.asarray(col) * r.uniform(.84, 1.14, (n, 1)) * (1 + r.uniform(-.04, .04, (n, 3))), sway, g)


def forest(M, pts, hs, seed=0, g="farleaf", name="far", stretch=1.0):
    """Many far trees, one card each, standing with their feet at pts."""
    r = np.random.default_rng(seed + 77); pts, hs = np.asarray(pts, float), np.asarray(hs, float); n = len(pts)
    if not n: return
    ya = np.radians(r.uniform(-14, 14, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; o = np.argsort(pts @ BACK); U = np.repeat(UP[None], n, 0); cl = cell(name, r.integers(0, 6, n)); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]]); hue = r.normal(0, .06, n)[:, None] * np.array([1.0, .3, -.8]); M.cards((pts + UP * (hs * .47)[:, None])[o], np.repeat(unit(UP * .55 + BACK)[None], n, 0), R0[o], U, np.stack([hs * stretch, hs], 1)[o], cl[o], (WHITE_ * r.uniform(.80, 1.14, (n, 1)) * (1 + hue))[o], .06, g)


# --- the sheet: small drawings, one pixel as large as a pixel of the figures ------------------------------------------------------------------
def sheet():
    r = np.random.default_rng(31); A = np.zeros((SHEET, SHEET, 4)); C = CELL

    def line(cv, x0, y0, x1, y1, v, tip=None):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 1.5) + 2
        for i in range(n):
            t = i / (n - 1); x, y = int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t))
            if 0 <= y < cv.shape[0] and 0 <= x < cv.shape[1]: cv[y, x, :3] = v if tip is None else np.asarray(v) * (1 - t) + np.asarray(tip) * t; cv[y, x, 3] = 1

    def blob(cv, x, y, R, v):
        for j in range(int(y - R - 1), int(y + R + 2)):
            for i in range(int(x - R - 1), int(x + R + 2)):
                if 0 <= j < cv.shape[0] and 0 <= i < cv.shape[1] and (i - x) ** 2 + (j - y) ** 2 <= R * R + .3: cv[j, i, :3] = v; cv[j, i, 3] = 1

    def leaf(cv, x, y, s, a, v, hue=0.0, heart=True):
        """One leaf: a heart with a point, darker along one side of its rib."""
        ca, sa = np.cos(a), np.sin(a); R_ = int(s * 1.5) + 1
        for j in range(-R_, R_ + 1):
            for i in range(-R_, R_ + 1):
                u, w = (i * ca + j * sa) / s, (-i * sa + j * ca) / s; wide = np.interp(u, [-.75, -.62, -.2, .35, 1.0], [.30, .62, .78, .50, .0]) if heart else np.interp(u, [-1, -.4, .2, 1], [0, .46, .42, 0]); X_, Y_ = int(round(x + i)), int(round(y + j))
                if (u < -.70 and abs(w) < .16 and heart) or not (-.75 <= u <= 1.0 and abs(w) <= wide) or not (0 <= X_ < cv.shape[1] and 0 <= Y_ < cv.shape[0]): continue
                q = v * (1.12 if w < -.10 else (.98 if w < .12 else .82)) * (.92 + .14 * u); cv[Y_, X_, :3] = np.clip(green(q, hue), 0, 1); cv[Y_, X_, 3] = 1
    def put(name, k, cv): x, y, w, h, n = ART[name]; A[y * C:(y + h) * C, (x + k * w) * C:(x + (k + 1) * w) * C] = cv
    def green(v, h=0.0): lo, hi = np.array([.13, .235, .10]), np.array([.62, .74, .33]); c = lo + (hi - lo) * np.clip(v, 0, 1.2); return c * (1 + h * np.array([1.0, .1, -.9]))
    for k in range(6):                                                                         # linden: a spray of heart-shaped leaves, small pale blossoms here and there
        cv = np.zeros((C, C, 4)); cs = [(32 + np.cos(q * .785 + r.uniform(-.3, .3)) * w_, 32 + np.sin(q * .785 + r.uniform(-.3, .3)) * w_ * .92) for q in range(8) for w_ in [r.uniform(12, 19)]] + [(32, 32), (27, 36), (38, 29)]; pts = []
        for i in range(92): u_ = cs[r.integers(0, len(cs))]; a_, d_ = r.uniform(0, 6.28), r.uniform(4, 9.5) * r.random() ** .5; pts.append((u_[0] + np.cos(a_) * d_, u_[1] + np.sin(a_) * d_))
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): t = i / 92; leaf(cv, x, y, r.uniform(3.6, 5.6), r.normal(1.2, .9), (.10 + .62 * t) * r.uniform(.8, 1.2) + .14 * (32 - y) / 32, r.normal(0, .06))
        for _ in range(5 if k % 2 else 0): x, y = r.uniform(14, 50), r.uniform(14, 46); blob(cv, x, y, .8, (.70, .74, .40)) if cv[int(y), int(x), 3] else None
        put("linden", k, cv)
    for k in range(4):                                                                         # hedge: small leaves, close together, no gaps
        cv = np.zeros((C, C, 4)); pts = [(32 + r.normal(0, 11.5), 32 + r.normal(0, 11.5)) for _ in range(210)]
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-16, 16))): leaf(cv, x, y, r.uniform(2.2, 3.3), r.uniform(0, 6.28), (.06 + .56 * i / 210) * r.uniform(.75, 1.25), r.normal(-.02, .07), False)
        put("hedge", k, cv)
    for k in range(3):
        cv = np.zeros((C, C, 4)); [line(cv, 32, 62, 32 + r.normal(0, 14), r.uniform(14, 40), (.30, .24, .16)) for _ in range(9)]; pts = [(32 + r.normal(0, 11), 30 + r.normal(0, 10)) for _ in range(120)]      # shrub
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): leaf(cv, x, y, r.uniform(2.8, 4.6), r.normal(-1.57, 1.0), (.10 + .60 * i / 120) * r.uniform(.8, 1.2), r.normal(0, .06), False)
        [blob(cv, x, y, 1.2, [(.94, .93, .86), (.86, .42, .46), (.93, .80, .32)][k]) for x, y in pts[::14]]; put("bush", k, cv); cv = np.zeros((C, C, 4))
        for i in range(70): x, y = 32 + r.normal(0, 13), 32 + r.normal(0, 13); leaf(cv, x, y, r.uniform(3.0, 4.6), r.normal(1.57, .7), (.05 + .50 * i / 70) * r.uniform(.8, 1.2), r.normal(-.05, .05))
        put("ivy", k, cv); cv = np.zeros((C, C, 4))                                                # window box: geraniums that hang over the edge
        for i in range(80): x, y = 32 + r.normal(0, 14), 36 + r.normal(0, 8); leaf(cv, x, y, r.uniform(2.6, 3.8), r.uniform(0, 6.28), (.08 + .55 * i / 80) * r.uniform(.8, 1.2), r.normal(0, .05))
        c_ = [(.84, .16, .13), (.92, .46, .55), (.96, .93, .88)][k]
        for i in range(24): x, y = 32 + r.normal(0, 14), 28 + r.normal(0, 7); [blob(cv, x + r.normal(0, 1.6), y + r.normal(0, 1.4), 1.0, np.clip(np.array(c_) * r.uniform(.72, 1.12), 0, 1)) for _ in range(6)]
        put("box", k, cv); cv = np.zeros((C, C, 4)); c_ = [(.86, .20, .46), (.93, .36, .60), (.80, .14, .40)][k]                # bougainvillea
        for i in range(46): x, y = 32 + r.normal(0, 12), 32 + r.normal(0, 12); leaf(cv, x, y, r.uniform(2.8, 4.2), r.uniform(0, 6.28), (.08 + .5 * i / 46) * r.uniform(.8, 1.2), 0)
        for i in range(64):
            x, y = 32 + r.normal(0, 12.5), 31 + r.normal(0, 12); v = r.uniform(.72, 1.12) * (1.05 - .35 * (y - 20) / 40); blob(cv, x, y, r.uniform(1.4, 2.5), np.clip(np.array(c_) * v * .82, 0, 1)); blob(cv, x - .5, y - .6, 1.2, np.clip(np.array(c_) * v * 1.08, 0, 1))
            if i % 4 == 0: blob(cv, x, y, .5, (.98, .92, .74))
        put("rose", k, cv)
    for k in range(5):
        cv = np.zeros((C, C, 4)); n = 30 if k < 3 else 17                                          # grass
        for i in range(n):
            x = 32 + r.normal(0, 9); H_ = r.uniform(16, 50 if k != 2 else 30); b = r.normal(0, 15); v = .10 + .60 * i / n; hu = r.normal(0, .10); q = [(x + b * t ** 2, 63 - H_ * t, t) for t in np.linspace(0, 1, 9)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], green(v * (.45 + .75 * q[j][2]) + .06, hu)) for j in range(8)]
        put("grass", k, cv)
        if k < 3:
            cv = np.zeros((C, C, 4))                                                           # tall meadow grass with its seed heads
            for i in range(24):
                x = 32 + r.normal(0, 10); H_ = r.uniform(26, 58); b = r.normal(4, 11); v = .15 + .55 * i / 24; q = [(x + b * t ** 2, 63 - H_ * t, t) for t in np.linspace(0, 1, 10)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], green(v * (.4 + .7 * q[j][2]) + .06, .08) if q[j][2] < .72 else (.74, .64, .38)) for j in range(9)]; (blob(cv, q[-1][0], q[-1][1] + 2, 1.3, (.80, .70, .44)), blob(cv, q[-1][0], q[-1][1] + 5, 1.2, (.70, .59, .36))) if i % 2 else None
            put("tall", k, cv)
        cv = np.zeros((C, C, 4)); c_ = [(.98, .97, .92), (.97, .80, .18), (.87, .20, .12), (.38, .48, .86), (.80, .56, .84)][k]
        for i in range(15): x = 32 + r.normal(0, 10); H_ = r.uniform(12, 30); b = r.normal(0, 8); line(cv, x, 63, x + b, 63 - H_, green(.18), green(.55))
        for i in range(12):
            x = 32 + r.normal(0, 11); H_ = r.uniform(22, 46); b = r.normal(0, 6); line(cv, x, 63, x + b, 63 - H_, green(.22), green(.52)); X_, Y_ = x + b, 63 - H_; blob(cv, X_, Y_, 2.2, np.array(c_) * .80); blob(cv, X_ - .4, Y_ - .5, 1.6, c_); blob(cv, X_, Y_, .5, (.94, .74, .20) if k in (0, 4) else np.array(c_) * .5)
        put("flower", k, cv); cv = np.zeros((2 * C, C, 4))
        for i in range(24):                                                                       # reeds and rushes, some with brown heads
            x = 32 + r.normal(0, 9); H_ = r.uniform(54, 118); b = r.normal(3, 13); v = .10 + .55 * i / 24; px, py = x, 126; hu = r.normal(.04, .08)
            for t in np.linspace(0, 1, 14)[1:]: qx, qy = x + b * t ** 2.2, 126 - H_ * t; line(cv, px, py, qx, qy, green(v * (.45 + .75 * t) + .05, hu)); (line(cv, px + 1, py, qx + 1, qy, green(v * (.35 + .6 * t), hu)) if t < .7 else None); px, py = qx, qy
            if i % 4 == 0: [blob(cv, px, py + q, 1.5, (.42, .27, .15)) for q in range(3, 14)]; line(cv, px, py - 4, px, py + 3, (.62, .50, .30))
            for _ in range(2): t = r.uniform(.2, .7); ax, ay = x + b * t ** 2.2, 126 - H_ * t; s = r.choice([-1, 1]); line(cv, ax, ay, ax + s * r.uniform(6, 14), ay - r.uniform(8, 22), green(v * .7, hu), green(v * 1.2, hu))
        put("reed", k, cv); cv = np.zeros((C, C, 4)); pts = []                                     # olive: slim leaves, silver when they turn
        for i in range(120): a_, d_ = r.uniform(0, 6.28), 23 * r.random() ** .6; pts.append((32 + np.cos(a_) * d_, 32 + np.sin(a_) * d_))
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-16, 16))):
            a_ = r.normal(-1.2, .9); l = r.uniform(5, 9); v = (.66 + .44 * i / 120) * r.uniform(.86, 1.14); c0 = np.array([.50, .60, .36]) if r.random() < .62 else np.array([.68, .76, .56]); [line(cv, x + q * np.sin(a_), y - q * np.cos(a_), x + np.cos(a_) * l + q * np.sin(a_) * .3, y + np.sin(a_) * l, np.clip(c0 * v * .86, 0, 1), np.clip(c0 * v * 1.12, 0, 1)) for q in (-.7, 0, .7)]
        put("olive", k, cv); cv = np.zeros((C, C, 4)); pts = [(32 + r.normal(0, 11), 32 + r.normal(0, 11)) for _ in range(76)]               # lemon: glossy leaves, yellow fruit
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): leaf(cv, x, y, r.uniform(3.6, 5.4), r.normal(1.2, .9), (.12 + .62 * i / 76) * r.uniform(.8, 1.2), r.normal(-.04, .05), False)
        for x, y in pts[::12]: blob(cv, x, y, 2.6, (.86, .66, .12)); blob(cv, x - .5, y - .6, 1.8, (.98, .84, .22)); blob(cv, x - .9, y - 1.0, .6, (1.0, .96, .62))
        put("lemon", k, cv)
        if k < 4:                                                                               # fishing net: meshes, a line with floats of cork
            cv = np.zeros((C, C, 4)); sag = lambda x: 5 + 5 * np.sin(x / 63 * np.pi) + k
            for x in range(C):
                for y in range(C):
                    y0 = y - sag(x); u_, w_ = (x + y0 + 1.6 * np.sin(y * .21 + k)) % 6, (x - y0 + 1.6 * np.sin(x * .19 + k)) % 6
                    if y0 >= 0 and (u_ < 1.15 or w_ < 1.15): cv[y, x, :3] = np.array([.52, .47, .36]) * (.80 + .3 * r.random()); cv[y, x, 3] = 1
                y0 = int(sag(x)); cv[y0:y0 + 2, x, :3] = (.70, .60, .42); cv[y0:y0 + 2, x, 3] = 1
            for x in range(6, 62, 11): blob(cv, x, sag(x) + .5, 2.6, (.72, .42, .24)); blob(cv, x - .6, sag(x) - .2, 1.4, (.90, .60, .36))
            put("net", k, cv)
    for k in range(3):                                                                           # a whole tree for the distance: round crowns, light from the upper left
        cv = np.zeros((2 * C, 2 * C, 4)); [line(cv, 63 + q, 127, 63 + q * .6, 70, (.34, .27, .19)) for q in (-3, -2, -1, 0, 1, 2)]; lobes = [(64 + np.cos(q) * w_, 50 + np.sin(q) * w_ * .78, r.uniform(15, 23)) for q in np.arange(9) * .698 for w_ in [r.uniform(20, 31)]] + [(64, 46, 28)]
        pts = []
        for x, y, R_ in lobes:
            for _ in range(int(R_ * 9)): a_, d_ = r.uniform(0, 6.28), R_ * r.random() ** .5; dx, dy = np.cos(a_) * d_, np.sin(a_) * d_ * .9; pts.append((x + dx, y + dy, .36 - .30 * dy / R_ - .10 * dx / R_ + .20 * (50 - y) / 40))
        for x, y, v in sorted(pts, key=lambda q: -q[1] + r.uniform(-22, 22)): leaf(cv, x, y, r.uniform(2.0, 3.4), r.uniform(0, 6.28), v * r.uniform(.75, 1.25), r.normal(0, .05), False)
        put("far", k, cv)
    for k in range(2):
        cv = np.zeros((5 * C, 2 * C, 4)); line(cv, 63, 319, 63, 60, (.36, .30, .22)); [line(cv, 63 + q, 319, 63 + q, 240, (.36, .30, .22)) for q in (-2, -1, 1, 2)]; pts = []                   # cypress for the distance
        for _ in range(2300): f = r.random() ** .8; y = 8 + 296 * f; W_ = 25 * np.interp(f, [0, .15, .55, .9, 1], [.06, .42, 1.0, .92, .5]); x = 64 + r.normal(0, .46) * W_; pts.append((x, y, .26 - .16 * (x - 64) / 26 + .08 * np.sin(y * .22 + x * .1)))
        for x, y, v in sorted(pts, key=lambda q: -q[1] + r.uniform(-24, 24)): leaf(cv, x, y, r.uniform(2.0, 3.6), r.normal(-1.4, .6), v * r.uniform(.75, 1.25), r.normal(.02, .05), False)
        put("poplar", k, cv); cv = np.zeros((C, 3 * C, 4)); pts = [(x, 62 - (18 + 24 * abs(np.sin(x * .05 + k)) ** .7) * r.random() ** .7, 0) for x in r.uniform(3, 189, 1500)]                 # hedgerow
        for x, y, _ in sorted(pts, key=lambda q: -q[1] + r.uniform(-12, 12)): leaf(cv, x, y, r.uniform(1.8, 3.2), r.uniform(0, 6.28), (.12 + .55 * (62 - y) / 44) * r.uniform(.75, 1.25), r.normal(0, .06), False)
        put("row", k, cv)
    levels = []; a = A.copy(); a[..., :3] = np.where(a[..., 3:] > 0, a[..., :3], 0); want = (a[..., 3] > .5).mean(); prem = np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1); n = SHEET; fill = a[..., :3].copy(); al = a[..., 3].copy()
    for _ in range(6):                                                                            # colour runs on under the empty pixels
        s = sum(np.roll(fill * al[..., None], q, (0, 1)) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))); w = sum(np.roll(al, q, (0, 1)) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))); m = (al == 0) & (w > 0); fill[m] = (s / np.maximum(w, 1e-6)[..., None])[m]; al = np.where(m, 1.0, al)
    while True:                                                                                   # smaller copies that keep as many leaves as the first
        alpha = prem[..., 3]
        if n == SHEET: rgb_ = fill
        else:
            rgb_ = prem[..., :3] / np.maximum(alpha, 1e-4)[..., None]; lo, hi = .05, .95
            for _ in range(14):
                mid = (lo + hi) / 2
                if (alpha > mid).mean() > want: lo = mid
                else: hi = mid
            alpha = np.clip(alpha * .5 / max(lo, .02), 0, 1)
        levels.append((np.clip(np.concatenate([rgb_, alpha[..., None]], -1), 0, 1) * 255 + .5).astype("u1"))
        if n == 1: break
        prem = (prem[0::2, 0::2] + prem[1::2, 0::2] + prem[0::2, 1::2] + prem[1::2, 1::2]) / 4; n //= 2
    return levels


if __name__ == "__main__":
    from PIL import Image
    import sys
    im = sheet()[0]; bg = np.array([120, 140, 180]); a = im[..., 3:] / 255.0; Image.fromarray((im[..., :3] * a + bg * (1 - a)).astype("u1")).save(sys.argv[1])
