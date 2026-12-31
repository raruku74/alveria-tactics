"""What grows in the old forest: trees whose stems are braided from many strands, crowns of cushions with a skin of leaves all round (no flat cards
in the middle of a crown any more), white moon trees, ferns, reeds, water lilies, moss that hangs from the boughs, and the forest behind.
Foliage is cut from one sheet of small pixel drawings. The light sees round cushions: every leaf carries the normal of its cushion and of the crown."""
import numpy as np
from kit import *

WHITE_ = np.array([.60, .60, .60])                                            # with this tint a drawing shows its own colours
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
VIEW = unit(BACK * .88 + UP * .47)                                            # from a thing to the camera
CELL, SHEET = 64, 1024                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(linden=(0, 0, 1, 1, 6), moon=(6, 0, 1, 1, 4), bush=(10, 0, 1, 1, 3), ivy=(13, 0, 1, 1, 3), grass=(0, 1, 1, 1, 5), tall=(5, 1, 1, 1, 3), flower=(8, 1, 1, 1, 5), fern=(13, 1, 1, 1, 3), reed=(0, 2, 1, 2, 5), drop=(5, 2, 1, 2, 4), far=(9, 2, 2, 2, 3), mass=(0, 4, 2, 2, 4), lotus=(8, 4, 1, 1, 4), pad=(8, 5, 1, 1, 4), moonmass=(0, 6, 2, 2, 2), wood=(4, 6, 4, 3, 2))
BARK, MOSSY, MOONBARK = rgb("#5d4c3a"), rgb("#5a7a34"), rgb("#d9d8ca")
r_ = np.random.default_rng(4)


def cell(name, k):
    x, y, w, h, n = ART[name]; k = np.asarray(k) % n; e = .15 / SHEET; u = (x + k * w) * CELL / SHEET; v = np.full(np.shape(k), y * CELL / SHEET); return np.stack([u + e, v + e, u + w * CELL / SHEET - e, v + h * CELL / SHEET - e], -1)


def cone(c, prof, n=9, turn=0.0):
    """A plain body of rings: prof = (height, radius) from below, closed at the top."""
    a = np.arange(n) * 2 * np.pi / n + turn; c = np.asarray(c, float); V = np.concatenate([np.stack([r * np.sin(a), 0 * a + y, r * np.cos(a)], 1) for y, r in prof] + [[[0, prof[-1][0] + .02, 0]]]) + c; F = []
    for i in range(len(prof) - 1):
        for j in range(n): k = (j + 1) % n; F += [[i * n + j, i * n + k, i * n + n + k], [i * n + j, i * n + n + k, i * n + n + j]]
    m = (len(prof) - 1) * n; return V, np.array(F + [[m + j, m + (j + 1) % n, len(V) - 1] for j in range(n)])


# --- wood -----------------------------------------------------------------------------------------------------------------------------------
def gnarl(M, pts, rad, seg=12, seed=0, ridge=.15, twist=1.1, moss=.5, tint=BARK, g="world", squash=1.0, folds=None):
    """Old wood along a line of points: folds that run round it, hollows between them, moss where rain lies and light is thin."""
    r = np.random.default_rng(seed + 500); P = np.asarray(pts, float); n = len(P); rad = np.broadcast_to(np.asarray(rad, float), (n,)); d = unit(np.gradient(P, axis=0)); ref = np.array([.31, .05, .95]) if np.abs(d[:, 1]).mean() > .7 else UP; s = unit(np.cross(d, ref)); u = np.cross(s, d); run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); a = np.linspace(0, 2 * np.pi, seg + 1); m = folds or max(3, seg // 3); o = r.uniform(0, 9, 3)
    ring = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None] * squash; q = np.stack([np.cos(a)[None] * 1.3 + run[:, None] * .15 + o[0], run[:, None] * .75 + 0 * a[None] + o[1], np.sin(a)[None] * 1.3 + o[2] + 0 * run[:, None]], -1); f = np.abs(np.sin(a[None] * m / 2 + twist * run[:, None] / max(rad.mean(), .05) * .22 + 2.2 * (fbm(q, 2, 7) - .5))); b = fbm(q * 1.7, 2, 9) - .5; k = 1 + ridge * (f * 1.5 - .95) + ridge * .8 * b
    p = P[:, None] + ring * (rad[:, None] * k)[..., None]; du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0); du[:, 0] = du[:, -1] = p[:, 1] - p[:, -2]; nn = unit(np.cross(du, dv)); nn = nn * np.sign((nn * ring).sum(-1, keepdims=True) + 1e-9); mo = np.clip((fbm(p * 1.15, 3, 71) - .60 + moss * .30 + .34 * np.clip(nn[..., 1], -.3, 1)) * 5, 0, 1)[..., None] * (moss > 0); t = np.asarray(tint, float) * (.80 + .24 * f + .62 * b)[..., None] * (1 + (fbm(p * .7 + 9, 2, 75) - .5)[..., None] * [.30, .10, -.20]); t = t * (1 - mo * .88) + MOSSY * (.66 + .7 * fbm(p * 3.1, 2, 73))[..., None] * mo * .88
    uv = np.stack(np.broadcast_arrays(a[None] * max(rad.mean(), .03), run[:, None]), -1); i = np.arange(n - 1)[:, None] * (seg + 1); j = np.arange(seg)[None]; F = np.concatenate([np.stack([i + j, i + j + 1, i + j + 2 + seg], -1).reshape(-1, 3), np.stack([i + j, i + j + 2 + seg, i + j + 1 + seg], -1).reshape(-1, 3)]); M.add("bark", p.reshape(-1, 3), nn.reshape(-1, 3), uv.reshape(-1, 2), F, np.clip(t, .02, 1).reshape(-1, 3), 0.0, g, shadow=False); return P


def body_line(M, pts, rad, g="shade", n=5):
    """What a limb does to the sun, and to whoever stands behind it."""
    P, rad = np.asarray(pts, float), np.broadcast_to(np.asarray(rad, float), (len(pts),)); d = unit(np.gradient(P, axis=0)); s = unit(np.cross(d, UP + [.01, 0, .02])); u = np.cross(s, d); a = np.arange(n) * 2 * np.pi / n; V = (P[:, None] + (np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None]) * rad[:, None, None] * .96).reshape(-1, 3); F = [[i * n + j, i * n + (j + 1) % n, i * n + n + (j + 1) % n] for i in range(len(P) - 1) for j in range(n)] + [[i * n + j, i * n + n + (j + 1) % n, i * n + n + j] for i in range(len(P) - 1) for j in range(n)]; M.cast(V, F, g)


def root(M, c, a, L, r0, seed=0, ground=None, g="world", lift=.5, seg=8, n=8, moss=.6, tint=BARK, bend=.5):
    """A root that leaves the stem at angle a, runs over the ground and dives into it."""
    r = np.random.default_rng(seed + 800); t = np.linspace(0, 1, n); c = np.asarray(c, float); w = a + bend * np.sin(t * 3.4 + r.uniform(0, 6)) * t * r.choice([-1, 1]); x, z = c[0] + np.cos(w) * L * t, c[2] + np.sin(w) * L * t; y0 = np.full(n, c[1]) if ground is None else np.array([ground(p, q) for p, q in zip(x, z)]); rr = r0 * np.interp(t, [0, .2, .6, 1], [1.0, .70, .40, .10]); y = np.maximum(y0, c[1] - .5 if ground is None else y0) + rr * np.interp(t, [0, .5, .85, 1], [.7, .45, .1, -1.2]) + lift * r0 * 2.4 * (1 - t) ** 2.6 + .10 * r0 * np.sin(t * 9 + seed); P = np.stack([x, y, z], 1); gnarl(M, P, rr, seg, seed, .13, .6, moss, tint, g); return P, rr


# --- foliage --------------------------------------------------------------------------------------------------------------------------------
def lump(M, c, size, r, tint=WHITE_, name="mass", g="leaf", heart=None, sub=2, round_=False, low=.42, sway=.16, rough=.26, density=84.0, lum=1.0):
    """The skin of one cushion: a lumpy ball drawn over with leaves. Only what the fixed camera can see is kept, unless round_."""
    v, f = ICO[sub]; c, size = np.asarray(c, float), np.asarray(size, float); o = r.uniform(0, 99, 3); k = 1 + rough * 2 * (fbm(v * 1.6 + o, 2) - .5) + rough * .7 * (fbm(v * 4.1 + o, 1) - .5); p = v * k[:, None] * size / 2; nn = unit(v / size * size.mean() + UP * .22 + (unit(p + c - heart) * .8 if heart is not None else 0)); a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = unit(np.cross(b - a, e - a)); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True)); face = np.arange(len(f)) % 20
    keep = np.ones(len(f), bool) if round_ or M.at is not None and round_ is None else (fn @ VIEW > -.22) | (fn @ BACK > .05); base = ICO[0][1]; V, N_, UV, T, F, m = [], [], [], [], [], 0; x_, y_, w_, h_, n_ = ART[name]; px = w_ * CELL
    for q in range(20):
        i = np.nonzero((face == q) & keep)[0]
        if not len(i): continue
        used, inv = np.unique(f[i], return_inverse=True); pt = p[used]; no = unit(v[ICO[0][1][q]].sum(0)); ax = unit(np.cross(UP if abs(no[1]) < .9 else [1.0, 0, 0], no)); ay = np.cross(no, ax); th = r.uniform(-.5, .5); ax, ay = ax * np.cos(th) + ay * np.sin(th), ay * np.cos(th) - ax * np.sin(th); full = p[f[face == q]].reshape(-1, 3); U0 = np.stack([full @ ax, -(full @ ay)], 1); lo, hi = U0.min(0), U0.max(0); dn = min(density, (px - 3) / max((hi - lo).max(), .05)); q0 = np.stack([pt @ ax, -(pt @ ay)], 1); free = px - 2 - (hi - lo) * dn; uv = (q0 - lo) * dn + 1 + r.random(2) * np.maximum(free, 0); kk = r.integers(0, n_); uv = (uv + [(x_ + kk * w_) * CELL, y_ * CELL]) / SHEET
        lu = (low + (1.10 - low) * np.clip(.50 + .52 * v[used, 1], 0, 1)) * np.clip(1 + 1.5 * (k[used] - 1), .55, 1.35) * lum; V.append(pt + c); N_.append(nn[used]); UV.append(uv); T.append(np.asarray(tint, float) * lu[:, None]); F.append(inv.reshape(-1, 3) + m); m += len(used)
    V = np.concatenate(V); M.add("bark", V, np.concatenate(N_), np.concatenate(UV), np.concatenate(F), np.concatenate(T), sway * np.clip((V[:, 1] - c[1]) / size[1] + .6, 0, 1), g, raw=True)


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


def cushion(M, c, size, r, heart=None, near=True, kind="green", tint=None, round_=False, cards=12, lum=1.0, body_=True):
    """One round mass of leaves: skin, sprays along its outline, its shadow, its share in the light."""
    t = WHITE_ * (1 if tint is None else np.asarray(tint, float)); m, a = ("mass", "linden") if kind == "green" else ("moonmass", "moon"); g = "leaf" if near else "farleaf"; size = np.asarray(size, float); s = float(np.clip(size[0] * .37, .32, .70)); lump(M, c, size, r, t * (1 + r.normal(0, .035) * np.array([1, .2, -.8])), m, g, heart, 2 if near and size[0] > 1.55 else 1, round_, lum=lum, density=84 if near else 60)
    if cards: tuft(M, c, size, a, t, cards, (s * .85, s * 1.35), g, r=r, heart=heart, rim=not round_, open_=None, sway=.22, lum=lum)
    M.ghost(c, size * .92, .30); (body(M, c, size, near) if body_ else None)


def bough(M, a, b, r0, r1, seed=0, g="world", seg=8, n=7, tint=BARK, moss=.45, sag=.10, wild_=.05):
    """A limb from a to b that rises, bends and thins out. Returns its points."""
    r = np.random.default_rng(seed); a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, n); L = np.linalg.norm(b - a); side = unit(np.cross(b - a, UP) + 1e-6); P = a + (b - a) * t[:, None] + np.outer(np.sin(np.pi * t) * -sag * L, UP) + np.outer(np.sin(t * 6 + seed) * wild_ * L * np.sin(np.pi * t), side); rr = r0 + (r1 - r0) * t ** .8; gnarl(M, P, rr, seg, seed, .10, .8, moss, tint, g); return P, rr


def cluster(M, c, w, r, heart, near=True, kind="green", tint=None, round_=False, n=4, flat_=.60, cards=12, lum=1.0, body_=True):
    """The end of a bough: a cushion with smaller ones leaning on it, wider than high."""
    c = np.asarray(c, float); cushion(M, c, np.array([w, w * flat_, w]) * 1.0, r, heart, near, kind, tint, round_, cards, lum, body_); a0 = r.uniform(0, 6.28)
    for i in range(n - 1): a = a0 + i * 6.283 / max(n - 1, 1) + r.uniform(-.3, .3); s = w * r.uniform(.56, .76); cushion(M, c + np.array([np.cos(a) * w * .46, r.uniform(-.20, .16) * w, np.sin(a) * w * .46]), np.array([s, s * (flat_ + .08), s]), r, heart, near, kind, tint, round_, cards * 2 // 3, lum, body_)


def beards(M, P, n, r, s=(.5, 1.1), g="leaf", tint=1.0):
    """Moss and vines that hang from a limb."""
    k = r.uniform(.25, .95, n) * (len(P) - 1); i = np.minimum(k.astype(int), len(P) - 2); p = P[i] + (P[i + 1] - P[i]) * (k - i)[:, None]; h = r.uniform(*s, n); c = p - UP * (h * .5)[:, None]; ya = np.radians(r.uniform(-35, 35, n)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; M.cards(c, np.repeat(unit(BACK + UP * .4)[None], n, 0), R0, np.repeat(UP[None], n, 0), np.stack([h * .5, h], 1), cell("drop", r.integers(0, 4, n)), WHITE_ * tint * r.uniform(.85, 1.1, (n, 1)), .30, g)


# --- trees ----------------------------------------------------------------------------------------------------------------------------------
HUES = np.array([[1, 1, 1], [1.16, 1.06, .84], [.86, 1.0, 1.12], [1.06, 1.10, .92], [.92, .96, .92], [1.24, 1.10, .74]])      # no two trees have the same green


def ancient(M, c, h=11.0, seed=0, girth=1.0, near=True, ground=None, roots=9, tag="", spread=1.0, first=.44, bodies=True, tiers=((.62, 6), (.80, 5), (.96, 3)), tint=None, gold=0.0, strands=5, round_=False, only=None, reach=1.0, lum=1.0, skip=None):
    """古代樹: strands grown together into one stem, roots like walls, boughs that carry clouds of leaves one above the other. first = where the crown
    begins (share of h). skip(x, z) True: no bough there, so that a place under the tree stays open to the eye."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); w = "world" if near else "town"; sg = "shade" if near else "shadefar"; R0 = h * .066 * girth; f0 = h * first; tint = HUES[seed % 6] if tint is None else tint; was = M.tag; M.tag = tag or M.tag; n = 11 if near else 5; t = np.linspace(0, 1, n); lean = np.array([r.uniform(-.5, .5), 0, r.uniform(-.5, .5)]) * h * .05
    prof = np.interp(t, [0, .06, .16, .5, 1], [1.75, 1.35, 1.08, .86, .66]); mid = c + np.outer(t * f0 * 1.25 - .15, UP) + np.outer(t ** 1.5, lean); top = mid[-1]
    gnarl(M, mid, R0 * prof * .92, 14 if near else 7, seed, .22 if near else .12, 1.3, .52, g=w, folds=7)
    for q in range(strands if near else 0):                                                    # the strands wind round it and stand out as folds
        a = q * 6.283 / strands + r.uniform(-.3, .3); wind = r.uniform(.9, 1.7) * (1 if seed % 2 else -1); b = a + wind * t; e = R0 * prof * np.interp(t, [0, .3, 1], [.78, .62, .55]); gnarl(M, mid + np.stack([np.cos(b) * e, 0 * t, np.sin(b) * e], 1), R0 * np.interp(t, [0, .3, 1], [.60, .44, .34]) * r.uniform(.85, 1.15), 9, seed * 9 + q, .16, 1.4, .55, g=w)
    for q in range(roots if near else 0):
        a = q * 6.283 / roots + r.uniform(-.22, .22); L = R0 * r.uniform(3.0, 5.4) * spread
        if skip is not None and skip(c[0] + np.cos(a) * L * .7, c[2] + np.sin(a) * L * .7): continue
        P, rr = root(M, c, a, L, R0 * r.uniform(.42, .62), seed * 31 + q, ground, w, 1.1, 9, 9)
        if bodies: body_line(M, P[:6], rr[:6], sg, 4)
    if bodies: V, F = cone(c - UP * .1, [(0, R0 * 1.5), (f0 * .2, R0 * 1.0), (f0 * 1.25, R0 * .66)], 7); M.cast(V + np.outer(np.clip((V[:, 1] - c[1]) / f0, 0, 1.2) ** 1.5, lean), F, sg)
    M.tag = was; heart = c + UP * h * .70; k = 0
    for f, m in tiers if only is None else tiers[:only]:                                        # boughs, tier over tier
        a0 = r.uniform(0, 6.28)
        for q in range(m):
            a = a0 + q * 6.283 / m + r.uniform(-.25, .25); e = h * .36 * reach * np.interp(f, [.5, .7, 1], [1.05, .92, .34]) * r.uniform(.85, 1.12); p = c + lean + np.array([np.cos(a) * e, h * f + r.uniform(-.03, .03) * h, np.sin(a) * e]); k += 1
            if skip is not None and skip(p[0], p[2]): continue
            wide = h * (.245 if near else .36) * r.uniform(.88, 1.14) * np.interp(f, [.5, 1], [1.05, .95]); tn = np.ones(3) if tint is None else np.asarray(tint, float); tn = tn * (1 + gold * r.uniform(0, 1) * f * np.array([.75, .35, -.10])); P, rr = bough(M, mid[-1 - (k % 3) if near else -1], p - UP * wide * .16, R0 * (.40 if near else .3), R0 * .08, seed * 17 + k, w, 8 if near else 4, 7 if near else 3); (body_line(M, P, rr, sg, 3) if bodies and near else None); cluster(M, p, wide, r, heart, near, "green", tn, round_, 3 if near else 1, .62, 12 if near else 7, lum)
            if near: beards(M, P, 3, r, (.06 * h, .11 * h))
    cluster(M, c + lean * 1.4 + UP * h * .97, h * .26, r, heart, near, "green", tint, round_, 4 if near else 1, .66, 12 if near else 7, lum * 1.05); return top


def maple(M, c, h=5.0, seed=0, near=True, ground=None, round_=False, tint=None, lean=(0, 0), wide=1.0, moss=.75, low=.30):
    """苔むした楓: a crooked stem that forks low, wrapped in moss, cushions of leaves lying loosely over each other."""
    r = np.random.default_rng(seed + 300); c = np.asarray(c, float); w, sg = ("world", "shade") if near else ("town", "shadefar"); R0 = h * .052; f0 = h * low; tint = HUES[(seed + 1) % 6] if tint is None else tint; ln = np.array([lean[0], 0, lean[1]]) * h; t = np.linspace(0, 1, 7 if near else 4); P = c + np.outer(t * f0 - .1, UP) + np.outer(t ** 1.4, ln * .4) + np.outer(np.sin(t * 4 + seed) * .16 * R0 * 6 * t, RIGHT); gnarl(M, P, R0 * np.interp(t, [0, .15, .5, 1], [1.7, 1.15, .9, .85]), 10 if near else 5, seed, .16, 1.5, moss, g=w)
    if near: [root(M, c, q * 6.283 / 6 + r.uniform(-.3, .3), R0 * r.uniform(3.4, 6), R0 * .5, seed * 7 + q, ground, w, .8, 6, 6, moss) for q in range(6)]
    M.cast(*cone(c - UP * .1, [(0, R0 * 1.3), (f0, R0 * .85)], 5), sg); heart = c + ln * .8 + UP * h * .55; m = 6 if near else 4
    for q in range(m):
        a = q * 6.283 / m + r.uniform(-.3, .3); e = h * .30 * wide * r.uniform(.8, 1.15); p = c + ln * .9 + np.array([np.cos(a) * e, h * r.uniform(.56, .80), np.sin(a) * e]); bough(M, P[-1], p - UP * h * .05, R0 * .55, R0 * .10, seed * 5 + q, w, 6 if near else 4, 5 if near else 3, moss=moss); cluster(M, p, h * (.27 if near else .36) * wide ** .5 * r.uniform(.9, 1.1), r, heart, near, "green", tint, round_, 3 if near else 1, .64, 10 if near else 6)
    cluster(M, c + ln + UP * h * .90, h * .30 * wide ** .5, r, heart, near, "green", tint, round_, 4 if near else 2, .64, 10 if near else 6); return heart


def moontree(M, c, h=4.6, seed=0, near=True, stems=2, round_=False, ground=None, tint=None, low=.40):
    """白月樹: slender white stems, a light crown of pale leaves that keeps some of the moon."""
    r = np.random.default_rng(seed + 400); c = np.asarray(c, float); w, sg = ("world", "shade") if near else ("town", "shadefar"); heart = c + UP * h * .68
    for q in range(stems):
        a = q * 6.283 / stems + seed; ln = np.array([np.cos(a), 0, np.sin(a)]) * h * (.10 if stems > 1 else .02); o = np.array([np.cos(a), 0, np.sin(a)]) * (.09 if stems > 1 else 0); t = np.linspace(0, 1, 8 if near else 4); hh = h * r.uniform(.86, 1.0); P = c + o + np.outer(t * hh * .84 - .08, UP) + np.outer(t ** 1.6, ln) + np.outer(np.sin(t * 5 + seed + q) * .03 * h * t, RIGHT); R0 = h * .021; k = np.interp(t, [0, .1, 1], [1.5, 1.05, .35]); s0 = seed * 3 + q; gnarl(M, P, R0 * k, 9 if near else 5, s0, .07, .4, .16, MOONBARK, w); M.cast(*cone(P[0], [(0, R0 * 1.4), (hh * .8, R0 * .5)], 4), sg)
        if near:                                                                              # dark eyes and rings where boughs have been
            for y in np.arange(.25, hh * .7, .34): i = np.clip(y / (hh * .84) * 7, 0, 6.99); j = int(i); p = P[j] + (P[j + 1] - P[j]) * (i - j); f = tangent_at(p, R0 * np.interp(i / 7, [0, .1, 1], [1.5, 1.05, .35])); M.plate("bark", f, np.array([(-.045, 0), (0, -.012), (.045, 0), (0, .014)]) * h / 4.6, 0, rgb("#5b574b"), .006, g=w, shadow=False)
        for m in range(4 if near else 2): b = P[-1] * .5 + P[len(P) // 2] * .5 if m % 2 else P[-1]; a2 = m * 1.6 + seed + q; e = h * r.uniform(.13, .20); p = np.array([b[0] + np.cos(a2) * e, c[1] + h * np.interp(m, [0, 3], [.62, .86]) + r.uniform(-.03, .03) * h, b[2] + np.sin(a2) * e]); bough(M, P[-3 if near else -2], p, R0 * .6, R0 * .2, seed * 5 + m + q * 9, w, 5, 4, MOONBARK, 0) if near else None; cluster(M, p, h * .20 * r.uniform(.9, 1.15), r, heart, near, "moon", tint, round_, 2 if near else 1, .70, 9 if near else 5)
        cluster(M, P[-1] + UP * h * .06, h * .25, r, heart, near, "moon", tint, round_, 3 if near else 1, .72, 10 if near else 5)


def tangent_at(p, r): return Frame(np.asarray(p, float) + BACK * r * 1.02, RIGHT)


# --- low things ----------------------------------------------------------------------------------------------------------------------------
def shrub(M, c, s=.8, seed=0, g="leaf", col=None, round_=False, kind="green", n=3): r = np.random.default_rng(seed + 60); c = np.asarray(c, float); cluster(M, c + UP * s * .30, s * .92, r, c, g == "leaf", kind, col, round_, n, .72, 9, .86)


def ivy(M, fr, pts, seed=0, s=(.20, .34), g="leaf"):
    """Ivy on a wall: small cards that lie on it. pts = (s, y) in the frame."""
    r = np.random.default_rng(seed + 70); P = np.asarray(pts, float); n = len(P); p = fr(P[:, 0], P[:, 1], r.uniform(.03, .10, n)); ro = r.uniform(0, 6.28, n); rt = np.cos(ro)[:, None] * fr.r + np.sin(ro)[:, None] * UP; ut = -np.sin(ro)[:, None] * fr.r + np.cos(ro)[:, None] * UP; z = r.uniform(*s, n); M.cards(p, unit(fr.out + UP * .3 + r.normal(0, .25, (n, 3))), rt, ut, np.stack([z, z], 1), cell("ivy", r.integers(0, 3, n)), WHITE_ * r.uniform(.78, 1.12, (n, 1)), .04, g)


def blades(M, c, s=.4, name="grass", col=WHITE_, g="sprig", n=2, sway=.6, k=None, aspect=1.0):
    """Grass, ferns, reeds, flowers: cards that stand with their foot at c."""
    r = r_; c = np.asarray(c, float); k = r.integers(0, 9, n) if k is None else np.full(n, k); ya = np.radians(r.uniform(-30, 30, n) + np.arange(n) * 55 * (n > 1)); R0 = RIGHT * np.cos(ya)[:, None] + BACK * np.sin(ya)[:, None]; sz = s * r.uniform(.85, 1.15, n); U = unit(UP + np.cross(R0, UP) * r.uniform(-.05, .25, (n, 1))); p = c + U * (sz * aspect * .47)[:, None] + BACK * (np.arange(n) * .02)[:, None]; cl = cell(name, k); cl = np.where(r.random((n, 1)) < .5, cl, cl[:, [2, 1, 0, 3]])
    M.cards(p, np.repeat(unit(UP + BACK * .25)[None], n, 0), R0, U, np.stack([sz, sz * aspect], 1), cl, np.asarray(col) * r.uniform(.84, 1.14, (n, 1)) * (1 + r.uniform(-.04, .04, (n, 3))), sway, g)


def reeds(M, pts, s=(.75, 1.15), seed=0, col=WHITE_, g="leaf"):
    """葦: one block of reeds, tall in the middle."""
    r = np.random.default_rng(seed + 90); P = np.asarray(pts, float); o = np.argsort(P @ BACK); [blades(M, P[i], r.uniform(*s) * .5, "reed", col, g, 1, .75, int(r.integers(0, 5)), 2.0) for i in o]


def lilies(M, pts, y, seed=0, bloom=.3, s=(.42, .72), g="leaf"):
    """睡蓮: pads that lie on the water, here and there a flower."""
    r = np.random.default_rng(seed + 95); P = np.asarray(pts, float); n = len(P)
    if not n: return
    a = r.uniform(0, 6.28, n); rt = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); ut = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1); z = r.uniform(*s, n); p = np.stack([P[:, 0], y + .008 + r.uniform(0, .010, n), P[:, 1]], 1); M.cards(p, np.repeat(UP[None], n, 0), rt, ut, np.stack([z, z], 1), cell("pad", r.integers(0, 4, n)), WHITE_ * r.uniform(.85, 1.15, (n, 1)), 0.0, g)
    for i in np.nonzero(r.random(n) < bloom)[0]: q = r.uniform(.24, .34); M.cards((p[i] + UP * (q * .24) + RIGHT * r.uniform(-.12, .12))[None], unit(UP + BACK)[None], RIGHT[None], unit(UP * .9 + BACK * -.35)[None], np.array([[q, q]]), cell("lotus", r.integers(0, 4, 1)), WHITE_ * 1.12, 0.0, g)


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
    def green(v, h=0.0): lo, hi = np.array([.075, .185, .115]), np.array([.500, .665, .330]); c = lo + (hi - lo) * np.clip(v, 0, 1.2); return c * (1 + h * np.array([1.0, .1, -.9]))
    for k in range(6):                                                                         # linden: a spray of heart-shaped leaves, small pale blossoms here and there
        cv = np.zeros((C, C, 4)); cs = [(32 + np.cos(q * .785 + r.uniform(-.3, .3)) * w_, 32 + np.sin(q * .785 + r.uniform(-.3, .3)) * w_ * .92) for q in range(8) for w_ in [r.uniform(12, 19)]] + [(32, 32), (27, 36), (38, 29)]; pts = []
        for i in range(92): u_ = cs[r.integers(0, len(cs))]; a_, d_ = r.uniform(0, 6.28), r.uniform(4, 9.5) * r.random() ** .5; pts.append((u_[0] + np.cos(a_) * d_, u_[1] + np.sin(a_) * d_))
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): t = i / 92; leaf(cv, x, y, r.uniform(3.6, 5.6), r.normal(1.2, .9), (.10 + .62 * t) * r.uniform(.8, 1.2) + .14 * (32 - y) / 32, r.normal(0, .06))
        for _ in range(5 if k % 2 else 0): x, y = r.uniform(14, 50), r.uniform(14, 46); blob(cv, x, y, .8, (.70, .74, .40)) if cv[int(y), int(x), 3] else None
        put("linden", k, cv)
    for k in range(4):                                                                         # a wall of leaves without a gap: the skin of a whole cushion
        cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = green(.02); cv[..., 3] = 1; m = 1500; pts = r.uniform(-4, 2 * C + 4, (m, 2)); q = np.linspace(0, 1, m); soft = np.kron(r.uniform(-.10, .10, (8, 8)), np.ones((16, 16)))
        for i, (x, y) in enumerate(pts): u = soft[int(np.clip(y, 0, 127)), int(np.clip(x, 0, 127))]; leaf(cv, x, y, r.uniform(2.9, 4.7), r.normal(1.2, .95), (.03 + .56 * q[i] ** .8 + u) * r.uniform(.78, 1.22), r.normal(0, .07))
        put("mass", k, cv)
    pale = lambda v, h=0.0: (np.array([.37, .49, .41]) + (np.array([.80, .87, .69]) - np.array([.37, .49, .41])) * np.clip(v, 0, 1.15)) * (1 + h * np.array([1.0, .1, -.9])); deep, green = green, pale
    for k in range(2):                                                                         # the same of the white moon tree
        cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = pale(.04); cv[..., 3] = 1; m = 1700; pts = r.uniform(-4, 2 * C + 4, (m, 2)); q = np.linspace(0, 1, m)
        for i, (x, y) in enumerate(pts): leaf(cv, x, y, r.uniform(2.4, 3.8), r.normal(1.4, 1.0), (.05 + .72 * q[i] ** .8) * r.uniform(.78, 1.2), r.normal(0, .06), False)
        put("moonmass", k, cv)
    for k in range(4):
        cv = np.zeros((C, C, 4)); pts = [(32 + r.normal(0, 11.5), 32 + r.normal(0, 11.5)) for _ in range(120)]
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): leaf(cv, x, y, r.uniform(2.6, 4.0), r.normal(1.4, 1.0), (.12 + .72 * i / 120) * r.uniform(.8, 1.2), r.normal(0, .06), False)
        put("moon", k, cv)
    green = deep
    for k in range(4):                                                                         # what hangs from old boughs: beards of moss, thin vines
        cv = np.zeros((2 * C, C, 4))
        for i in range(17 if k % 2 else 26):
            x = 32 + r.normal(0, 11); H_ = r.uniform(40, 120) * (1 - abs(x - 32) / 60); px, py = x, 0; v = r.uniform(.18, .62); sw = r.uniform(0, 6)
            for t in np.linspace(0, 1, 16)[1:]: qx, qy = x + 2.2 * np.sin(t * 5 + sw), H_ * t; line(cv, px, py, qx, qy, green(v * (1.1 - .5 * t), -.10)); px, py = qx, qy
            if k % 2:
                for t in np.arange(.08, 1, .07): leaf(cv, x + 2.2 * np.sin(t * 5 + sw) + r.choice([-2.4, 2.4]), H_ * t, r.uniform(2.0, 3.2), r.uniform(.6, 2.4), v * r.uniform(.9, 1.4), r.normal(0, .05), False)
        put("drop", k, cv)
    for k in range(3):                                                                         # ferns: fronds that bend out from one foot
        cv = np.zeros((C, C, 4)); fr = [(a_, r.uniform(25, 37)) for a_ in np.linspace(-1.25, 1.25, 11 - k)]; r.shuffle(fr)
        for i, (a_, l) in enumerate(fr):
            v = .16 + .46 * i / len(fr); P = [(32 + np.sin(a_ * (.55 + .75 * t)) * l * t * 1.08, 61 - np.cos(a_ * (.55 + .75 * t)) * l * t * 1.35 + 11 * t ** 3 * abs(a_)) for t in np.linspace(0, 1, 15)]
            for j in range(1, 15):
                (x0, y0), (x1, y1) = P[j - 1], P[j]; t = j / 14; line(cv, x0, y0, x1, y1, green(v * .7)); d = np.array([x1 - x0, y1 - y0]); d /= np.linalg.norm(d) + 1e-6; w_ = 8.5 * np.sin(np.pi * min(t * .86 + .16, 1)) + .6
                for s in (-1, 1): line(cv, x1, y1, x1 + (-d[1] * s * .88 + d[0] * .5) * w_, y1 + (d[0] * s * .88 + d[1] * .5) * w_, green(v * (1.0 if s < 0 else 1.35)), green(v * 1.5 + .06))
        put("fern", k, cv)
    for k in range(4):                                                                         # lily pads as seen from above, a slit in each; water lilies
        cv = np.zeros((C, C, 4)); Y, X = np.mgrid[0:C, 0:C] + .5
        for cx, cy, R_ in ([(31, 32, 27)], [(24, 25, 19), (46, 46, 14)], [(33, 34, 24), (55, 12, 8)], [(20, 40, 15), (44, 24, 17), (14, 14, 8)])[k]:
            a_ = np.arctan2(Y - cy, X - cx); d = np.hypot(X - cx, Y - cy); cut = r.uniform(-3, 3); g_ = np.abs((a_ - cut + np.pi) % (2 * np.pi) - np.pi); on = (d < R_ * (1 + .03 * np.sin(a_ * 7 + k))) & ~((g_ < .20) & (d > 3)); rib = np.abs(np.sin(a_ * 6.0)) < .16 + 1.4 / np.maximum(d, 2); v = .42 + .16 * (d / R_) + .12 * (rib & (d > 3)) - .22 * (d > R_ * .90) + r.uniform(-.03, .03, d.shape); q = deep(0) + (np.array([.44, .64, .36]) - deep(0))[None, None] * np.clip(v, 0, 1)[..., None] * 1.35; cv[on, :3] = q[on]; cv[on, 3] = 1
        put("pad", k, cv); cv = np.zeros((C, C, 4)); c0 = np.array([(.97, .96, .92), (.98, .90, .90), (.95, .97, .98), (.98, .95, .80)][k]); n = 9
        for ring_, (l, z, v) in enumerate(((25, .30, .74), (21, .62, .88), (15, .95, 1.0))):
            for i in range(n - ring_):
                a_ = -np.pi * (i + .5) / (n - ring_); ex, ey = 32 + np.cos(a_) * l, 47 + np.sin(a_) * l * z - 2 * ring_
                for t in np.linspace(0, 1, 22): x, y = 32 + (ex - 32) * t, 46 + (ey - 46) * t; blob(cv, x, y, 3.6 * np.sin(np.pi * min(t * .82 + .12, 1)) + .3, np.clip(c0 * v * (.84 + .2 * t) * (1 if i % 2 else .94), 0, 1))
        [blob(cv, 32 + q, 40 + abs(q) * .3, 1.4, (.95, .80, .36)) for q in (-4, -2, 0, 2, 4)]; put("lotus", k, cv)
    for k in range(2):                                                                         # the forest as a wall, far off in the haze: trunks below, crowns above
        cv = np.zeros((3 * C, 4 * C, 4)); base_ = [(x, r.uniform(60, 104)) for x in np.linspace(14, 242, 9) + r.uniform(-8, 8, 9)]
        for x, y in base_: [line(cv, x + q, 191, x + q * .6 + r.normal(0, 2), y, (.20, .19, .15) if q < 1 else (.29, .27, .21)) for q in range(-3, 4)]
        pts = []
        for x, y in base_:
            for _ in range(6): cx, cy, R_ = x + r.normal(0, 15), y + r.uniform(-34, 16), r.uniform(11, 21); [pts.append((cx + np.cos(a_) * d_, cy + np.sin(a_) * d_ * .8, .34 - .30 * np.sin(a_) * d_ / R_ - .1 * np.cos(a_) * d_ / R_)) for a_, d_ in zip(r.uniform(0, 6.28, int(R_ * 5)), R_ * r.random(int(R_ * 5)) ** .5)]
        for x, y, v in sorted(pts, key=lambda q: -q[1] + r.uniform(-22, 22)): leaf(cv, x, y, r.uniform(2.0, 3.6), r.uniform(0, 6.28), v * r.uniform(.75, 1.25), r.normal(0, .05), False)
        for _ in range(420): x = r.uniform(3, 253); leaf(cv, x, 190 - 17 * r.random() ** 1.6, r.uniform(2, 4), r.uniform(0, 6.28), r.uniform(.05, .40), 0, False)
        put("wood", k, cv)
    for k in range(3):
        cv = np.zeros((C, C, 4)); [line(cv, 32, 62, 32 + r.normal(0, 14), r.uniform(14, 40), (.30, .24, .16)) for _ in range(9)]; pts = [(32 + r.normal(0, 11), 30 + r.normal(0, 10)) for _ in range(120)]      # shrub
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-14, 14))): leaf(cv, x, y, r.uniform(2.8, 4.6), r.normal(-1.57, 1.0), (.10 + .60 * i / 120) * r.uniform(.8, 1.2), r.normal(0, .06), False)
        [blob(cv, x, y, 1.2, [(.90, .93, .88), (.72, .84, .62), (.90, .85, .58)][k]) for x, y in pts[::14]]; put("bush", k, cv); cv = np.zeros((C, C, 4))
        for i in range(70): x, y = 32 + r.normal(0, 13), 32 + r.normal(0, 13); leaf(cv, x, y, r.uniform(3.0, 4.6), r.normal(1.57, .7), (.05 + .50 * i / 70) * r.uniform(.8, 1.2), r.normal(-.05, .05))
        put("ivy", k, cv)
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
        cv = np.zeros((C, C, 4)); c_ = [(.96, .97, .94), (.93, .86, .52), (.80, .88, .96), (.62, .72, .92), (.90, .94, .84)][k]
        for i in range(15): x = 32 + r.normal(0, 10); H_ = r.uniform(12, 30); b = r.normal(0, 8); line(cv, x, 63, x + b, 63 - H_, green(.18), green(.55))
        for i in range(12):
            x = 32 + r.normal(0, 11); H_ = r.uniform(22, 46); b = r.normal(0, 6); line(cv, x, 63, x + b, 63 - H_, green(.22), green(.52)); X_, Y_ = x + b, 63 - H_; blob(cv, X_, Y_, 2.2, np.array(c_) * .80); blob(cv, X_ - .4, Y_ - .5, 1.6, c_); blob(cv, X_, Y_, .5, (.94, .74, .20) if k in (0, 4) else np.array(c_) * .5)
        put("flower", k, cv)
        cv = np.zeros((2 * C, C, 4))
        for i in range(24):                                                                       # reeds and rushes, some with brown heads
            x = 32 + r.normal(0, 9); H_ = r.uniform(54, 118); b = r.normal(3, 13); v = .10 + .55 * i / 24; px, py = x, 126; hu = r.normal(.04, .08)
            for t in np.linspace(0, 1, 14)[1:]: qx, qy = x + b * t ** 2.2, 126 - H_ * t; line(cv, px, py, qx, qy, green(v * (.45 + .75 * t) + .05, hu)); (line(cv, px + 1, py, qx + 1, qy, green(v * (.35 + .6 * t), hu)) if t < .7 else None); px, py = qx, qy
            if i % 4 == 0: [blob(cv, px, py + q, 1.5, (.42, .27, .15)) for q in range(3, 14)]; line(cv, px, py - 4, px, py + 3, (.62, .50, .30))
            for _ in range(2): t = r.uniform(.2, .7); ax, ay = x + b * t ** 2.2, 126 - H_ * t; s = r.choice([-1, 1]); line(cv, ax, ay, ax + s * r.uniform(6, 14), ay - r.uniform(8, 22), green(v * .7, hu), green(v * 1.2, hu))
        put("reed", k, cv)
    for k in range(3):                                                                           # a whole tree for the distance: round crowns, light from the upper left
        cv = np.zeros((2 * C, 2 * C, 4)); [line(cv, 63 + q, 127, 63 + q * .6, 70, (.34, .27, .19)) for q in (-3, -2, -1, 0, 1, 2)]; lobes = [(64 + np.cos(q) * w_, 50 + np.sin(q) * w_ * .78, r.uniform(15, 23)) for q in np.arange(9) * .698 for w_ in [r.uniform(20, 31)]] + [(64, 46, 28)]
        pts = []
        for x, y, R_ in lobes:
            for _ in range(int(R_ * 9)): a_, d_ = r.uniform(0, 6.28), R_ * r.random() ** .5; dx, dy = np.cos(a_) * d_, np.sin(a_) * d_ * .9; pts.append((x + dx, y + dy, .36 - .30 * dy / R_ - .10 * dx / R_ + .20 * (50 - y) / 40))
        for x, y, v in sorted(pts, key=lambda q: -q[1] + r.uniform(-22, 22)): leaf(cv, x, y, r.uniform(2.0, 3.4), r.uniform(0, 6.28), v * r.uniform(.75, 1.25), r.normal(0, .05), False)
        put("far", k, cv)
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
