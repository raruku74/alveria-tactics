"""Pines, cedars, cherry trees, shrubs, grass and reeds: trunks as bodies, foliage as cards cut from one leaf sheet. The camera of
the stage never turns, so most cards look its way; the light still sees round crowns, because every card carries the normal of
the cushion it belongs to."""
import numpy as np
from kit import *

PINE, CEDAR, BROAD, AZALEA = rgb("#52663c"), rgb("#3c5a40"), rgb("#587038"), rgb("#64793f")
BLOSSOM, STRAWG, GREEN, REED = rgb("#e2a2b4"), rgb("#8f8d52"), rgb("#6b8040"), rgb("#8d9350")
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
CELL = 64; SHEET = 512                                                         # pixels
# name -> column, row, columns, rows, how many drawings side by side
ART = dict(pine=(0, 0, 1, 1, 4), pinelow=(4, 0, 1, 1, 4), cedar=(0, 1, 1, 1, 4), blossom=(4, 1, 1, 1, 4), broad=(0, 2, 1, 1, 4), azalea=(4, 2, 1, 1, 4), grass=(0, 3, 1, 1, 5), fern=(5, 3, 1, 1, 3), reed=(0, 4, 1, 2, 4), weed=(4, 4, 1, 1, 2), ivy=(6, 4, 1, 1, 2), flower=(4, 5, 1, 1, 2), kelp=(6, 5, 1, 1, 2))
r_ = np.random.default_rng(4)


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def tuft(M, c, size, name, tint, n, w=(.62, .95), g="leaf", low=.42, sway=.4, r=None, roll=28, up=.45, face=.72, spread=None, open_=.45, flat=.0, aspect=1.0):
    """A cushion of foliage: n cards round the ellipsoid `size`, dark below and inside, light on top."""
    r = r or r_; c, size = np.asarray(c, float), np.asarray(size, float); i = np.arange(n) + .5; a = i * 2.39996 + r.uniform(0, 6.28); y = 1 - 1.72 * i / n + r.uniform(-.1, .1, n); y = np.clip(y, -.75, 1); q = np.sqrt(np.clip(1 - y * y, 0, 1)); d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1)
    k = r.uniform(.62, 1.0, (n, 1)); p = c + d * size / 2 * k; nn = unit(d / size * size.mean() + UP * up); yaw = np.where(r.random(n) < face, r.uniform(-24, 24, n), r.uniform(-180, 180, n)); ro = np.radians(r.uniform(-roll, roll, n)); ya = np.radians(yaw)
    R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; tilt = np.radians(r.uniform(-8, 34, n) + 50 * flat); F0 = np.cross(R0, UP); U0 = UP * np.cos(tilt)[:, None] + F0 * -np.sin(tilt)[:, None] * -1.0; rt = R0 * np.cos(ro)[:, None] + U0 * np.sin(ro)[:, None]; ut = U0 * np.cos(ro)[:, None] - R0 * np.sin(ro)[:, None]
    s = r.uniform(*w, n); flip = np.where(r.random(n) < .5, 1, -1); cl = cell(name, r.integers(0, 9, n)); cl = np.where(flip[:, None] > 0, cl, cl[:, [2, 1, 0, 3]]); lum = low + (1.10 - low) * np.clip(.5 + .5 * d[:, 1] + .12 * (k[:, 0] - .8) * 4, 0, 1); t = np.asarray(tint, float) * (lum * r.uniform(.84, 1.16, n))[:, None] * (1 + r.uniform(-.06, .06, (n, 3)))
    order = np.argsort(p @ BACK); M.cards(p[order], nn[order], rt[order], ut[order], np.stack([s, s * aspect], 1)[order], cl[order], t[order], sway * (.5 + .5 * (d[order, 1] * .5 + .5)), g); M.ghost(c, size * .94, open_)


def pine(M, c, h=6.5, lean=(.6, -.2), g="leaf", w="world", seed=0, spread=1.0, first=.40, pads=9, col=PINE, density=1.0, root=True):
    """黒松: a bent trunk with flat cushions, as the sea wind shapes it."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); L = np.array([lean[0], 0, lean[1]], float); t = np.linspace(0, 1, 13); side = np.array([-L[2], 0, L[0]]) + 1e-3; side = side / np.linalg.norm(side); k = h / 6.5
    pts = c - UP * .1 + np.outer(t, UP) * h * .93 + np.outer(t ** 1.35, L) * h * .42 + np.outer(np.sin(t * 5.2 + seed) * .035 * h * t ** .5, side); bark = tone(rgb("#836752"), .06); rad = np.interp(t, [0, .06, .25, .6, 1], [.235, .185, .155, .11, .045]) * k ** .7; M.tube("bark", pts, rad, bark, 12 if w == "world" else 8, .3, w, wob=.10)
    if root:
        for q in range(5): a = q * 1.257 + r.uniform(-.3, .3); M.tube("bark", [c + [np.cos(a) * .08, .20 * k, np.sin(a) * .08], c + np.array([np.cos(a) * .22, .05, np.sin(a) * .22]) * k ** .5, c + np.array([np.cos(a) * .40, -.06, np.sin(a) * .40]) * k ** .5], [.085, .06, .02], bark * .95, 7, .3, w)
    fs = np.linspace(first, .93, pads); a0 = r.uniform(0, 6.28); at = lambda f: np.array([np.interp(f, t, pts[:, q]) for q in range(3)])
    for i, f in enumerate(fs):
        a = a0 + i * 2.4 + r.uniform(-.4, .4); p = at(f); reach = h * (.27 - .15 * (f - first) / (.93 - first)) * spread * r.uniform(.8, 1.15); out = np.array([np.cos(a), .16, np.sin(a)]) * reach; e = p + out; m = (p + e) / 2 + UP * .04 * h * r.uniform(-.3, 1); q = np.linspace(0, 1, 6)[:, None]; br = p * (1 - q) ** 2 + 2 * m * q * (1 - q) + e * q * q; rb = np.interp(f, t, rad) * .62; M.tube("bark", br, np.linspace(rb, rb * .3, 6), bark * .92, 7, .3, w)
        s = np.array([1.0, .34, .92]) * h * .30 * (1.18 - .42 * (f - first) / (.93 - first)) * spread * r.uniform(.88, 1.12)
        for u, v, z in ((0, 0, 1.0), (r.uniform(-.34, -.22), -.05, .72), (r.uniform(.22, .34), .05, .70)):
            pc = e + np.array([u * s[0], v * s[0] + .05 * k, r.uniform(-.25, .25) * s[2]]); tuft(M, pc, s * z, "pine", col * r.uniform(.92, 1.08), max(6, int(26 * z * density)), (.62 * k ** .4, .92 * k ** .4), g, r=r, roll=22, sway=.35, open_=.50)
    s = np.array([1.0, .46, .92]) * h * .27 * spread; tuft(M, pts[-1] + UP * .05 * h, s, "pine", col * 1.06, int(34 * density), (.62 * k ** .4, .92 * k ** .4), g, r=r, roll=22, sway=.4, open_=.45)


def cedar(M, c, h=11.0, g="farleaf", w="far", seed=0, col=CEDAR, density=1.0):
    """杉: a straight stem and drooping sprays in layers."""
    r = np.random.default_rng(seed + 900); c = np.asarray(c, float); M.lathe("bark", c - UP * .4, [(0, h * .034), (h * .08, h * .024), (h * .55, h * .015), (h * .9, h * .004)], rgb("#64463a"), 8, g=w, cap=(False, False)); n = max(6, int(h / .95)); P, N, Rr, U, S, C, T = [], [], [], [], [], [], []
    for i in range(n):
        f = i / (n - 1); y = h * (.17 + .80 * f); rr = h * .185 * (1.04 - f) ** .82 + .10; m = max(3, int((13 - 8 * f) * density)); a = np.arange(m) * 2 * np.pi / m + r.uniform(0, 6)
        for q in a: d = np.array([np.cos(q), 0, np.sin(q)]); see = d @ BACK; s = rr * r.uniform(1.15, 1.5) + .30; ya = np.radians(r.uniform(-26, 26)); R0 = RIGHT * np.cos(ya) + BACK * np.sin(ya); P.append(c + UP * (y - .10 * h * .2) + d * rr * r.uniform(.35, .72)); N.append(unit(d + UP * .55)); Rr.append(R0); U.append(unit(UP * .96 + np.cross(R0, UP) * .28)); S.append([s, s]); C.append(cell("cedar", r.integers(0, 4))); T.append(col * (.52 + .46 * f + .20 * max(see, -.4)) * r.uniform(.86, 1.14) * (1 + r.uniform(-.05, .05, 3)))
        M.ghost(c + UP * y, np.array([rr * 1.7, h / n * 1.25, rr * 1.7]), .35)
    M.cards(*[np.array(q) for q in (P, N, Rr, U, S, C, T)], .25, g)


def broadleaf(M, c, h=6.0, g="farleaf", w="far", seed=0, col=BROAD, density=1.0):
    r = np.random.default_rng(seed + 500); c = np.asarray(c, float); M.tube("bark", [c - UP * .3, c + UP * h * .3 + [.1, 0, .05], c + UP * h * .62], [h * .032, h * .024, h * .012], rgb("#5c4a3c"), 8, .3, w, wob=.1)
    for i in range(6): a = i * 1.05 + r.uniform(-.3, .3); q = h * .24 * (i > 0); p = c + UP * h * (r.uniform(.52, .74) if i else .82) + np.array([np.cos(a) * q, 0, np.sin(a) * q]); s = np.array([.50, .38, .50]) * h * r.uniform(.8, 1.12); tuft(M, p, s, "broad", col * r.uniform(.88, 1.12), int(26 * density), (.85, 1.35), g, r=r, roll=60, sway=.3)


def sakura(M, c, h=4.4, g="leaf", w="world", seed=1):
    r = np.random.default_rng(seed + 7); c = np.asarray(c, float); bark = rgb("#6a5250"); f = c + UP * h * .42 + np.array([.10, 0, -.10]); M.tube("bark", [c - UP * .1, c + UP * .10, c + UP * h * .2 + [-.06, 0, .03], c + UP * h * .32 + [.02, 0, -.04], f], [.24, .17, .145, .135, .13], bark, 12, .4, w, wob=.12); tips = []
    for i in range(6): a = i * 1.047 + r.uniform(-.25, .25) + seed; e = f + np.array([np.cos(a) * h * .30, h * r.uniform(.18, .32), np.sin(a) * h * .30]); m = (f + e) / 2 + UP * .06 * h; q = np.linspace(0, 1, 6)[:, None]; br = f * (1 - q) ** 2 + 2 * m * q * (1 - q) + e * q * q; M.tube("bark", br, np.linspace(.095, .025, 6), bark, 7, .4, w); tips += [(e, 1.0), (br[3] + UP * .16, .78)]
    tips.append((f + UP * h * .42, 1.0))
    for p, z in tips: tuft(M, p + UP * .08, np.array([.42, .27, .42]) * h * z * r.uniform(.9, 1.1), "blossom", BLOSSOM * (.86, .80, .84) * r.uniform(.90, 1.06), int(30 * z), (.62, .92), g, low=.70, r=r, roll=70, sway=.45, up=.7, open_=.55)


def shrub(M, c, s=.9, g="farleaf", seed=0, col=AZALEA, name="azalea", n=16): tuft(M, np.asarray(c, float) + UP * s * .30, np.array([1.0, .72, 1.0]) * s, name, col, n, (s * .55, s * .82), g, r=np.random.default_rng(seed + 60), roll=25, sway=.2, open_=.3)


def blades(M, c, s=.4, name="grass", col=GREEN, g="sprig", n=2, sway=.8, k=None, aspect=1.0):
    """Grass, fern or reeds standing on the ground: cards with their foot at c."""
    r = r_; c = np.asarray(c, float); k = r.integers(0, 9, n) if k is None else np.full(n, k); ya = np.radians(r.uniform(-30, 30, n) + np.arange(n) * 55 * (n > 1)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; sz = s * r.uniform(.85, 1.15, n); U = unit(UP + np.cross(R0, UP) * r.uniform(-.05, .25, (n, 1))); p = c + U * (sz * aspect * .47)[:, None] + BACK * (np.arange(n) * .02)[:, None]; cl = cell(name, k); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]])
    M.cards(p, np.repeat(unit(UP + BACK * .25)[None], n, 0), R0, U, np.stack([sz, sz * aspect], 1), cl, np.asarray(col) * .84 * r.uniform(.84, 1.14, (n, 1)) * (1 + r.uniform(-.06, .06, (n, 3))), sway, g)


# --- the leaf sheet: small drawings, one pixel as large as a pixel of the figures ---------------------------------------------------------------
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
    g = lambda v, a=0, b=0: np.clip(np.array([v * (1 + a), v, v * (1 + b)]), 0, 1)
    for k in range(4):                                                                         # pine: fans of needles on short twigs
        for name, dark in (("pine", 1.0), ("pinelow", .8)):
            cv = np.zeros((C, C, 4)); tw = [(r.uniform(12, 52), r.uniform(20, 52)) for _ in range(17)]; tw.sort(key=lambda p: p[1] + r.uniform(-4, 4))
            for i, (x, y) in enumerate(tw[::1]):
                lay = i / 16; b = (.34 + .30 * lay) * dark; line(cv, 32, 50, x, y + 3, g(.24, .3, -.2))
                for q in range(24): a = np.radians(r.normal(-90, 44)); L = r.uniform(7, 12); v = b * (.72 + .52 * max(0, -np.sin(a))) * r.uniform(.85, 1.25); line(cv, x, y, x + np.cos(a) * L, y + np.sin(a) * L * .85, g(v * .72, -.05, -.12), g(min(v * 1.45, 1.0), .05, -.10))
            put(name, k, cv)
        cv = np.zeros((C, C, 4))                                                                # cedar: drooping sprays
        for i in range(30):
            y0 = 6 + i * 1.55; s = (-1) ** i; wide = 6 + 24 * np.sin(np.clip(y0 / 58, 0, 1) * np.pi * .62); x = 32 + s * r.uniform(.05, .95) * wide; y = y0 + r.uniform(0, 6); v = .30 + .010 * (54 - i) * .55 + r.uniform(-.06, .1)
            for q in range(26): a = np.radians(90 + r.normal(0, 38)); L = r.uniform(4, 10); ox = x + r.uniform(-6, 6); line(cv, ox, y + r.uniform(-3, 3), ox + np.cos(a) * L * .7, y + np.sin(a) * L, g(v * .8, -.08, -.02), g(min(v * r.uniform(1.1, 1.9), 1.0), -.02, -.06))
        put("cedar", k, cv); cv = np.zeros((C, C, 4))                                             # blossom
        for _ in range(4): a = r.uniform(0, 6.28); line(cv, 32, 32, 32 + np.cos(a) * 24, 32 + np.sin(a) * 24, (.30, .22, .22))
        for i in range(330): q = i / 330; a, d = r.uniform(0, 6.28), 28 * r.random() ** .55; x, y = 32 + np.cos(a) * d, 32 + np.sin(a) * d * .9; v = .60 + .32 * q + .10 * (32 - y) / 32 + r.uniform(-.06, .06); blob(cv, x, y, r.choice([1.0, 1.5, 2.0]), np.clip([v * 1.03, v * .95, v * .98], 0, 1)); (blob(cv, x, y, 0, (.86, .50, .58)) if r.random() < .30 else None)
        put("blossom", k, cv)
        for name, n, L0, hue in (("broad", 300, 3.4, 0), ("azalea", 380, 2.3, .04)):              # leaves as little pointed strokes
            cv = np.zeros((C, C, 4)); cs = [(32 + np.cos(q * .698 + r.uniform(-.3, .3)) * w_ + 0, 33 + np.sin(q * .698 + r.uniform(-.3, .3)) * w_ * .88) for q in range(9) for w_ in [r.uniform(15, 20)]] + [(32, 33), (28, 28), (37, 37)]; pts = []
            for i_ in range(n): u_ = cs[r.integers(0, 12)]; a_, d_ = r.uniform(0, 6.28), r.uniform(6.5, 9.5) * r.random() ** .5; pts.append((u_[0] + np.cos(a_) * d_, u_[1] + np.sin(a_) * d_ * .85))
            pts.sort(key=lambda q: q[1] * -1 + r.uniform(-9, 9))
            for i, (x, y) in enumerate(pts):
                v = (.30 + .42 * i / n) * r.uniform(.8, 1.2) + .12 * (32 - y) / 32; b = r.uniform(0, 6.28); dx, dy = np.cos(b) * L0, np.sin(b) * L0 * .7
                line(cv, x - dx, y - dy, x + dx, y + dy, g(v, hue, -.12)); line(cv, x - dx * .5, y - dy * .5 - 1, x + dx * .6, y + dy * .6 - 1, g(min(v * 1.28, 1), hue, -.1)); line(cv, x - dx * .5, y - dy * .5 + 1, x + dx * .5, y + dy * .5 + 1, g(v * .72, hue, -.05))
            put(name, k, cv)
        cv = np.zeros((2 * C, C, 4))                                                              # reeds
        for i in range(26):
            x = 32 + r.normal(0, 7); H_ = r.uniform(62, 118); b = r.normal(0, 13); v = .32 + .5 * i / 26; px, py = x, 126
            for t in np.linspace(0, 1, 14)[1:]: qx, qy = x + b * t ** 2.2, 126 - H_ * t; line(cv, px, py, qx, qy, g(v * (.55 + .6 * t), .02, -.15)); (line(cv, px + 1, py, qx + 1, qy, g(v * (.45 + .5 * t), .02, -.15)) if t < .75 else None); px, py = qx, qy
            if i % 3 == 0: [line(cv, px + r.uniform(-1, 1), py + q * 1.0, px + r.uniform(-3, 3) + b * .1, py + q + 3, (.62 + .1 * r.random(), .50, .36)) for q in range(12)]
            for _ in range(3): t = r.uniform(.25, .75); ax, ay = x + b * t ** 2.2, 126 - H_ * t; s = r.choice([-1, 1]); line(cv, ax, ay, ax + s * r.uniform(7, 13), ay - r.uniform(4, 14), g(v * .9, .02, -.15), g(min(v * 1.3, 1), .02, -.15))
        put("reed", k, cv)
    for k in range(5):                                                                           # grass
        cv = np.zeros((C, C, 4)); n = 30 if k < 3 else 16
        for i in range(n): x = 32 + r.normal(0, 7); H_ = r.uniform(18, 56 if k != 2 else 34); b = r.normal(0, 14); v = .30 + .52 * i / n; px, py = x, 62; q = [(x + b * t ** 2, 62 - H_ * t, t) for t in np.linspace(0, 1, 9)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], g(min(v * (.5 + .62 * q[j][2]), 1), .03, -.2)) for j in range(8)]
        put("grass", k, cv)
    for k in range(3):                                                                           # fern
        cv = np.zeros((C, C, 4))
        for i in range(8):
            a = np.radians(-90 + (i - 3.5) * 21 + r.uniform(-6, 6)); L = r.uniform(24, 34)
            for t in np.linspace(.08, 1, 17):
                x, y = 32 + np.cos(a) * L * t, 60 + np.sin(a) * L * t * (1 - .25 * t) + 8 * t * t; w = 7 * (1 - t) + 1.5; v = .40 + .35 * t
                for s in (-1, 1): line(cv, x, y, x + s * w * abs(np.sin(a)) + w * .3 * np.cos(a), y + w * .35, g(v, -.02, -.2), g(v * 1.25, -.02, -.2))
        put("fern", k, cv)
    for k in range(2):
        cv = np.zeros((C, C, 4))                                                                 # bladder wrack left on the flats
        for i in range(12):
            a, x, y = r.uniform(0, 6.28), 32 + r.normal(0, 8), 32 + r.normal(0, 6)
            for t in range(9): nx, ny = x + np.cos(a) * 3, y + np.sin(a) * 2.2; v = r.uniform(.35, .8); line(cv, x, y, nx, ny, g(v, .1, -.3)); blob(cv, nx, ny, r.choice([0, 1]), g(v * 1.1, .12, -.3)); x, y, a = nx, ny, a + r.normal(0, .6)
        put("weed", k, cv); cv = np.zeros((C, C, 4))                                               # ivy hanging down a wall
        for i in range(90): t = r.random() ** .8; x = 32 + r.normal(0, 13 * (1 - .5 * t)); y = 3 + 56 * t; v = r.uniform(.4, .95) * (1 - .3 * t); blob(cv, x, y, r.choice([1, 1.5]), g(v, 0, -.2)); blob(cv, x, y + 1, 0, g(v * .6, 0, -.2))
        put("ivy", k, cv); cv = np.zeros((C, C, 4))                                               # small flowers of the beach
        for i in range(26): x, y = 32 + r.normal(0, 11), 60 - r.uniform(2, 20); line(cv, x, y, 32 + (x - 32) * .5, 62, g(.42, 0, -.2)); blob(cv, x, y, 1.0, ((.95, .92, .80) if k else (.86, .62, .84)) if i % 3 else g(.5, 0, -.2))
        put("flower", k, cv); cv = np.zeros((C, C, 4))                                             # kelp standing in shallow water
        for i in range(9):
            x = 32 + r.normal(0, 9); b = r.normal(0, 7); v = r.uniform(.35, .8)
            for t in np.linspace(0, 1, 60): xx = x + b * t + 3 * np.sin(t * 7 + i); w = 2.4 * np.sin(np.pi * min(t * 1.15 + .12, 1)); line(cv, xx - w, 62 - 54 * t, xx + w, 62 - 54 * t, g(v * (.6 + .5 * t), .12, -.3))
        put("kelp", k, cv)
    levels = []; a = A.copy(); a[..., :3] = np.where(a[..., 3:] > 0, a[..., :3], 0)
    want = (a[..., 3] > .5).mean(); prem = np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1); n = SHEET
    fill = a[..., :3].copy(); al = a[..., 3].copy()                                              # colour runs on under the empty pixels
    for _ in range(6):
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
    im = sheet()[0]; bg = np.array([90, 110, 120]); a = im[..., 3:] / 255.0; Image.fromarray((im[..., :3] * a * [.75, 1, .6] + bg * (1 - a)).astype("u1")).resize((1024, 1024), 0).save(sys.argv[1])
