"""Date palms, papyrus, reeds, grass and garden shrubs. Fronds are bent strips with small pixel drawings, folded along the rib like real
ones, so they show both a lit and a shaded side; everything low is a card. The camera never turns, so most cards look its way."""
import numpy as np
from kit import *

FROND, DRY, GRASS, REED, PAPY, SHRUB = rgb("#6f8a3e"), rgb("#a5824c"), rgb("#6f843c"), rgb("#76803f"), rgb("#4f6c36"), rgb("#5a7440")
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
CELL, SHEET = 64, 512                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(frond=(0, 0, 1, 4, 5), dates=(5, 0, 1, 1, 3), papyrus=(5, 1, 1, 2, 3), flower=(5, 3, 1, 1, 3), grass=(0, 4, 1, 1, 5), shrub=(5, 4, 1, 1, 3), reed=(0, 5, 1, 2, 5), lotus=(5, 5, 1, 1, 3), straw=(5, 6, 1, 1, 3))
r_ = np.random.default_rng(4)


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def frond(M, o, yaw, rise, L, droop, tint, k, g="leaf", w=.62, seg=7, fold=.34, sway=1.0, twist=0.0):
    """One leaf: starts at o, climbs with `rise` radians, bends down by `droop`; two strips folded along the rib."""
    t = np.linspace(0, 1, seg + 1); a = rise - droop * t ** 1.35; s = L / seg; h = np.array([np.sin(yaw), 0, np.cos(yaw)]); step_ = (np.cos(a)[:, None] * h + np.sin(a)[:, None] * UP) * s; p = np.asarray(o, float) + np.concatenate([np.zeros((1, 3)), np.cumsum((step_[1:] + step_[:-1]) / 2, axis=0)]); d = unit(np.gradient(p, axis=0)); side = unit(np.cross(d, UP) + 1e-6); side = side * np.cos(twist) + np.cross(d, side) * np.sin(twist); up = np.cross(side, d)
    half = w * L / 2.6 * (np.interp(t, [0, .12, .4, .8, 1], [.55, .85, 1, .92, .70])); u0, v0, u1, v1 = cell("frond", k); V, N, U, T, K, F = [], [], [], [], [], []
    for sg in (-1, 1):
        o_ = len(V) * (seg + 1); e = p + side * (sg * half * np.cos(fold))[:, None] - up * (half * np.sin(fold))[:, None]; n = unit(up * np.cos(fold) + side * sg * np.sin(fold) + UP * .25); V += [p, e]; N += [n, n]; um = (u0 + u1) / 2; ue = u1 if sg > 0 else u0; vv = v1 + (v0 - v1) * t; U += [np.stack([np.full(seg + 1, um), vv], 1), np.stack([np.full(seg + 1, ue), vv], 1)]; sh = (.80 + .30 * t)[:, None]; T += [tint * sh, tint * sh * (1.0 if sg > 0 else .92)]; K += [sway * t ** 1.6, sway * t ** 1.6]
        i = np.arange(seg); F += [np.stack([o_ + i, o_ + i + 1, o_ + i + seg + 2], 1), np.stack([o_ + i, o_ + i + seg + 2, o_ + i + seg + 1], 1)]
    M.add("bark", np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(F), np.clip(np.concatenate(T), 0, 1), np.clip(np.concatenate(K), 0, 1), g, raw=True)


def palm(M, c, h=7.0, lean=(.5, -.3), g="leaf", w="world", seed=0, n=30, L=2.9, dates=True, skirt=9, seg=7, col=FROND):
    """Date palm: a scaly stem that swells at the crown, young leaves upright, old ones hanging, dry ones below, dates between."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); t = np.linspace(0, 1, 12); l = np.array([lean[0], 0, lean[1]], float); pts = c - UP * .15 + np.outer(t, UP) * h + np.outer(t ** 1.7, l) * h * .28 + np.outer(np.sin(t * 3.0) * .02 * h, unit(np.cross(l + 1e-3, UP))); rad = np.interp(t, [0, .05, .14, .8, .92, 1], [.30, .235, .195, .165, .205, .13]) * (h / 7) ** .5; near = w == "world"
    M.tube("bark", pts, rad, tone(rgb("#93704c"), .06), 14 if near else 7, 0.0, w, wob=.05); top = pts[-1]
    if near:                                                              # stubs of cut leaves stand out of the upper stem
        for i in range(34): f = 1 - (i / 34) ** 1.2 * .40; a = i * 2.39996; p = np.array([np.interp(f, t, pts[:, q]) for q in range(3)]); d = np.array([np.sin(a), 0, np.cos(a)]); rr = np.interp(f, t, rad); M.beam("wood", p + d * rr * .7, p + d * (rr + .09) + UP * .13, .085 * (1.1 - .4 * i / 34), .035, tone(rgb("#a07c50"), .10), step=9, bevel=.006)
    for i in range(n):
        f = (i + .5) / n; a = i * 2.39996 + r.uniform(-.2, .2); rise = 1.38 - 1.55 * f ** 1.15 + r.uniform(-.08, .08); k = r.integers(0, 4); frond(M, top + np.array([np.sin(a), 0, np.cos(a)]) * .07 + UP * (.10 - .22 * f), a, rise, L * r.uniform(.86, 1.08) * (.80 + .25 * np.sin(np.pi * min(f + .25, 1))), 1.15 + .75 * f + r.uniform(-.1, .2), col * r.uniform(.84, 1.14) * (1.14 - .34 * f) * (1 + r.uniform(-.05, .05, 3)), k, g, seg=seg, twist=r.uniform(-.35, .35))
    for i in range(skirt): a = i * 2.39996 + 1.1; frond(M, top - UP * .30 + np.array([np.sin(a), 0, np.cos(a)]) * .10, a, -.55 + r.uniform(-.3, .2), L * r.uniform(.50, .72), .75, DRY * r.uniform(.78, 1.08), 4, g, seg=4, sway=.35, twist=r.uniform(-.5, .5))
    if dates:
        for i in range(6 if near else 3):
            a = i * 1.047 + r.uniform(-.3, .3) + seed; d = np.array([np.sin(a), 0, np.cos(a)]); q = top + d * .55 - UP * .42
            if near: M.tube("straw", [top - UP * .05 + d * .1, top + d * .38 + UP * .06, q + UP * .12], [.018, .016, .012], rgb("#d9a23c"), 4, g=w)
            s = r.uniform(.50, .66) * (L / 2.9); p = np.array([q, q]); ya = np.array([0, 1.2]); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; M.cards(p, np.repeat(unit(UP * .4 + BACK)[None], 2, 0), R0, np.repeat(UP[None], 2, 0), [[s * .8, s]] * 2, cell("dates", [i, i + 1]), WHITE_, .15, g)
    M.ghost(top + UP * .1, (L * 1.7, L * .62, L * 1.7), .55); return top


WHITE_ = np.array([.60, .60, .60])


def blades(M, c, s=.4, name="grass", col=GRASS, g="sprig", n=2, sway=.8, k=None, aspect=1.0):
    """Grass, reeds, papyrus: cards that stand with their foot at c."""
    r = r_; c = np.asarray(c, float); k = r.integers(0, 9, n) if k is None else np.full(n, k); ya = np.radians(r.uniform(-30, 30, n) + np.arange(n) * 55 * (n > 1)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; sz = s * r.uniform(.85, 1.15, n); U = unit(UP + np.cross(R0, UP) * r.uniform(-.05, .25, (n, 1))); p = c + U * (sz * aspect * .47)[:, None] + BACK * (np.arange(n) * .02)[:, None]; cl = cell(name, k); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]])
    M.cards(p, np.repeat(unit(UP + BACK * .25)[None], n, 0), R0, U, np.stack([sz, sz * aspect], 1), cl, np.asarray(col) * r.uniform(.84, 1.14, (n, 1)) * (1 + r.uniform(-.06, .06, (n, 3))), sway, g)


def bush(M, c, s=.9, col=SHRUB, g="leaf", n=16, seed=0, name="shrub"):
    """A cushion of small leaves: dark below and inside, light on top."""
    r = np.random.default_rng(seed + 60); size = np.array([1.0, .78, 1.0]) * s; c = np.asarray(c, float) + UP * s * .32; i = np.arange(n) + .5; a = i * 2.39996 + r.uniform(0, 6.28); y = np.clip(1 - 1.72 * i / n + r.uniform(-.1, .1, n), -.75, 1); q = np.sqrt(np.clip(1 - y * y, 0, 1)); d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1); k = r.uniform(.62, 1.0, (n, 1)); p = c + d * size / 2 * k; nn = unit(d / size * size.mean() + UP * .45); ya = np.radians(r.uniform(-28, 28, n)); ro = np.radians(r.uniform(-30, 30, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; ti = np.radians(r.uniform(-8, 34, n)); U0 = UP * np.cos(ti)[:, None] + np.cross(R0, UP) * np.sin(ti)[:, None]; rt = R0 * np.cos(ro)[:, None] + U0 * np.sin(ro)[:, None]; ut = U0 * np.cos(ro)[:, None] - R0 * np.sin(ro)[:, None]; z = s * r.uniform(.55, .82, n)
    t = np.asarray(col) * ((.45 + .65 * np.clip(.5 + .5 * d[:, 1], 0, 1)) * r.uniform(.84, 1.16, n))[:, None]; o = np.argsort(p @ BACK); M.cards(p[o], nn[o], rt[o], ut[o], np.stack([z, z], 1)[o], cell(name, r.integers(0, 9, n))[o], t[o], .25, g); M.ghost(c, size * .9, .35)


def pads(M, c, n=9, spread=1.1, y=-.29, seed=0):
    """Leaves of water lilies lying on the pool, a flower here and there."""
    r = np.random.default_rng(seed + 5)
    for i in range(n): a = i * 2.39996; q = spread * (i / n) ** .6; s = r.uniform(.20, .38); b = r.uniform(0, 6.28); k = 0 if i % 5 == 2 else r.integers(1, 3); p = np.array([[c[0] + np.cos(a) * q, y + .004 * i / n, c[1] + np.sin(a) * q]]); M.cards(p, UP[None], np.array([[np.cos(b), 0, np.sin(b)]]), np.array([[-np.sin(b), 0, np.cos(b)]]), [[s, s]], cell("lotus", k)[None], [WHITE_ if k == 0 else rgb("#4c7a48") * r.uniform(.85, 1.1)], [0.0], "sprig")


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
    g = lambda v, a=0, b=0: np.clip(np.array([v * (1 + a), v, v * (1 + b)]), 0, 1)
    for k in range(5):                                                                         # fronds: foot at the bottom, tip at the top
        cv = np.zeros((4 * C, C, 4)); dry = k == 4; n = 74 if not dry else 46
        for i in range(n):
            f = i / (n - 1); y = 244 - 232 * f; L = 30 * np.interp(f, [0, .08, .35, .75, 1], [.30, .72, 1, .82, .42]) * r.uniform(.86, 1.05); a = np.radians(np.interp(f, [0, .5, 1], [66, 50, 24]) + r.normal(0, 5 if not dry else 14))
            for s in (-1, 1):
                if dry and r.random() < .3: continue
                v = r.uniform(.40, .74) * (1.0 if s > 0 else .90); x1, y1 = 31.5 + s * np.sin(a) * L, y - np.cos(a) * L; line(cv, 31.5 + s, y, x1, y1, g(v * .74, -.02, -.2), g(min(v * 1.38, 1), .06, -.22)); line(cv, 31.5 + s, y + 1, 31.5 + s + (x1 - 31.5 - s) * .72, y + 1 + (y1 - y) * .72, g(v * .60, -.02, -.15), g(v * 1.0, 0, -.2))
        for y in range(8, 256): cv[y, 31:33, :3] = g(.86 - .20 * (y % 7 == 0), .12, -.38); cv[y, 31:33, 3] = 1; (cv.__setitem__((y, slice(30, 34), slice(0, 4)), [*g(.78, .12, -.36), 1]) if y > 226 else None)
        put("frond", k, cv)
    for k in range(3):
        cv = np.zeros((C, C, 4))                                                                # dates: strings of fruit
        for i in range(17):
            x = 32 + (i - 8) * 2.2 + r.normal(0, 1.5); e = r.uniform(38, 60); line(cv, 32 + (i - 8) * .5, 0, x, e, (.86, .62, .22))
            for y in np.arange(9, e, 3.4): t = y / e; v = r.uniform(.7, 1.0); blob(cv, 32 + (i - 8) * .5 + (x - 32 - (i - 8) * .5) * t + r.normal(0, 1.0), y, 1.5, np.array([.86, .44, .14]) * v if r.random() < .8 else np.array([.55, .22, .10]) * v); blob(cv, 32 + (i - 8) * .5 + (x - 32 - (i - 8) * .5) * t - .6, y - .8, 0, (1.0, .72, .34))
        put("dates", k, cv); cv = np.zeros((2 * C, C, 4))                                          # papyrus: umbels on triangular stems
        for i in range(8):
            x, b, H_ = 32 + r.normal(0, 6), r.normal(0, 11), r.uniform(70, 112); v = .42 + .06 * i; tx, ty = x + b, 126 - H_; line(cv, x, 127, tx, ty, g(v * .8, 0, -.2), g(v * 1.2, .02, -.25)); line(cv, x + 1, 127, tx + 1, ty, g(v * .55, 0, -.2), g(v * .8, .02, -.25))
            for q in range(26): a = np.radians(r.uniform(-172, -8)); l = r.uniform(8, 15); line(cv, tx, ty, tx + np.cos(a) * l, ty + np.sin(a) * l * .8 + abs(np.cos(a)) * 4, g(v * 1.0, 0, -.2), g(min(v * 1.6, 1), .08, -.25))
        put("papyrus", k, cv); cv = np.zeros((C, C, 4))                                           # small flowers
        for i in range(24): x, y = 32 + r.normal(0, 12), 60 - r.uniform(2, 24); line(cv, x, y, 32 + (x - 32) * .5, 63, g(.42, 0, -.2)); blob(cv, x, y, 1.0, ((.96, .90, .78), (.92, .42, .40), (.98, .74, .30))[k] if i % 3 else g(.5, 0, -.2))
        put("flower", k, cv); cv = np.zeros((C, C, 4)); cs = [(32 + np.cos(q * .698 + r.uniform(-.3, .3)) * w_, 33 + np.sin(q * .698 + r.uniform(-.3, .3)) * w_ * .88) for q in range(9) for w_ in [r.uniform(14, 20)]] + [(32, 33), (28, 28), (37, 37)]; pts = []      # shrub, some of it in bloom
        for _ in range(340): u_ = cs[r.integers(0, 12)]; a_, d_ = r.uniform(0, 6.28), r.uniform(6.5, 9.5) * r.random() ** .5; pts.append((u_[0] + np.cos(a_) * d_, u_[1] + np.sin(a_) * d_ * .85))
        pts.sort(key=lambda q: -q[1] + r.uniform(-9, 9))
        for i, (x, y) in enumerate(pts):
            v = (.32 + .42 * i / 340) * r.uniform(.8, 1.2) + .12 * (32 - y) / 32; b = r.uniform(0, 6.28); dx, dy = np.cos(b) * 2.6, np.sin(b) * 1.9; line(cv, x - dx, y - dy, x + dx, y + dy, g(v, .02, -.18)); line(cv, x - dx * .5, y - dy * .5 - 1, x + dx * .6, y + dy * .6 - 1, g(min(v * 1.28, 1), .03, -.16))
            if k == 1 and i > 200 and i % 9 == 0: blob(cv, x, y, 1.0, (.95, .40, .46)); blob(cv, x, y, 0, (1, .8, .5))
        put("shrub", k, cv); cv = np.zeros((C, C, 4))                                              # water lily: flower, leaf, leaf
        if k == 0:
            for ringr, col, m in ((24, (.90, .52, .62), 11), (17, (.97, .72, .76), 9), (10, (1, .90, .86), 7)):
                for q in range(m): a = q * 2 * np.pi / m + ringr; [blob(cv, 32 + np.cos(a) * ringr * t, 32 + np.sin(a) * ringr * t, 4.2 * np.sin(np.pi * min(.25 + .75 * t, .97)) + .4, np.array(col) * (.80 + .22 * t)) for t in np.linspace(.3, 1, 7)]
            blob(cv, 32, 32, 4, (.98, .78, .28))
        else:
            for y in range(64):
                for x in range(64):
                    dx, dy = x - 31.5, y - 31.5; q, a = np.hypot(dx, dy), np.degrees(np.arctan2(dy, dx))
                    if q < 29 and abs(a - 40) > 13: v = .46 + .10 * np.cos(np.radians(a * 11)) + .10 * (q > 26) + r.uniform(-.03, .03); cv[y, x] = [*g(v, -.12, -.10), 1]
        put("lotus", k, cv); cv = np.zeros((C, C, 4))                                              # dry straw and thorn
        for i in range(30): x = 32 + r.normal(0, 9); a = np.radians(r.normal(-90, 42)); l = r.uniform(12, 34); v = r.uniform(.5, .95); line(cv, x, 62, x + np.cos(a) * l, 62 + np.sin(a) * l, (v * .72, v * .56, v * .34), (v, v * .84, v * .56))
        put("straw", k, cv)
    for k in range(5):                                                                           # grass, reeds
        cv = np.zeros((C, C, 4)); n = 30 if k < 3 else 16
        for i in range(n): x = 32 + r.normal(0, 7); H_ = r.uniform(18, 56 if k != 2 else 34); b = r.normal(0, 14); v = .34 + .52 * i / n; q = [(x + b * t ** 2, 62 - H_ * t, t) for t in np.linspace(0, 1, 9)]; [line(cv, q[j][0], q[j][1], q[j + 1][0], q[j + 1][1], g(min(v * (.5 + .62 * q[j][2]), 1), .05, -.25)) for j in range(8)]
        put("grass", k, cv); cv = np.zeros((2 * C, C, 4))
        for i in range(24):
            x = 32 + r.normal(0, 7); H_ = r.uniform(62, 118); b = r.normal(0, 13); v = .34 + .5 * i / 24; px, py = x, 126
            for t in np.linspace(0, 1, 14)[1:]: qx, qy = x + b * t ** 2.2, 126 - H_ * t; line(cv, px, py, qx, qy, g(v * (.55 + .6 * t), .04, -.2)); px, py = qx, qy
            if i % 3 == 0: [line(cv, px + r.uniform(-1, 1), py + q, px + r.uniform(-3, 3) + b * .1, py + q + 3, (.80 + .1 * r.random(), .66, .44)) for q in range(12)]
            for _ in range(3): t = r.uniform(.25, .75); ax, ay = x + b * t ** 2.2, 126 - H_ * t; s = r.choice([-1, 1]); line(cv, ax, ay, ax + s * r.uniform(7, 13), ay - r.uniform(4, 14), g(v * .9, .04, -.2), g(min(v * 1.3, 1), .04, -.2))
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
    im = sheet()[0]; bg = np.array([210, 180, 130]); a = im[..., 3:] / 255.0; Image.fromarray((im[..., :3] * a + bg * (1 - a)).astype("u1")).resize((1024, 1024), 0).save(sys.argv[1])
