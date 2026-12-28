"""Spruces bowed under their snow, white birches with rime in the twigs, dry grass that looks out of the drifts, and the forest that runs
on to the horizon. A bough is a drooping strip folded along its rib, with a real cushion of snow on top; small things are cards. The
camera never turns, so most cards look its way."""
import numpy as np
from kit import *

SPRUCE, TWIG, HAY = rgb("#5d6f63"), np.array([.60, .60, .60]), rgb("#9a8a68")
WHITE_ = np.array([.60, .60, .60])                                            # with this tint a drawing shows its own colours
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
CELL, SHEET = 64, 1024                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(bough=(0, 0, 1, 4, 5), twig=(5, 2, 1, 2, 3), tree=(8, 0, 2, 5, 4), crown=(8, 5, 4, 4, 2), small=(8, 9, 1, 3, 4), tall=(0, 8, 3, 8, 2), grass=(0, 4, 1, 1, 5), shrub=(5, 4, 1, 1, 3), reed=(0, 5, 1, 2, 5), fir=(5, 5, 1, 1, 3), straw=(5, 6, 1, 1, 3))
r_ = np.random.default_rng(4)


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def cone(c, prof, n=9, turn=0.0):
    """A plain body of rings: prof = (height, radius) from below, closed at the top."""
    a = np.arange(n) * 2 * np.pi / n + turn; c = np.asarray(c, float); V = np.concatenate([np.stack([r * np.sin(a), 0 * a + y, r * np.cos(a)], 1) for y, r in prof] + [[[0, prof[-1][0] + .02, 0]]]) + c; F = []
    for i in range(len(prof) - 1):
        for j in range(n): k = (j + 1) % n; F += [[i * n + j, i * n + k, i * n + n + k], [i * n + j, i * n + n + k, i * n + n + j]]
    m = (len(prof) - 1) * n; return V, np.array(F + [[m + j, m + (j + 1) % n, len(V) - 1] for j in range(n)])


# --- spruce ---------------------------------------------------------------------------------------------------------------------------------
def bough(M, o, yaw, rise, L, droop, tint, k, g="leaf", w=.62, seg=4, fold=.42, sway=.5, snow=.10, seed=0):
    """One bough: starts at o, leaves with `rise` radians, bends down by `droop`; the snow lies along its rib and leaves the needles free."""
    t = np.linspace(0, 1, seg + 1); a = rise - droop * t ** 1.25; s = L / seg; h = np.array([np.sin(yaw), 0, np.cos(yaw)]); st = (np.cos(a)[:, None] * h + np.sin(a)[:, None] * UP) * s; p = np.asarray(o, float) + np.concatenate([np.zeros((1, 3)), np.cumsum((st[1:] + st[:-1]) / 2, axis=0)]); d = unit(np.gradient(p, axis=0)); side = unit(np.cross(d, UP) + 1e-6); up = np.cross(side, d)
    half = w * L / 2 * np.interp(t, [0, .15, .45, .8, 1], [.62, .95, 1, .80, .46]); u0, v0, u1, v1 = cell("bough", k); V, N, U, T, K, F = [], [], [], [], [], []; i = np.arange(seg)
    for sg in (-1, 1):
        o_ = len(V) * (seg + 1); e = p + side * (sg * half * np.cos(fold))[:, None] - up * (half * np.sin(fold))[:, None]; n = unit(up * np.cos(fold) + side * sg * np.sin(fold) + UP * .2); V += [p, e]; N += [n, n]; um = (u0 + u1) / 2; ue = u1 if sg > 0 else u0; vv = v1 + (v0 - v1) * t; U += [np.stack([np.full(seg + 1, um), vv], 1), np.stack([np.full(seg + 1, ue), vv], 1)]; sh = (.62 + .46 * t)[:, None]; T += [tint * sh * .86, tint * sh]; K += [sway * t ** 1.6] * 2; F += [np.stack([o_ + i, o_ + i + 1, o_ + i + seg + 2], 1), np.stack([o_ + i, o_ + i + seg + 2, o_ + i + seg + 1], 1)]
    M.add("bark", np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(F), np.clip(np.concatenate(T), 0, 1), np.clip(np.concatenate(K), 0, 1), g, raw=True)
    if snow > 0:                                                                 # one or two long lumps, never wider than half the bough, thickest where it bends
        r = np.random.default_rng(seed); parts_ = [(r.uniform(.12, .40), r.uniform(.72, .92))]
        for q0, q1 in parts_:
            m, nq = 4, 4; q = np.linspace(-1, 1, nq); tt = np.linspace(q0, q1, m); P, S, W_ = (np.stack([np.interp(tt, t, z[:, c]) for c in range(3)], 1) for z in (p, side, up)); lump = r.uniform(.75, 1.25, (m, nq)); bow = np.sin(np.pi * np.linspace(.06, .92, m)) ** .5; hw = np.interp(tt, t, half) * .42 * r.uniform(.80, 1.15, m) * bow; prof = np.sqrt(1 - q ** 2 * .985) * 1.12
            X = P[:, None] + S[:, None] * (q[None] * hw[:, None])[..., None] * np.cos(fold) + W_[:, None] * (-np.abs(q)[None] * hw[:, None] * np.sin(fold) + snow * prof[None] * lump * bow[:, None])[..., None] + UP * .010; nn = unit(np.cross(np.gradient(X, axis=1), np.gradient(X, axis=0))); nn = unit(np.where((nn @ UP)[..., None] < 0, -nn, nn) + UP * .25); kk = (np.arange(m - 1)[:, None] * nq + np.arange(nq - 1)[None]).ravel(); M.add("snow", X.reshape(-1, 3), nn.reshape(-1, 3), X.reshape(-1, 3)[:, [0, 2]], np.concatenate([np.stack([kk, kk + 1, kk + nq + 1], 1), np.stack([kk, kk + nq + 1, kk + nq], 1)]), SNOW, 0.0, "snow" if g == "leaf" else "snowfar", shadow=False)
    return p[-1]


def spruce(M, c, h=5.0, seed=0, load=1.0, wide=.25, base=.07, near=True, body=True):
    """A spruce as the winter leaves it: narrow, every whorl hanging over the next, dark green under white. The boughs are drawn (the figures
    are drawn too) on three sheets that cross in the stem, so the tree has a body from every side; near=False: two sheets towards the camera."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); g = "leaf" if near else "farleaf"; R0 = h * wide; art = "tall" if h > 5.2 and near else "small" if h < 2.4 else "tree"; ratio = dict(tall=8 / 3, tree=2.5, small=3.0)[art]
    sheets = [(0.0, 1.0, .16, 1.0), (1.02, .97, 0.0, .90), (-1.02, .97, 0.0, .94)] if near else [(0.0, 1.0, 0.0, 1.0), (0.0, .84, -.32, .84)][:1 if h < 3 else 2]
    for k, (turn, s_, e, lum) in enumerate(sheets):
        cl = cell(art, seed * 3 + k); cl = cl if (seed + k) % 2 else cl[[2, 1, 0, 3]]; rt = RIGHT * np.cos(turn) - BACK * np.sin(turn); H_ = h * s_ * 1.03; W_ = H_ / ratio * (wide / .22) * (1.12 if art == "small" else 1.0); t = np.linspace(0, 1, 4 if near else 2); n = unit(UP * .55 + BACK * .8 + RIGHT * np.sin(turn) * .75); W2 = WHITE_ * r.uniform(.90, 1.06) * lum
        for t0, t1 in zip(t[:-1], t[1:]): M.cards(np.array([c + UP * H_ * ((t0 + t1) / 2 - .015) + BACK * e * (R0 if near else 1) + RIGHT * (0 if near else e * .55)]), n[None], rt[None], UP[None], [[W_, H_ * (t1 - t0)]], np.array([[cl[0], cl[3] + (cl[1] - cl[3]) * t1, cl[2], cl[3] + (cl[1] - cl[3]) * t0]]), W2[None], .10 + .12 * (t0 > .5), g)
    if near: M.tube("bark", c + np.outer(np.linspace(-.1, h * .22, 3), UP), np.array([.050, .034, .028]) * h ** .85 + .012, tone(rgb("#54443c"), .06), 7, g="world", shadow=False)
    M.ghost(c + UP * h * .42, (R0 * 1.25, h * .72, R0 * 1.25), .42)
    if body:
        was = M.tag; M.tag = "leaf."; m = 5 if near else 3; P = []
        for j in range(m): f0, f1 = base * .7 + (1 - base) * j / m, base * .7 + (1 - base) * (j + 1.35) / m; ra = R0 * (1 - f0) ** .82; P.append((f0 * h, ra * .93)); P.append((min(f1, .99) * h, max(R0 * (1 - min(f1, .99)) ** .82 * .36, .02)))
        for j in range(m): M.cast(*cone(c, P[2 * j:2 * j + 2], 9, j * .4), "shade" if near else "shadefar")
        M.tag = was
    return c + UP * h


# --- birch ----------------------------------------------------------------------------------------------------------------------------------
def birch(M, c, h=5.6, seed=0, lean=(.3, .1), near=True, snow=True, round_=False):
    """A birch: white stem, dark forks, and a crown so fine that it is drawn, twig by twig, on two sheets; round_: on three that cross, for a tree that may be turned any way."""
    r = np.random.default_rng(seed + 300); c = np.asarray(c, float); g = "leaf" if near else "farleaf"; w = "world" if near else "town"; t = np.linspace(0, 1, 10); l = np.array([lean[0], 0, lean[1]]); wig = np.stack([np.interp(t, np.linspace(0, 1, 5), np.r_[0, r.normal(0, .028, 4)]) * h for _ in range(2)], 1); pts = c - UP * .12 + np.outer(t, UP) * h * .90 + np.outer(t ** 1.6, l) * h * .16 + np.stack([wig[:, 0], 0 * t, wig[:, 1]], 1); rad = np.interp(t, [0, .06, .5, 1], [.024, .0170, .0105, .0020]) * h ** .95
    M.tube("birch", pts, rad, np.where(t[:, None] > .82, rgb("#a08a80"), rgb("#ecebe8")), 9 if near else 5, g=w, wob=.03); M.lathe("bark", c, [(-.05, rad[0] * 1.35), (.10, rad[0] * 1.10), (.26, rad[0] * .98)], rgb("#4c464a"), 9 if near else 5, g=w, cap=(False, False), wob=.12, shadow=False)
    for i in range(6 if near else 3):
        f = .36 + .46 * (i + r.uniform(.1, .7)) / 6; sd = 1 if i % 2 else -1; p = np.array([np.interp(f, t, pts[:, q]) for q in range(3)]); d = unit(RIGHT * sd + BACK * r.uniform(-.7, .7)); L = h * (.36 - .22 * f) * r.uniform(.8, 1.2); u = np.linspace(0, 1, 6); B = p + np.outer(u, d) * L * .62 + np.outer(u ** .8, UP) * L * .80 - np.outer(u ** 3, UP) * L * .10; q0 = np.interp(f, t, rad) * .58; M.tube("birch" if i < 3 else "bark", B, q0 * (1 - u * .85), rgb("#d8d4d2") if i < 3 else rgb("#7d6c68"), 6 if near else 4, g=w, shadow=False); M.cast(np.array([B[0] - UP * q0, B[0] + UP * q0, B[-1]]), [[0, 1, 2]], "shade" if near else "shadefar")
        if snow and near: k_ = np.linspace(.08, .9, 6); Q_ = np.stack([np.interp(k_, u, B[:, z]) for z in range(3)], 1); M.tube("snow", Q_ + UP * (q0 * .85), np.maximum(q0 * (1 - k_ * .7) * .85, .012) * r.uniform(.8, 1.3, 6), SNOW, 5, g="snow", shadow=False)
    mid = np.array([np.interp(.62, t, pts[:, q]) for q in range(3)]); H_ = h * .74; W_ = H_ * 1.0
    for k, (e, s_, turn) in enumerate(((0, 1.0, 0.0), (0, .92, 1.05), (0, .92, -1.05)) if round_ else ((.10, 1.0, 0.0), (-.22, .92, 0.0))): cl = cell("crown", seed + k); cl = cl if (seed + k) % 3 else cl[[2, 1, 0, 3]]; M.cards(np.array([mid + UP * H_ * .16 + BACK * e * h * .2 + RIGHT * e * h * .10]), unit(UP * .55 + BACK * .75 + RIGHT * np.sin(turn) * .5)[None], (RIGHT * np.cos(turn) - BACK * np.sin(turn))[None], UP[None], [[W_ * s_, H_ * s_]], cl[None], WHITE_[None] * r.uniform(.90, 1.08) * (1 - .18 * k), .30, g)
    was = M.tag; M.tag = "leaf."; M.cast(*cone(c, [(0, rad[0]), (h * .5, rad[0] * .7), (h * .9, .02)], 5), "shade" if near else "shadefar", hides=False); M.tag = was
    if near:                                                                      # what the twigs leave of the sun: a net of slivers
        for q in range(26): a = q * 2.39996; e = h * .30 * (q / 26) ** .5; p = mid + [np.cos(a) * e, r.uniform(-.18, .26) * h, np.sin(a) * e]; z = h * r.uniform(.05, .10); M.cast(np.array([p + UP * z, p + RIGHT * z * .10 - UP * z, p - RIGHT * z * .10 - UP * z]), [[0, 1, 2]], hides=False)
    M.ghost(c + UP * h * .68, (h * .42, h * .46, h * .42), .12)
    return pts


# --- low things ----------------------------------------------------------------------------------------------------------------------------
def blades(M, c, s=.4, name="grass", col=HAY, g="sprig", n=2, sway=.6, k=None, aspect=1.0):
    """Dry grass, reeds, straw: cards that stand with their foot at c."""
    r = r_; c = np.asarray(c, float); k = r.integers(0, 9, n) if k is None else np.full(n, k); ya = np.radians(r.uniform(-30, 30, n) + np.arange(n) * 55 * (n > 1)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; sz = s * r.uniform(.85, 1.15, n); U = unit(UP + np.cross(R0, UP) * r.uniform(-.05, .25, (n, 1))); p = c + U * (sz * aspect * .47)[:, None] + BACK * (np.arange(n) * .02)[:, None]; cl = cell(name, k); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]])
    M.cards(p, np.repeat(unit(UP + BACK * .25)[None], n, 0), R0, U, np.stack([sz, sz * aspect], 1), cl, np.asarray(col) * r.uniform(.84, 1.14, (n, 1)) * (1 + r.uniform(-.06, .06, (n, 3))), sway, g)


def bush(M, c, s=.8, seed=0, n=12, g="leaf", load=1.0):
    """A juniper or a young shrub under the snow: dark sprigs below, a thick hood on top."""
    r = np.random.default_rng(seed + 60); size = np.array([1.0, .78, 1.0]) * s; c = np.asarray(c, float) + UP * s * .28; i = np.arange(n) + .5; a = i * 2.39996 + r.uniform(0, 6.28); y = np.clip(.75 - 1.5 * i / n + r.uniform(-.1, .1, n), -.75, 1); q = np.sqrt(np.clip(1 - y * y, 0, 1)); d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1); p = c + d * size / 2 * r.uniform(.7, 1.0, (n, 1)); nn = unit(d / size * size.mean() + UP * .45); ya = np.radians(r.uniform(-28, 28, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; U0 = unit(UP + R0 * r.uniform(-.4, .4, (n, 1))); z = s * r.uniform(.55, .82, n); o = np.argsort(p @ BACK)
    M.cards(p[o], nn[o], R0[o], U0[o], np.stack([z, z], 1)[o], cell("shrub", r.integers(0, 9, n))[o], (WHITE_ * r.uniform(.8, 1.15, (n, 1)))[o], .15, g); M.ghost(c, size * .9, .35)
    for k in range(4): b = k * 1.9 + seed; e = .20 * s * (k > 0); M.heap(c + [np.cos(b) * e, s * (.26 - .07 * (k > 0)) , np.sin(b) * e], s * r.uniform(.24, .34), s * r.uniform(.12, .20) * load, seed * 7 + k, n=5, seg=10)


def fircard(M, c, s=.5, n=3, g="leaf", sway=.1, yaw=None, seed=0):
    """Cut sprigs of spruce: wreaths, garlands, covers over the flower beds."""
    r = np.random.default_rng(seed + 9); c = np.asarray(c, float); ya = np.radians(r.uniform(-30, 30, n)) if yaw is None else np.full(n, yaw); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; ro = r.uniform(0, 6.28, n); ut = UP * np.cos(ro)[:, None] + R0 * np.sin(ro)[:, None]; rt = R0 * np.cos(ro)[:, None] - UP * np.sin(ro)[:, None]; M.cards(c + r.normal(0, s * .10, (n, 3)), np.repeat(unit(UP * .5 + BACK)[None], n, 0), rt, ut, np.full((n, 2), s), cell("fir", r.integers(0, 3, n)), WHITE_ * r.uniform(.85, 1.1, (n, 1)), sway, g)


def forest(M, pts, hs, seed=0, g="farleaf", stretch=2.5, small=False):
    """Many far spruces, one card each, standing with their feet at pts; the forest floor below them is dark."""
    r = np.random.default_rng(seed + 77); pts, hs = np.asarray(pts, float), np.asarray(hs, float); n = len(pts); ya = np.radians(r.uniform(-14, 14, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; o = np.argsort(pts @ BACK); U = np.repeat(UP[None], n, 0); cl = cell("small" if small else "tree", r.integers(0, 4, n)); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]]); M.cards((pts + UP * (hs * .485)[:, None])[o], np.repeat(unit(UP * .55 + BACK)[None], n, 0), R0[o], U, np.stack([hs / stretch * 1.04, hs], 1)[o], cl[o], (WHITE_ * r.uniform(.80, 1.16, (n, 1)))[o], .10, g)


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
    green = lambda v: np.clip(np.array([.34, .50, .44]) * v * 1.6, 0, 1); snow = lambda v: np.clip(np.array([.86, .92, 1.0]) * v, 0, 1); rime = lambda v: np.clip(np.array([.84, .90, .98]) * v, 0, 1); bark = lambda v: np.clip(np.array([.50, .42, .40]) * v * 1.4, 0, 1)
    for k in range(5):                                                                         # boughs: foot at the bottom, tip at the top; snow along the rib
        cv = np.zeros((4 * C, C, 4)); n = 62
        for i in range(n):
            f = i / (n - 1); y = 250 - 226 * f; L = 30.5 * np.interp(f, [0, .08, .35, .75, 1], [.42, .78, 1, .74, .22]) * r.uniform(.80, 1.06); a = np.radians(np.interp(f, [0, .5, 1], [64, 52, 26]) + r.normal(0, 7))
            for s in (-1, 1):
                x1, y1 = 31.5 + s * np.sin(a) * L, y - np.cos(a) * L; v = r.uniform(.42, .82); line(cv, 31.5 + s, y, x1, y1, green(v * .55), green(v * 1.05)); m = int(L / 2.6)
                for q in range(1, m + 1):                                                   # needles hang from every twig
                    t = q / m; px, py = 31.5 + s + (x1 - 31.5 - s) * t, y + (y1 - y) * t
                    for e in (-1, 1): b = a + e * r.uniform(.6, 1.1); l = r.uniform(3.0, 6.0) * (1.1 - .4 * t); line(cv, px, py, px + s * np.sin(b) * l, py - np.cos(b) * l, green(v * r.uniform(.45, .8)), green(v * r.uniform(.8, 1.35)))
        amount = (.80, .58, .34, .10, 1.0)[k]
        for i in range(int(330 * amount)):                                                     # snow lies along the twigs, more of it towards the rib
            f = r.random(); y = 246 - 224 * f; L = 29 * np.interp(f, [0, .08, .35, .75, 1], [.42, .78, 1, .74, .22]); a = np.radians(np.interp(f, [0, .5, 1], [64, 52, 26]) + r.normal(0, 6)); sd = r.choice([-1, 1]); t0, t1 = sorted(np.clip(r.normal(.34, .30, 2), 0, .92)); t1 = max(t1, t0 + .10); v = r.uniform(.84, 1.0)
            for w_ in range(r.integers(1, 4)): line(cv, 31.5 + sd * np.sin(a) * L * t0, y - np.cos(a) * L * t0 - w_, 31.5 + sd * np.sin(a) * L * (t1 - .03 * w_), y - np.cos(a) * L * t1 - w_, snow(v * (.80 + .10 * w_)), snow(v * (.76 + .10 * w_)))
        put("bough", k, cv)
    def spruce_art(w, h_, tiers, wide, load, s_):                                               # a whole tree: boughs in a ring, painted from the back to the front
        cv = np.zeros((h_, w, 4)); m = w / 2; q_ = h_ / 320; items = []; line(cv, m, h_ - 1, m, h_ * .08, bark(.40)); line(cv, m + 1, h_ - 1, m + 1, h_ * .2, bark(.30)); line(cv, m - 1, h_ - 1, m - 1, h_ * .5, bark(.45))
        for i in range(tiers):
            f = i / (tiers - 1); y0 = h_ * (.045 + .865 * f ** .96); R_ = (2.5 + wide * w / 2 * f ** .80) * r.uniform(.90, 1.08); n = int(5 + 9 * f)
            for j in range(n): a = (j + r.uniform(-.3, .3)) * 2 * np.pi / n + i * 1.13; items.append((i + .8 * np.cos(a), a, y0 + r.uniform(-2, 2) * q_, R_ * r.uniform(.80, 1.12), f))
        for key, a, y0, R_, f in sorted(items, key=lambda z: z[0]):
            front = np.cos(a); x1 = np.sin(a) * R_; drop = (6 + 26 * f) * q_ * (.75 + .25 * front) + front * 9 * f * q_; side = .92 - .16 * np.sin(a); lit = (.52 + .34 * (front > -.3)) * side; n = max(5, int(R_ * .85)); P = [(m + x1 * t, y0 - 2 * q_ + drop * t ** 1.35 - 5 * q_ * t * (1 - t)) for t in np.linspace(0, 1, n)]
            for z, (x, y) in enumerate(P):                                                # needles hang from the bough, longest in its middle
                t = z / (n - 1); l = (3.5 + 10 * f) * q_ * np.sin(np.pi * min(t * .8 + .22, 1)) + 1.5
                for _ in range(2): e = r.uniform(-.9, .9); v = lit * r.uniform(.42, .95); line(cv, x, y, x + e * l * .7 + np.sign(x1) * l * .25, y + l * r.uniform(.5, 1.05), green(v * .55), green(v * 1.05))
            if r.random() < load:                                                          # snow along its back, broken off at the tip
                t0, t1 = r.uniform(.04, .30), r.uniform(.62, 1.0); th = (1.6 + 3.4 * f) * q_ * r.uniform(.7, 1.3)
                for z, (x, y) in enumerate(P):
                    t = z / (n - 1)
                    if t0 < t < t1: k_ = np.sin(np.pi * (t - t0) / (t1 - t0)) ** .5 * th + .6; [line(cv, x - .5, y - k_ * e, x + 1.0, y - k_ * e, snow((.62 + .40 * e) * side * (1.0 if front > -.3 else .72))) for e in np.linspace(0, 1, max(2, int(k_) + 1))]
        for y in range(int(h_ * .012), int(h_ * .06)): line(cv, m, y, m + 1, y, snow(.96 if y < h_ * .045 else .8))
        return cv

    def crown_art(w, h_):                                                                       # the crown of a birch: forks, twigs, hanging tips white with rime
        cv = np.zeros((h_, w, 4)); todo = [(w / 2, h_ * .80, -np.pi / 2 + r.uniform(-.1, .1), h_ * .20, 0)]
        for i in range(7): todo.append((w / 2 + r.uniform(-2, 2), h_ * (.86 - .055 * i), -np.pi / 2 + (1 if i % 2 else -1) * r.uniform(.28, .62), h_ * r.uniform(.15, .20), 1))
        while todo:
            x, y, a, l, d = todo.pop(); m = max(3, int(l / 5))
            for _ in range(m):
                a += r.normal(0, .10) + (.0 if d < 4 else .13 * np.sign(np.cos(a) + 1e-3)); x2, y2 = x + np.cos(a) * l / m, y + np.sin(a) * l / m
                c = bark(.55 + .10 * d) if d < 3 else rime(r.uniform(.62, .84)); line(cv, x, y, x2, y2, c); (line(cv, x + 1, y, x2 + 1, y2, bark(.42)) if d < 2 else line(cv, x, y - 1, x2, y2 - 1, rime(.93)) if d < 5 else None)
                x, y = x2, y2
                if d >= 3 and r.random() < .6: q = r.uniform(4, 13); line(cv, x, y, x + r.uniform(-2.5, 2.5), y + q, rime(.70), rime(1.0))
            if d < 6: [todo.append((x, y, a + s_ * r.uniform(.16, .50), l * r.uniform(.62, .84), d + 1)) for s_ in ((-1, 1) if d else (-1, 0, 1))]
        return cv
    for k, (t, wd, ld) in enumerate(((21, .94, .80), (18, .98, .62), (24, .82, .86), (20, .90, .48))): put("tree", k, spruce_art(2 * C, 5 * C, t, wd, ld, k)); put("small", k, spruce_art(C, 3 * C, t - 7, .92, ld + .08, k))
    for k, (t, wd, ld) in enumerate(((29, .92, .78), (26, .88, .64))): put("tall", k, spruce_art(3 * C, 8 * C, t, wd, ld, k))
    for k in range(2): put("crown", k, crown_art(4 * C, 4 * C))
    for k in range(3):
        cv = np.zeros((2 * C, C, 4))                                                           # a spray of birch twigs that hang and carry rime
        for i in range(9):
            x, y, a, l = 32 + r.normal(0, 3.2), r.uniform(1, 14), r.normal(0, .55), r.uniform(56, 112); m = 22; px, py = x, y; v = r.uniform(.75, 1.0)
            for t in range(1, m + 1):
                a *= .955; qx, qy = px + np.sin(a) * l / m, py + np.cos(a) * l / m; line(cv, px, py, qx, qy, bark(.80) if t < 9 else rime(v * .72))
                if t > 2 and r.random() < .6: b = a + r.choice([-1, 1]) * r.uniform(.35, .85); L = r.uniform(5, 14) * (1.15 - t / m * .6); line(cv, qx, qy, qx + np.sin(b) * L, qy + np.cos(b) * L + 2, rime(v * .66), rime(v * .98))
                px, py = qx, qy
        put("twig", k, cv)
        cv = np.zeros((C, C, 4))                                                                # shrub: dark sprigs, white shoulders
        for i in range(120): x, y = 32 + r.normal(0, 11), 34 + r.normal(0, 9); a = np.radians(r.normal(-90, 62)); l = r.uniform(5, 12); v = r.uniform(.40, .90); line(cv, x, y, x + np.cos(a) * l, y + np.sin(a) * l, green(v * .6), green(v)); (line(cv, x, y, x + np.cos(a + .6) * l * .6, y + np.sin(a + .6) * l * .6, green(v * .8)))
        for i in range((26, 14, 34)[k]): x, y = 32 + r.normal(0, 10), 26 + r.normal(0, 7); q = r.uniform(1.0, 2.8); (blob(cv, x, y + .8, q, snow(.74)), blob(cv, x, y, q * .8, snow(.98))) if cv[int(np.clip(y, 0, 63)), int(np.clip(x, 0, 63)), 3] else None
        put("shrub", k, cv); cv = np.zeros((C, C, 4))                                            # a cut sprig, with cones on the second
        for f in np.linspace(0, 1, 34):
            y = 60 - 54 * f; L = 25 * np.interp(f, [0, .2, 1], [.5, 1, .25]); a = np.radians(np.interp(f, [0, 1], [62, 26]))
            for s in (-1, 1): v = r.uniform(.45, .85); x1, y1 = 32 + s * np.sin(a) * L, y - np.cos(a) * L; line(cv, 32, y, x1, y1, green(v * .6), green(v)); [line(cv, 32 + (x1 - 32) * t, y + (y1 - y) * t, 32 + (x1 - 32) * t + s * r.uniform(1, 4), y + (y1 - y) * t - r.uniform(1, 5), green(v * r.uniform(.7, 1.3))) for t in (.3, .55, .8, 1)]
        if k == 1: [blob(cv, x, y, 3.0, (.50, .34, .24)) or blob(cv, x - .6, y - 1, 1.4, (.68, .48, .34)) for x, y in ((26, 44), (37, 38), (30, 28))]
        if k == 2: [blob(cv, 32 + r.normal(0, 9), 34 + r.normal(0, 12), r.uniform(1, 2.4), snow(.96)) for _ in range(20)]
        put("fir", k, cv); cv = np.zeros((C, C, 4))                                              # straw and dead stalks
        for i in range(30): x = 32 + r.normal(0, 9); a = np.radians(r.normal(-90, 42)); l = r.uniform(12, 34); v = r.uniform(.5, .95); line(cv, x, 62, x + np.cos(a) * l, 62 + np.sin(a) * l, (v * .72, v * .60, v * .42), (v, v * .88, v * .66))
        put("straw", k, cv)
    for k in range(5):                                                                           # dry grass with frost on the tips, reeds with their plumes
        cv = np.zeros((C, C, 4)); n = 26 if k < 3 else 14
        for i in range(n):
            x = 32 + r.normal(0, 8); H_ = r.uniform(16, 52 if k != 2 else 32); b = r.normal(0, 16); v = .45 + .50 * i / n; q = [(x + b * t ** 2, 62 - H_ * t, t) for t in np.linspace(0, 1, 9)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], np.clip(np.array([.86, .74, .54]) * v * (.6 + .5 * q[j][2]) if j < 6 else np.array([.90, .92, .96]) * (v * .5 + .5), 0, 1)) for j in range(8)]
        put("grass", k, cv); cv = np.zeros((2 * C, C, 4))
        for i in range(20):
            x = 32 + r.normal(0, 8); H_ = r.uniform(56, 116); b = r.normal(0, 13); v = .45 + .5 * i / 20; px, py = x, 126
            for t in np.linspace(0, 1, 14)[1:]: qx, qy = x + b * t ** 2.2, 126 - H_ * t; line(cv, px, py, qx, qy, np.clip(np.array([.88, .74, .52]) * v * (.6 + .5 * t), 0, 1)); px, py = qx, qy
            if i % 2 == 0: [line(cv, px + r.uniform(-1, 1), py + q, px + r.uniform(-3, 3) + b * .1, py + q + 3, (.62 + .1 * r.random(), .50, .42)) for q in range(12)]; [blob(cv, px + r.normal(0, 1), py + r.uniform(-1, 4), 1.1, snow(.95)) for _ in range(4)]
            for _ in range(2): t = r.uniform(.25, .75); ax, ay = x + b * t ** 2.2, 126 - H_ * t; s = r.choice([-1, 1]); line(cv, ax, ay, ax + s * r.uniform(7, 13), ay - r.uniform(-6, 9), np.clip(np.array([.84, .72, .52]) * v, 0, 1), (.90, .90, .92))
        put("reed", k, cv)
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
