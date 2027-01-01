"""What grows on the steppe: feather grass as high as a figure's hip, willows by the river, thorn shrubs on the dry knolls, tufts and small flowers, and the
groves far off. Crowns are bodies with a skin of leaves all round (lump) and sprays of leaves along their outline (tuft). The skin has no holes, so it is
drawn without a discard (group "crown") and hides what lies behind it before it is painted; only the sprays are cut out (group "leaf"). Feather grass works
the same way: a closed cushion (group "sward") and plumes that stand out of it (plumes(), one MultiMesh, shaders/plume)."""
import numpy as np
from kit import *
from kit import _orient

WHITE_ = np.array([.60, .60, .60])                                            # with this tint a drawing shows its own colours
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
VIEW = unit(BACK * .88 + UP * .47)                                            # from a thing to the camera
CELL, SHEET = 64, 1024                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(plume=(0, 0, 1, 1, 6), burnt=(6, 0, 1, 1, 4), willow=(10, 0, 1, 1, 4), grass=(0, 1, 1, 1, 5), tall=(5, 1, 1, 1, 3), flower=(8, 1, 1, 1, 5), herb=(13, 1, 1, 1, 3), willowmass=(0, 2, 2, 2, 3), shrubmass=(6, 2, 2, 2, 3), shrub=(12, 2, 1, 1, 4), grove=(0, 4, 4, 2, 4), emblem=(0, 6, 2, 2, 5))
BARK = rgb("#6b5847")
r_ = np.random.default_rng(4)
SWARD, PLUMES = [], []                                                         # PLUMES: x, y, z, height, turn, drawing, field (0 near the board .. 1 far) for the MultiMesh of stage/meadow.gd


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def cone(c, prof, n=9, turn=0.0):
    """A plain body of rings: prof = (height, radius) from below, closed at the top."""
    a = np.arange(n) * 2 * np.pi / n + turn; c = np.asarray(c, float); V = np.concatenate([np.stack([r * np.sin(a), 0 * a + y, r * np.cos(a)], 1) for y, r in prof] + [[[0, prof[-1][0] + .02, 0]]]) + c; F = []
    for i in range(len(prof) - 1):
        for j in range(n): k = (j + 1) % n; F += [[i * n + j, i * n + k, i * n + n + k], [i * n + j, i * n + n + k, i * n + n + j]]
    m = (len(prof) - 1) * n; return V, np.array(F + [[m + j, m + (j + 1) % n, len(V) - 1] for j in range(n)])


# --- crowns ---------------------------------------------------------------------------------------------------------------------------------
def lump(M, c, size, r, tint=WHITE_, name="mass", g="leaf", heart=None, sub=2, round_=False, low=.42, sway=.16, rough=.26, density=84.0, lum=1.0, skirt=0.0, wave=None):
    """The skin of one cushion: a lumpy ball drawn over with leaves. Only what the fixed camera can see is kept, unless round_.
    skirt: how far the rim hangs down, in half widths; wave(angle): the rim drawn out into boughs."""
    v, f = ICO[sub]; c, size = np.asarray(c, float), np.asarray(size, float); o = r.uniform(0, 99, 3); k = 1 + rough * 2 * (fbm(v * 1.6 + o, 2) - .5) + rough * .7 * (fbm(v * 4.1 + o, 1) - .5); p = v * k[:, None] * size / 2; q_ = np.hypot(p[:, 0], p[:, 2]) / (size[0] / 2); p = p * (np.stack([wave(np.arctan2(p[:, 2], p[:, 0]))] * 3, 1) ** [1, 0, 1] if wave else 1); p[:, 1] -= skirt * size[0] / 2 * q_ ** 2; nn = unit(v / size * size.mean() * ([1, .55, 1] if skirt else 1) + UP * .22 + (unit(p + c - heart) * .8 if heart is not None else 0)); a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = unit(np.cross(b - a, e - a)); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True)); face = np.arange(len(f)) % 20
    keep = np.ones(len(f), bool) if round_ or M.at is not None and round_ is None else (fn @ VIEW > -.22) | (fn @ BACK > .05); base = ICO[0][1]; V, N_, UV, T, F, m = [], [], [], [], [], 0; x_, y_, w_, h_, n_ = ART[name]; px = w_ * CELL
    for q in range(20):
        i = np.nonzero((face == q) & keep)[0]
        if not len(i): continue
        used, inv = np.unique(f[i], return_inverse=True); pt = p[used]; no = unit(v[ICO[0][1][q]].sum(0)); ax = unit(np.cross(UP if abs(no[1]) < .9 else [1.0, 0, 0], no)); ay = np.cross(no, ax); th = r.uniform(-.5, .5); ax, ay = ax * np.cos(th) + ay * np.sin(th), ay * np.cos(th) - ax * np.sin(th); full = p[f[face == q]].reshape(-1, 3); U0 = np.stack([full @ ax, -(full @ ay)], 1); lo, hi = U0.min(0), U0.max(0); dn = min(density, (px - 3) / max((hi - lo).max(), .05)); q0 = np.stack([pt @ ax, -(pt @ ay)], 1); free = px - 2 - (hi - lo) * dn; uv = (q0 - lo) * dn + 1 + r.random(2) * np.maximum(free, 0); kk = r.integers(0, n_); uv = (uv + [(x_ + kk * w_) * CELL, y_ * CELL]) / SHEET
        lu = (low + (1.10 - low) * np.clip(.50 + .52 * v[used, 1], 0, 1)) * np.clip(1 + 1.5 * (k[used] - 1), .55, 1.35) * lum; V.append(pt + c); N_.append(nn[used]); UV.append(uv); T.append(np.asarray(tint, float) * lu[:, None]); F.append(inv.reshape(-1, 3) + m); m += len(used)
    V = np.concatenate(V); F = np.concatenate(F); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); mid = V[F].mean(1) - c + UP * skirt * size[0] * .25; turn = (fn * mid).sum(1) > 0; F[turn] = F[turn][:, ::-1]; M.add("bark", V, np.concatenate(N_), np.concatenate(UV), F, np.concatenate(T), sway * np.clip((V[:, 1] - c[1]) / size[1] + .6, 0, 1), DARK(g), raw=True)


def tuft(M, c, size, name, tint, n, w=(.62, .95), g="leaf", low=.46, sway=.30, r=None, face=.66, heart=None, lum=1.0, open_=.40, roll=180, inner=.18, rim=False):
    """Sprays of leaves round a cushion: n cards over the ellipsoid `size`, dark below, light on top. heart: middle of the crown it belongs to. rim: most of
    them stand where the cushion ends in the picture, so that its outline is made of leaves."""
    r = r or r_; c, size = np.asarray(c, float), np.asarray(size, float); i = np.arange(n) + .5; a = i * 2.39996 + r.uniform(0, 6.28); y = np.clip(1 - 1.86 * i / n + r.uniform(-.1, .1, n), -.86, 1); q = np.sqrt(np.clip(1 - y * y, 0, 1)); d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1)
    if rim: a = i / n * 2 * np.pi + r.uniform(-.2, .2, n); u = np.cross(VIEW, RIGHT); f_ = r.uniform(-.25, .55, n)[:, None] ; d = unit((np.cos(a)[:, None] * RIGHT + np.sin(a)[:, None] * -u) * np.sqrt(1 - np.minimum(f_, .9) ** 2) + VIEW * f_)
    k = np.where(r.random(n) < inner, r.uniform(.25, .6, n), r.uniform(.80, 1.04, n))[:, None] if not rim else r.uniform(.90, 1.08, (n, 1)); p = c + d * size / 2 * k
    nn = unit(d / size * size.mean()); nn = unit(nn * .8 + UP * .25 + (unit(p - heart) * .95 if heart is not None else 0)); yaw = np.radians(np.where(r.random(n) < face, r.uniform(-30, 30, n), r.uniform(-85, 85, n))); tilt = np.radians(r.uniform(-14, 40, n) + 30 * np.clip(d[:, 1], 0, 1)); ro = np.radians(r.uniform(-roll, roll, n))
    R0 = RIGHT * np.cos(yaw)[:, None] + BACK * np.sin(yaw)[:, None]; F0 = np.cross(R0, UP); U0 = UP * np.cos(tilt)[:, None] - F0 * np.sin(tilt)[:, None]; rt = R0 * np.cos(ro)[:, None] + U0 * np.sin(ro)[:, None]; ut = U0 * np.cos(ro)[:, None] - R0 * np.sin(ro)[:, None]
    s = r.uniform(*w, n) * (1 - .15 * (k[:, 0] < .65)); cl = cell(name, r.integers(0, 12, n)); cl = np.where((r.random(n) < .5)[:, None], cl, cl[:, [2, 1, 0, 3]]); lu = (low + (1.08 - low) * np.clip(.52 + .50 * d[:, 1], 0, 1)) * np.where(k[:, 0] < .65, .62, 1.0) * lum; t = np.asarray(tint, float) * (lu * r.uniform(.86, 1.14, n))[:, None] * (1 + r.normal(0, .035, n)[:, None] * np.array([1.0, .2, -.8]))
    o = np.argsort(p @ BACK); M.cards(p[o], nn[o], rt[o], ut[o], np.stack([s, s], 1)[o], cl[o], t[o], (sway * (.45 + .55 * np.clip(d[:, 1] * .5 + .5, 0, 1)))[o], g); (M.ghost(c, size * .92, open_) if open_ is not None else None)


REACH = None                                                    # set by world.py: may this cushion stand between the camera and somebody on the board?


def body(M, c, size, near=True):
    """What a cushion does to the sun: a plain lump. If it can stand before somebody, the stage also finds out with it who is behind the crown."""
    size = np.asarray(size, float); v, f = ICO[1 if near and size[0] > 1.7 else 0]; was = M.tag; M.tag = "leaf." if near and (REACH is None or REACH(np.asarray(c, float), size)) else ""; M.cast(v * size / 2 * .92 + np.asarray(c, float), f, "shade" if near else "shadefar"); M.tag = was


HUES = np.array([[1, 1, 1], [1.10, 1.03, .88], [.88, 1.0, 1.12], [1.02, 1.06, .94], [.90, .95, .96], [1.14, 1.06, .82]])      # no two trees have the same green
DARK = lambda g: "crown" if g == "leaf" else "farcrown"


def willow(M, c, h=3.6, seed=0, near=True, tint=None, round_=False, lum=1.0, lean=.10):
    """河柳: an old willow with a short thick trunk; its crown hangs over the water in grey green cushions."""
    r = np.random.default_rng(seed + 300); c = np.asarray(c, float); w = "world" if near else "town"; g = "leaf" if near else "farleaf"; tint = WHITE_ * (HUES[seed % 6] if tint is None else np.asarray(tint, float)); k = r.uniform(0, 6.28); ln = np.array([np.cos(k), 0, np.sin(k)]) * lean * h; fork = c + UP * h * .36 + ln * .5; heart = c + UP * h * .62 + ln
    M.tube("bark", [c - UP * .12, c + UP * h * .16 + ln * .12, fork], [h * .070, h * .050, h * .042], tone(BARK, .06), 9 if near else 5, g=w, shadow=False, wob=.18); (([M.tube("bark", [c + UP * h * .05, c + np.array([np.cos(a), 0, np.sin(a)]) * h * .10 + UP * .0, c + np.array([np.cos(a), 0, np.sin(a)]) * h * .15 - UP * .08], [h * .040, h * .026, h * .010], tone(BARK, .07), 6, g=w, shadow=False) for a in np.arange(5) * 1.257 + seed]) if near else None); n = 9 if near else 5
    for i in range(n):
        a = i * 2.39996 + seed; q = (i + .5) / n; R = h * .34 * np.sqrt(1 - .55 * q); p = heart + np.array([np.cos(a) * R * (q < .86), h * (-.10 + .40 * q), np.sin(a) * R * (q < .86)]); S = np.array([.36, .30, .36]) * h * r.uniform(.84, 1.12) * (1.08 - .25 * q)
        if near: M.tube("bark", [fork, (fork + p) / 2 + UP * .04 * h, p], [h * .030, h * .018, h * .008], tone(BARK, .07), 6, g=w, shadow=False)
        lump(M, p, S, r, tint, "willowmass", g, heart, 2 if near and S[0] > 1.0 else 1, round_, .36, .22, .30, 84.0 if near else 50.0, lum * 1.75, skirt=.42)
        if near: tuft(M, p - UP * S[1] * .10, S * [1.02, 1.1, 1.02], "willow", tint, 11, (.46, .74), g, r=r, heart=heart, rim=not round_, open_=None, sway=.42, lum=lum * 1.25, roll=26, low=.44)
        M.ghost(p, S, .42); body(M, p, S * .95, near) if i % 2 == 0 or not near else None
    M.cast(*cone(c, [(0, h * .06), (h * .4, h * .04)], 6), "shade" if near else "shadefar", hides=False)


def shrub(M, c, s=.8, seed=0, g="leaf", tint=None, round_=False, n=3, lum=1.0):
    """錦鶏児の茂み: a thorn shrub of the dry steppe, never higher than a figure's hip, dusty green with yellow flowers."""
    r = np.random.default_rng(seed + 60); c = np.asarray(c, float); near = g == "leaf"; tint = WHITE_ * (HUES[(seed * 2 + 1) % 6] if tint is None else np.asarray(tint, float))
    for i in range(n):
        a = i * 2.4 + seed; e = s * .34 * (i > 0) * r.uniform(.8, 1.2); S = np.array([1.0, .66, .94]) * s * (r.uniform(.62, .78) if i else .92); p = c + [np.cos(a) * e, S[1] * .30, np.sin(a) * e * .8]; lump(M, p, S, r, tint, "shrubmass", g, c, 2 if s * .9 > 1.2 else 1, round_, .36, .12, .32, 150 if near else 56, lum * 1.5)
        if near: tuft(M, p, S, "shrub", tint, 8, (.26 * s ** .5, .40 * s ** .5), g, r=r, heart=c, rim=not round_, open_=None, sway=.18, lum=lum * 1.35, roll=40, low=.55)
        M.ghost(p, S, .40); (body(M, p, S, near) if i < 2 else None)


def meadow(M, pts, seed=0, tall=.25, bloom=.14):
    """Tufts of dry grass with a few small flowers."""
    r = np.random.default_rng(seed + 8)
    for x, y, z in np.asarray(pts, float).reshape(-1, 3): k = r.random(); blades(M, (x, y - .02, z), r.uniform(.20, .32) if k > tall else r.uniform(.32, .48), "flower" if k > 1 - bloom else ("tall" if k < tall else "grass"), n=1, sway=.5)


def sward(M, mask, rect, ground, h=.46, step=.25, far=0.0, seed=0, plumes=9.0, tall=(.62, .92), tint=None):
    """穂草の原: a closed cushion of grass over everything where mask(x, z) > 0 (metres to its rim inside), and plumes on it. ground(x, z) gives the heights.
    The cushion carries uv = metres across the picture and up it, so its blades always stand upright for the fixed camera; COLOR.a = height in the grass."""
    x0, z0, x1, z1 = rect; xs, zs = np.arange(x0, x1 + 1e-6, step), np.arange(z0, z1 + 1e-6, step); X, Z = np.meshgrid(xs, zs); r = np.random.default_rng(seed + 40); inner = (slice(1, -1), slice(1, -1)); X[inner] += r.uniform(-.3, .3, X[inner].shape) * step * .7; Z[inner] += r.uniform(-.3, .3, X[inner].shape) * step * .7
    m = mask(X, Z); G = ground(X, Z); n = fbm(flat(X, Z, 1.3), 2, 61) - .5; n2 = fbm(flat(X, Z, 5.1), 1, 62) - .5; rise = np.clip(m / .22 + .10, 0, 1) ** .6; Y = G + np.where(m > -step * .9, h * rise * (1 + .55 * n + .45 * n2) - .03, -.10); P = np.stack([X, Y, Z], -1).reshape(-1, 3); c = len(xs); a = (np.arange(len(zs) - 1)[:, None] * c + np.arange(c - 1)[None]).ravel(); F = np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]); mm = m.ravel(); F = F[(mm[F] > -step * .95).all(1) & (mm[F] > 0).any(1)]
    if not len(F): return
    used, inv = np.unique(F, return_inverse=True); P = P[used]; g = G.ravel()[used]; up = np.clip((P[:, 1] - g) / (h * 1.2), 0, 1); N = unit(UP * .8 + BACK * .35 + np.stack([n.ravel()[used], 0 * g, n2.ravel()[used]], 1) * .8); t = (WHITE_ / .6 if tint is None else np.asarray(tint, float)) * (.90 + .22 * fbm(flat(P[:, 0], P[:, 2], .5), 2, 63))[:, None] * (1 + (fbm(flat(P[:, 0], P[:, 2], .21), 2, 64) - .5)[:, None] * [.20, .02, -.25])
    uv = np.stack([P @ RIGHT, (P @ BACK) * .42 - (P[:, 1]) * .90], 1); M.add("bark", P, N, uv, inv.reshape(-1, 3), np.clip(t * .78, 0, 1), up, "sward", raw=True, shadow=False)
    k = int((x1 - x0) * (z1 - z0) * plumes); x, z = r.uniform(x0, x1, k), r.uniform(z0, z1, k); q = mask(x, z); on = q > .02; x, z, q = x[on], z[on], q[on]; y = ground(x, z); o = np.argsort(x * BACK[0] + z * BACK[2]); hh = r.uniform(*tall, len(x)) * (.72 + .28 * np.clip(q / .35, 0, 1)) * (1 + .5 * (fbm(flat(x, z, .6), 2, 65) - .5)); PLUMES.extend(np.stack([x, y, z, hh, r.uniform(-.35, .35, len(x)), r.integers(0, 6, len(x)), 0 * x + far], 1)[o].tolist())
    M.ghosts += [(np.array([[xx - .5, yy + h * .4, zz - .5], [xx + .5, yy + h * .4, zz - .5], [xx + .5, yy + h * .4, zz + .5], [xx - .5, yy + h * .4, zz + .5]]), np.array([[0, 2, 1], [0, 3, 2]]), .55) for xx in np.arange(x0 + .5, x1, 1.0) for zz in np.arange(z0 + .5, z1, 1.0) for yy in [float(ground(np.array([xx]), np.array([zz]))[0])] if float(mask(np.array([xx]), np.array([zz]))[0]) > .1] if far < .5 else []


def blades(M, c, s=.4, name="grass", col=WHITE_, g="sprig", n=2, sway=.6, k=None, aspect=1.0):
    """Grass, ferns, reeds, flowers: cards that stand with their foot at c."""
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

    def put(name, k, cv): x, y, w, h, n = ART[name]; A[y * C:(y + h) * C, (x + k * w) * C:(x + (k + 1) * w) * C] = cv
    mixer = lambda lo, hi: (lambda v, h=0.0: np.clip((np.array(lo) + (np.array(hi) - np.array(lo)) * np.clip(v, 0, 1.2)) * (1 + h * np.array([1.0, .1, -.9])), 0, 1))
    green, bark, gold, silver, dusty = mixer((.170, .190, .075), (.720, .680, .340)), mixer((.18, .14, .11), (.50, .40, .31)), mixer((.240, .190, .070), (.860, .720, .380)), mixer((.400, .330, .200), (.985, .930, .760)), mixer((.120, .165, .085), (.560, .640, .400))
    thorn, ash = mixer((.130, .160, .070), (.580, .600, .290)), mixer((.060, .052, .048), (.340, .310, .290))

    def blade(cv, x, y, H_, b, ink, v, hue=0.0, n=9, tip=None):
        q = [(x + b * t ** 2, y - H_ * t, t) for t in np.linspace(0, 1, n)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], ink(v * (.40 + .78 * q[j][2]) + .05, hue)) for j in range(n - 1)]; return q[-1][:2]
    for k in range(6):                                                                         # feather grass: fine leaves below, silver plumes that bow over on top
        cv = np.zeros((C, C, 4)); [blade(cv, 32 + r.normal(0, 11), 63, r.uniform(14, 36), r.normal(0, 9), gold if i % 3 else green, .18 + .52 * i / 30, r.normal(0, .08)) for i in range(30)]
        for i in range(10):
            x, H_ = 32 + r.normal(0, 11), r.uniform(32, 52); b = r.normal(4, 7); tx, ty = blade(cv, x, 63, H_, b, gold, .30 + .5 * i / 10); way = np.sign(b + .01) * r.uniform(.7, 1.5); l = r.uniform(17, 26); v = (.45 + .5 * i / 10) * r.uniform(.9, 1.1)
            for s in range(int(l)):                                                            # the plume: a bent rib with soft hairs on both sides
                t = s / l; px, py = tx + way * 11 * t ** 1.4, ty - l * .55 * (t - .62 * t * t); w_ = 2.3 * np.sin(np.pi * min(t * .86 + .10, 1)) ** .8; [line(cv, px, py, px + q * w_, py + abs(w_) * .55, silver(v * .72), silver(v * (1.16 if q < 0 else .96))) for q in (-1, 1)]; line(cv, px, py, px, py, silver(v * 1.08))
        put("plume", k, cv)
    for k in range(4):                                                                         # what the fire leaves: black stubble, a few stalks that only bent
        cv = np.zeros((C, C, 4)); [blade(cv, 32 + r.normal(0, 12), 63, r.uniform(5, 17 if i % 7 else 30), r.normal(0, 6), ash, .10 + .55 * r.random(), .04, 5) for i in range(34)]; [blob(cv, 32 + r.normal(0, 13), 62 - r.uniform(0, 3), 1.1, ash(.8 + .3 * r.random())) for _ in range(9)]; put("burnt", k, cv)
    def leaf(cv, x, y, a, l, v, ink, hue, w=1): line(cv, x, y, x + np.cos(a) * l, y + np.sin(a) * l, ink(v * .62, hue), ink(v * 1.14, hue)); (line(cv, x + 1, y, x + 1 + np.cos(a) * l * .8, y + np.sin(a) * l * .8, ink(v * .5, hue), ink(v * .9, hue)) if w > 1 else None)
    for k in range(4):                                                                         # willow: thin twigs that hang, narrow leaves, pale where they turn over
        cv = np.zeros((C, C, 4))
        for i in range(13):
            x, y = 32 + r.normal(0, 10), r.uniform(1, 12); l = r.uniform(26, 48); b = r.normal(0, 6); v0 = .26 + .52 * i / 13; hu = r.normal(0, .05)
            for t in np.linspace(0, 1, int(l / 2)): px, py = x + b * t ** 2, y + l * t; cv[int(np.clip(py, 0, 63)), int(np.clip(px, 0, 63))] = [*bark(.45), 1]; [leaf(cv, px, py, np.pi / 2 + s * r.uniform(.45, .95), r.uniform(3.5, 6.5), v0 * r.uniform(.8, 1.2) * (1.15 if r.random() < .25 else .95), dusty, hu) for s in (-1, 1)]
        put("willow", k, cv)
    for name, ink, n_, m in (("willowmass", dusty, 3, 1500), ("shrubmass", thorn, 3, 1700)):
        for k in range(n_):
            cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = ink(.08); cv[..., 3] = 1; soft = np.kron(r.uniform(-.13, .13, (8, 8)), np.ones((16, 16))); ys = np.sort(r.uniform(-6, 2 * C + 4, m)) if name == "willowmass" else r.uniform(-4, 2 * C + 4, m)
            for i, y in enumerate(ys):
                x = r.uniform(-4, 2 * C + 4); u = soft[int(np.clip(y, 0, 127)), int(np.clip(x, 0, 127))]; v = (.16 + .56 * (i / m if name == "shrubmass" else r.random()) + u) * r.uniform(.85, 1.15); hu = r.normal(0, .06); leaf(cv, x, y, np.pi / 2 + r.normal(0, .45) if name == "willowmass" else r.uniform(0, 6.28), r.uniform(4, 8) if name == "willowmass" else r.uniform(2, 4.2), v, ink, hu, 2)
            if name == "shrubmass": [blob(cv, r.uniform(2, 126), r.uniform(2, 126), 1.1, (.93, .78, .25)) for _ in range(26)]
            put(name, k, cv)
    for k in range(4):
        cv = np.zeros((C, C, 4)); [line(cv, 32, 60, 32 + r.normal(0, 15), r.uniform(12, 40), bark(.45)) for _ in range(9)]
        for i in range(230): a, q = r.uniform(0, 6.28), abs(r.normal(0, 1)) * 11; x, y = 32 + np.cos(a) * q * 1.1, 32 + np.sin(a) * q; leaf(cv, x, y, r.uniform(0, 6.28), r.uniform(2, 4.4), (.18 + .6 * i / 230) * r.uniform(.85, 1.15), thorn, r.normal(0, .06), 2)
        [blob(cv, 32 + r.normal(0, 11), 30 + r.normal(0, 10), 1.3, (.95, .80, .26)) for _ in range(7)]; put("shrub", k, cv)
    for k in range(4):                                                                         # a grove far off in the haze
        cv = np.zeros((2 * C, 4 * C, 4)); n = (5, 7, 4, 8)[k]
        for i in range(n):
            R = r.uniform(18, 34); cx = np.clip(128 + r.normal(0, 46), R + 3, 252 - R); cy = 122 - R * r.uniform(.95, 1.5); line(cv, cx, 127, cx, cy, bark(.3)); line(cv, cx + 1, 127, cx + 1, cy, bark(.42))
            for j in range(int(R * R * .9)): a, q = r.uniform(0, 6.28), np.sqrt(r.random()) * R; x, y = cx + np.cos(a) * q, cy + np.sin(a) * q * .80; v = .40 - .34 * (y - cy) / R - .10 * (x - cx) / R; blob(cv, x, y, 1.6, dusty(v * r.uniform(.75, 1.25), .04)) if y < 126 else None
        put("grove", k, cv)
    for k in range(3):
        cv = np.zeros((C, C, 4))
        for i in range(26):                                                                       # broad leaves of rhubarb and dock
            a = r.normal(-np.pi / 2, .62); l = r.uniform(14, 34); v = .15 + .55 * i / 26; [line(cv, 32 + q, 62, 32 + np.cos(a) * l + q * 1.6, 62 + np.sin(a) * l, green(v * .5), green(v * (1.2 if q < 0 else .9))) for q in (-2, -1, 0, 1, 2)]
        put("herb", k, cv)
    for k in range(5):
        cv = np.zeros((C, C, 4)); n = 30 if k < 3 else 17                                          # grass
        for i in range(n):
            x = 32 + r.normal(0, 9); H_ = r.uniform(16, 50 if k != 2 else 30); b = r.normal(0, 15); v = .10 + .60 * i / n; hu = r.normal(0, .10); q = [(x + b * t ** 2, 63 - H_ * t, t) for t in np.linspace(0, 1, 9)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], green(v * (.45 + .75 * q[j][2]) + .06, hu)) for j in range(8)]
        put("grass", k, cv)
        if k < 3:
            cv = np.zeros((C, C, 4))                                                           # tall grass with its seed heads
            for i in range(24):
                x = 32 + r.normal(0, 10); H_ = r.uniform(26, 58); b = r.normal(4, 11); v = .15 + .55 * i / 24; q = [(x + b * t ** 2, 63 - H_ * t, t) for t in np.linspace(0, 1, 10)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], green(v * (.4 + .7 * q[j][2]) + .06, .08) if q[j][2] < .72 else (.78, .68, .44)) for j in range(9)]; (blob(cv, q[-1][0], q[-1][1] + 2, 1.3, (.82, .72, .48)), blob(cv, q[-1][0], q[-1][1] + 5, 1.2, (.72, .61, .39))) if i % 2 else None
            put("tall", k, cv)
        cv = np.zeros((C, C, 4)); c_ = [(.96, .94, .86), (.55, .48, .80), (.93, .74, .28), (.94, .92, .84), (.90, .60, .40)][k]
        for i in range(15): x = 32 + r.normal(0, 10); H_ = r.uniform(12, 30); b = r.normal(0, 8); line(cv, x, 63, x + b, 63 - H_, green(.18), green(.55))
        for i in range(12):
            x = 32 + r.normal(0, 11); H_ = r.uniform(18, 40); b = r.normal(0, 6); line(cv, x, 63, x + b, 63 - H_, green(.22), green(.52)); X_, Y_ = x + b, 63 - H_; blob(cv, X_, Y_, 2.2, np.array(c_) * .78); blob(cv, X_ - .4, Y_ - .5, 1.6, c_); blob(cv, X_, Y_, .5, (.94, .80, .34) if k in (0, 3) else np.array(c_) * .5 + .3)
        put("flower", k, cv)
    emblems(put)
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



def emblems(put):
    """What the flags show, in white on nothing (the shader dyes it): 0 a white horse at a gallop, 1 the sun, 2 a falcon's feather, 3 the wind, 4 a plain ring."""
    import beasts
    C = CELL * 2; Y, X = np.mgrid[0:C, 0:C]; x, y = (X + .5) / C * 2 - 1, 1 - (Y + .5) / C * 2; out = []
    V, N_, F, T, W_ = beasts.horse(.050); V = V.copy(); limb = np.round((W_[:, 0] - .01) * 8).astype(int)
    for l, hip, knee, a, b in ((1, beasts.FORE, beasts.KNEE, 62, -38), (2, beasts.FORE, beasts.KNEE, 28, -66), (3, beasts.HIND, beasts.HOCK, -52, 8), (4, beasts.HIND, beasts.HOCK, -24, 26)):      # a gallop, drawn once
        m = limb == l
        for (px, py), ang, w in ((knee, b, W_[:, 2]), (hip, a, W_[:, 1])): t = np.radians(ang) * w[m]; dx, dy = V[m, 0] - px, V[m, 1] - py; V[m, 0], V[m, 1] = px + dx * np.cos(t) - dy * np.sin(t), py + dx * np.sin(t) + dy * np.cos(t)
    m = limb == 6; V[m] += np.stack([-(W_[m, 1]) * .28, W_[m, 1] * .30, 0 * W_[m, 1]], 1); q = np.stack([(V[:, 0] - .06) * .92, (V[:, 1] - .72) * .92], 1); A = np.zeros((C, C)); px = (q + 1) * C / 2; px[:, 1] = C - px[:, 1]
    for f in F:
        p = px[f]; lo, hi = np.maximum(np.floor(p.min(0)).astype(int), 0), np.minimum(np.ceil(p.max(0)).astype(int), C - 1); XX, YY = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if abs(d) < 1e-9 or not XX.size: continue
        l0 = ((p[1, 1] - p[2, 1]) * (XX - p[2, 0]) + (p[2, 0] - p[1, 0]) * (YY - p[2, 1])) / d; l1 = ((p[2, 1] - p[0, 1]) * (XX - p[2, 0]) + (p[0, 0] - p[2, 0]) * (YY - p[2, 1])) / d; k = (l0 >= -.02) & (l1 >= -.02) & (l0 + l1 <= 1.02); A[YY[k], XX[k]] = 1
    r, a = np.hypot(x, y), np.arctan2(y, x); sun = (r < .34) | (r > .40) & (r < .46) | (r > .50) & (r < .52 + .36 * np.maximum(np.cos(a * 12), 0) ** .8) & (np.cos(a * 12) > 0); u, v = x * .80 + y * .60, -x * .60 + y * .80; w = .26 * np.sin(np.pi * np.clip((u + .55) / 1.45, 0, 1)) ** .7; feather = (np.abs(v - .05 * np.sin(u * 3)) < w) & (u > -.55) & (u < .90) & ~((np.abs(v) < .022) & (u < .80)) & ~((np.sin((u - np.abs(v) * .9) * 17) > .90) & (np.abs(v) > .07)) | (np.abs(v) < .030) & (u > -.95) & (u < -.5)
    wind = np.zeros((C, C), bool)
    for cy, x1, rad, s in ((.34, .30, .22, 1), (.02, .50, .17, 1), (-.28, .22, .20, -1)): wind |= (np.abs(y - cy) < .050) & (x > -.86) & (x < x1) | (np.abs(np.hypot(x - x1, y - cy - s * rad) - rad) < .050) & ~((x < x1) & (s * (y - cy) < rad * 1.1))
    for k, m in enumerate((A > .5, sun, feather, wind, (r > .62) & (r < .76))): put("emblem", k, np.stack([np.ones((C, C)) * .95] * 3 + [m.astype(float)], -1))



if __name__ == "__main__":
    from PIL import Image
    import sys
    im = sheet()[0]; bg = np.array([120, 140, 180]); a = im[..., 3:] / 255.0; Image.fromarray((im[..., :3] * a + bg * (1 - a)).astype("u1")).save(sys.argv[1])
