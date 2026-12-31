"""What grows on the mountain: spruces whose boughs hang in tiers like the slates of a roof, larches that turn to gold, dwarf pine that lies on
the rock, grass and small flowers, and the forest far below. Crowns are bodies with a skin of needles all round (lump) and sprays of twigs along their
outline (tuft). The skin has no holes, so it is drawn without a discard (group "crown") and hides what lies behind it before it is painted;
only the sprays are cut out (group "leaf")."""
import numpy as np
from kit import *
from kit import _orient

WHITE_ = np.array([.60, .60, .60])                                            # with this tint a drawing shows its own colours
RIGHT, BACK = np.array([.866, 0, .5]), np.array([-.5, 0, .866])             # of the picture
VIEW = unit(BACK * .88 + UP * .47)                                            # from a thing to the camera
CELL, SHEET = 64, 1024                                                          # pixels
# name -> column, row, columns, rows, drawings side by side
ART = dict(spray=(0, 0, 1, 1, 8), larch=(8, 0, 1, 1, 4), pine=(12, 0, 1, 1, 4), grass=(0, 1, 1, 1, 5), tall=(5, 1, 1, 1, 3), flower=(8, 1, 1, 1, 5), herb=(13, 1, 1, 1, 3), spire=(0, 2, 2, 4, 4), firmass=(8, 2, 2, 2, 4), larchmass=(8, 4, 2, 2, 2), pinemass=(12, 4, 2, 2, 2), wood=(0, 6, 4, 3, 2), tip=(8, 6, 1, 2, 4), berry=(12, 6, 1, 1, 3))
BARK, MOSSY = rgb("#5b4a3f"), rgb("#6d7a3c")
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


def tier(M, c, R, thick, r, tint, seed, near=True, name="firmass", droop=.62, lobes=9, lum=1.0, low=.26, heart=None, round_=False, sprays=9, spray="spray", s=(.42, .62), ghost=True):
    """One storey of a spruce: a flat cushion whose rim hangs down and is drawn out into boughs, with a spray of twigs at the end of every bough."""
    g = "leaf" if near else "farleaf"; c = np.asarray(c, float); turn = r.uniform(0, 6.28); wave = lambda a: 1 + .15 * np.cos(lobes * a + turn) + .07 * np.cos((lobes // 2 + 1) * a + turn * 2.3)
    lump(M, c, (2 * R, thick, 2 * R), r, tint, name, g, heart, 2 if near and R > .50 else 1, round_, low, .10, .16, 84.0 if near else 56.0, lum, skirt=droop, wave=wave)
    if sprays:
        a = (np.arange(sprays) * 2 * np.pi - turn) / sprays + r.uniform(-.12, .12, sprays); d = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); see = (d @ BACK > -.55) | round_; a, d = a[see], d[see]; k = wave(np.arctan2(d[:, 2], d[:, 0]))[:, None]; n = len(a); q = r.uniform(.70, .90, (n, 1)); p = c + d * R * q * k - UP * (droop * R * q ** 2 * .92) + UP * thick * .06
        way = unit(d * .80 - UP * r.uniform(.42, .85, (n, 1))); rt = unit(np.cross(way, np.repeat(VIEW[None], n, 0)) + 1e-6); z = r.uniform(*s, n) * np.clip(R / .9, .62, 1.25); lu = lum * (.62 + .46 * r.random(n)) * (1.02 + .10 * (d @ RIGHT) * -1); o = np.argsort(p @ BACK); p = p + way * z[:, None] * .16 + BACK * .04
        M.cards(p[o], unit(d * .7 + UP * .75)[o], rt[o], -way[o], np.stack([z, z], 1)[o], cell(spray, r.integers(0, 8, n))[o], (tint * lu[:, None] * (1 + r.normal(0, .035, n)[:, None] * [1.0, .2, -.8]))[o], .22, g)
    if ghost: M.ghost(c - UP * droop * R * .25, (R * 1.9, thick * .9 + droop * R * .5, R * 1.9), .34)


def spruce(M, c, h=5.0, seed=0, near=True, wide=.215, tint=None, round_=False, bare=.10, lean=(0, 0), tag=None, lum=1.0):
    """唐檜: a tall spruce. Its boughs hang one storey over the other, dark inside, blue green at the tips; the mountain wind has left no two alike."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); w, sg = ("world", "shade") if near else ("town", "shadefar"); tint = WHITE_ * (HUES[seed % 6] if tint is None else np.asarray(tint, float)); ln = np.array([lean[0], 0, lean[1]]) * h; R0 = h * wide; n = max(4, int(round(3.6 + h * (.72 if near else .36)))); t = np.linspace(0, 1, 5); at = lambda f: c + UP * h * f + ln * max(f, 0) ** 1.6
    M.tube("bark", np.stack([at(q) for q in t * .96 - .02]), np.interp(t, [0, .06, 1], [.034, .024, .004]) * h ** .92 + .008, tone(BARK, .07), 7 if near else 4, g=w, shadow=False)
    if near: [M.tube("bark", [at(.03), c + np.array([np.cos(a), 0, np.sin(a)]) * .055 * h + UP * .02, c + np.array([np.cos(a), 0, np.sin(a)]) * .085 * h - UP * .08], [.020 * h, .013 * h, .005 * h], tone(BARK, .08), 5, g=w, shadow=False) for a in np.arange(5) * 1.257 + seed]
    f = bare + (1 - bare) * (np.arange(n) + .35) / n; gap = h * (1 - bare) / n
    for j, q in enumerate(f):
        R = (R0 * (1 - (q - bare) / (1 - bare)) ** .82 + .035 * h ** .6) * r.uniform(.88, 1.10); th = gap * np.interp(q, [bare, 1], [1.30, 1.75]); o = np.array([r.uniform(-.05, .05), 0, r.uniform(-.05, .05)]) * R
        tier(M, at(q) + o + UP * gap * .55, R, th, r, tint * (.92 + .16 * q), seed, near, "firmass", np.interp(q, [bare, 1], [.52, .80]), 9 if q < .5 else 7, lum * np.interp(q, [bare, 1], [.86, 1.08]), .24, None, round_, (9 if R > .55 else 6) if near else 0, "spray", (.44, .66), near)
    top = at(1.0); z = h * .16; M.cards((top - UP * z * .20)[None], unit(UP + BACK)[None], RIGHT[None], UP[None], [[z * .5, z]], cell("tip", np.array([seed])), (tint * 1.05)[None], .3, "leaf" if near else "farleaf")
    if not near: M.ghost(c + UP * h * .45, (R0 * 1.6, h * .8, R0 * 1.6), .4)
    was = M.tag; M.tag = "leaf." if near and (REACH is None or REACH(c + UP * h * .5, np.array([R0 * 2, h, R0 * 2]))) else ""
    for a, b, k0, k1 in ((bare, .42, .95, .52), (.34, .72, .74, .30), (.64, 1.0, .48, .02)): V, F = cone(c, [(h * a - .06 * h * (a > .2), R0 * k0), (h * b, R0 * k1 + .01)], 7, seed); M.cast(V + np.outer(np.clip((V[:, 1] - c[1]) / h, 0, 1) ** 1.6, ln), F, sg)
    M.tag = was; return top


def larch(M, c, h=5.0, seed=0, near=True, tint=None, round_=False, lum=1.0):
    """落葉松: the only conifer that sheds its needles; fresh green here, tint=(1.36, .95, .62) turns it to gold. Light cushions of soft needles sit on boughs that reach out level."""
    r = np.random.default_rng(seed + 300); c = np.asarray(c, float); w, sg = ("world", "shade") if near else ("town", "shadefar"); tint = WHITE_ * (np.array([1.0, 1.0, 1.0]) if tint is None else np.asarray(tint, float)) * (1 + r.normal(0, .04) * np.array([1, .3, -.6])); g = "leaf" if near else "farleaf"; t = np.linspace(0, 1, 7); bend = np.outer(np.sin(t * 4 + seed) * .018 * h, RIGHT); P = c + np.outer(t * h * .98 - .06, UP) + bend; M.tube("bark", P, np.interp(t, [0, .05, 1], [.036, .025, .004]) * h ** .92 + .008, tone(BARK * 1.12, .06), 8 if near else 4, g=w, shadow=False); heart = c + UP * h * .55; n = int(5 + h * .75) if near else 4; base_ = np.array([np.interp(q, t, P[:, i]) for q in (0,) for i in range(3)])
    for j in range(n):
        q = .24 + .70 * j / (n - 1); p0 = np.array([np.interp(q, t, P[:, i]) for i in range(3)]); m = (5 if q < .7 else 3) if near else 3; R = h * .235 * (1 - q) ** .85 + .045 * h; a0 = r.uniform(0, 6.28)
        for k in range(m):
            a = a0 + k * 6.283 / m + r.uniform(-.25, .25); d = np.array([np.cos(a), 0, np.sin(a)]); L = R * r.uniform(.80, 1.12); e = p0 + d * L + UP * (.05 * h * q - .06 * h * (1 - q)); (M.tube("bark", [p0, p0 + d * L * .5 + UP * .02 * h, e], [.011 * h, .007 * h, .003 * h], tone(BARK, .06), 5, g=w, shadow=False) if near else None); sz = h * r.uniform(.135, .185) * np.interp(q, [0, 1], [1.10, .62]); cc = p0 + d * L * .74 + UP * (.012 * h + .05 * h * q - .05 * h * (1 - q) + r.uniform(-.035, .035) * h); S = np.array([sz * 1.22, sz * .86, sz * 1.22])
            lump(M, cc, S, r, tint, "larchmass", g, heart, 1, round_, .46, .16, .30, 84 if near else 56, lum, skirt=.34)
            if near: tuft(M, cc, S, "larch", tint, 5, (.26, .42), g, r=r, heart=heart, rim=not round_, open_=None, sway=.26, lum=lum * 1.04)
            M.ghost(cc, S, .48); body(M, cc, S * .9, near) if k % 2 == 0 else None
    top = P[-1]; S = np.array([.12, .20, .12]) * h; lump(M, top - UP * .06 * h, S, r, tint, "larchmass", g, heart, 1, round_, .5, .2, .3, 84, lum); tuft(M, top - UP * .06 * h, S, "larch", tint, 5, (.24, .38), g, r=r, heart=heart, rim=True, open_=None, sway=.3, lum=lum) if near else None
    M.cast(*cone(c, [(0, .03 * h), (h * .9, .01 * h)], 5), sg, hides=False)


def dwarf(M, c, s=.9, seed=0, g="leaf", tint=None, round_=False, n=3, lum=1.0, body_=True):
    """這松: mountain pine that lies on the rock: cushions of upright brushes, never higher than a figure's hip."""
    r = np.random.default_rng(seed + 60); c = np.asarray(c, float); near = g == "leaf"; tint = WHITE_ * (HUES[(seed * 2 + 1) % 6] if tint is None else np.asarray(tint, float))
    for i in range(n):
        a = i * 2.4 + seed; e = s * .34 * (i > 0) * r.uniform(.8, 1.2); S = np.array([1.0, .62, .94]) * s * (r.uniform(.62, .78) if i else .92); p = c + [np.cos(a) * e, S[1] * .30, np.sin(a) * e * .8]; lump(M, p, S, r, tint, "pinemass", g, c, 2 if s * .9 > 1.2 else 1, round_, .34, .10, .30, 84 if near else 56, lum)
        if near: tuft(M, p, S, "pine", tint, 7, (.24 * s ** .5, .36 * s ** .5), g, r=r, heart=c, rim=not round_, open_=None, sway=.14, lum=lum, roll=24, low=.55)
        M.ghost(p, S, .36); (body(M, p, S, near) if body_ and i < 2 else None)


def spires(M, pts, hs, seed=0, g="farleaf"):
    """Single spruces far off, one card each, their feet at pts."""
    forest(M, pts, hs, seed, g, "spire", .5)


def meadow(M, pts, seed=0, tall=.25, bloom=.22):
    """Tufts of mountain grass with a few small flowers: gentian, edelweiss, alpenrose."""
    r = np.random.default_rng(seed + 8)
    for x, y, z in np.asarray(pts, float).reshape(-1, 3): k = r.random(); blades(M, (x, y - .02, z), r.uniform(.18, .30) if k > tall else r.uniform(.28, .42), "flower" if k > 1 - bloom else ("tall" if k < tall else "grass"), n=1, sway=.4)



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
    fir, gold, pine, green, bark = mixer((.050, .115, .085), (.440, .620, .420)), mixer((.150, .225, .085), (.600, .700, .360)), mixer((.080, .155, .095), (.440, .580, .330)), mixer((.150, .190, .085), (.690, .700, .370)), mixer((.16, .12, .10), (.44, .34, .27))

    def twig(cv, x, y, a, l, v, ink, hue=0.0, needle=3.4, side=2):
        """A twig with its needles: dark along the rib, light at the points; young twigs branch off at both sides."""
        dx, dy = np.cos(a), np.sin(a); m = max(3, int(l / 1.5))
        for i in range(m + 1):
            t = i / m; px, py = x + dx * l * t, y + dy * l * t; n_ = needle * (1.08 - .55 * t)
            for s in (-1, 1): b = a + s * (.95 - .35 * t); line(cv, px, py, px + np.cos(b) * n_, py + np.sin(b) * n_, ink(v * (.42 + .30 * t), hue), ink(v * (.90 + .34 * t) * (1.10 if s < 0 else .92), hue))
        line(cv, x, y, x + dx * l, y + dy * l, ink(v * .34, hue + .1), ink(v * .8, hue))
        for i in range(side): t = .22 + .5 * i / max(side, 1); [twig(cv, x + dx * l * t, y + dy * l * t, a + s * .72, l * (.52 - .28 * t), v * .95, ink, hue, needle * .85, 0) for s in (-1, 1)]
    for k in range(8):                                                                         # a bough's end as it hangs: foot at the top, tip at the bottom
        cv = np.zeros((C, C, 4)); items = [(32 + r.normal(0, 1), 2, np.pi / 2 + r.normal(0, .05), 58, .62)] + [(32 + s * 1.0, 4 + 6.0 * i + r.uniform(-1, 1), np.pi / 2 - s * np.interp(i, [0, 7], [.66, .30]) + r.normal(0, .05), np.interp(i, [0, 2, 7], [20, 26, 12]) * r.uniform(.85, 1.1), .42 + .06 * i) for i in range(8) for s in (-1, 1)]
        for x, y, a, l, v in sorted(items, key=lambda q: q[1] + q[3] * .2): twig(cv, x, y, a, l, v * r.uniform(.88, 1.14), fir, r.normal(0, .04), 3.0, 0)
        put("spray", k, cv)
    for k in range(4):                                                                         # the skin of a storey: narrow boughs that hang over one another like slates: dark where one comes out below the next, pale at the tip
        cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = fir(.04); cv[..., 3] = 1; soft = np.kron(r.uniform(-.10, .10, (6, 6)), np.ones((22, 22)))
        for row, y0 in enumerate(np.arange(2 * C + 4, -30, -8.5)):
            for x in np.arange(-6, 2 * C + 8, 7.6) + (row % 2) * 3.8:
                x_, y_, a, l = x + r.normal(0, 1.7), y0 + r.normal(0, 2.6), np.pi / 2 + r.normal(0, .16), r.uniform(18, 27); u = soft[int(np.clip(y_, 0, 127)), int(np.clip(x_, 0, 127))]; v = .52 + .26 * r.random() + u; hu = r.normal(0, .06); m = int(l / 1.4)
                for i in range(m + 1):
                    q = i / m; px, py = x_ + np.cos(a) * l * q, y_ + np.sin(a) * l * q; w_ = 3.9 * np.sin(np.pi * min(q * .80 + .16, 1)) + .4; lum_ = .12 + .92 * q ** 1.5
                    for s_ in (-1, 1): line(cv, px, py, px + s_ * w_, py + w_ * .72, fir(v * lum_ * .74, hu), fir(v * (lum_ + .16) * (1.12 if s_ < 0 else .86), hu))
                line(cv, x_, y_ + 2, x_ + np.cos(a) * l, y_ + np.sin(a) * l, fir(v * .16, hu), fir(v * .95, hu))
        put("firmass", k, cv)
    for k in range(4):                                                                         # larch: rosettes of soft needles along thin twigs
        cv = np.zeros((C, C, 4)); pts = [(32 + r.normal(0, 11), 32 + r.normal(0, 11)) for _ in range(52)]; [line(cv, 32, 34, x, y, bark(.5)) for x, y in pts[:9]]
        for i, (x, y) in enumerate(sorted(pts, key=lambda q: -q[1] + r.uniform(-12, 12))):
            v = (.22 + .66 * i / 52) * r.uniform(.85, 1.15); hu = r.normal(0, .07); [line(cv, x, y, x + np.cos(a) * l, y + np.sin(a) * l * .9, gold(v * .62, hu), gold(v * 1.12, hu)) for a in np.arange(9) * .698 + r.uniform(0, .6) for l in [r.uniform(3.2, 5.6)]]
        put("larch", k, cv)
    for k in range(2):
        cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = gold(.10); cv[..., 3] = 1; m = 620; soft = np.kron(r.uniform(-.12, .12, (8, 8)), np.ones((16, 16)))
        for i, (x, y) in enumerate(r.uniform(-4, 2 * C + 4, (m, 2))): u = soft[int(np.clip(y, 0, 127)), int(np.clip(x, 0, 127))]; v = (.12 + .58 * (i / m) ** .8 + u) * r.uniform(.8, 1.2); hu = r.normal(0, .07); [line(cv, x, y, x + np.cos(a) * l, y + np.sin(a) * l * .9, gold(v * .62, hu), gold(v * 1.1, hu)) for a in np.arange(8) * .785 + r.uniform(0, .7) for l in [r.uniform(2.8, 5.2)]]
        put("larchmass", k, cv)
    for k in range(4):                                                                         # dwarf pine: brushes that stand up at the ends of the boughs
        cv = np.zeros((C, C, 4))
        for i in range(17):
            x, y = 32 + r.normal(0, 11), 40 + r.normal(0, 8) - 4 * i / 17; v = (.24 + .60 * i / 17) * r.uniform(.85, 1.15); hu = r.normal(0, .06); line(cv, x, y + 9, x, y, bark(.55)); [line(cv, x, y, x + np.sin(a) * l, y - np.cos(a) * l, pine(v * .50, hu), pine(v * 1.15, hu)) for a in np.linspace(-1.25, 1.25, 13) + r.normal(0, .06, 13) for l in [r.uniform(7, 12)]]
            line(cv, x, y - 1, x, y - 5, (.62, .60, .38)) if i % 3 == 0 else None
        put("pine", k, cv)
    for k in range(2):
        cv = np.zeros((2 * C, 2 * C, 4)); cv[..., :3] = pine(.04); cv[..., 3] = 1; m = 330; ys = np.sort(r.uniform(-4, 2 * C + 10, m)); soft = np.kron(r.uniform(-.12, .12, (8, 8)), np.ones((16, 16)))
        for i, y in enumerate(ys): x = r.uniform(-4, 2 * C + 4); u = soft[int(np.clip(y, 0, 127)), int(np.clip(x, 0, 127))]; v = (.34 + .34 * r.random() + u); hu = r.normal(0, .07); [line(cv, x, y, x + np.sin(a) * l, y - np.cos(a) * l, pine(v * .45, hu), pine(v * 1.12, hu)) for a in np.linspace(-1.2, 1.2, 10) + r.normal(0, .08, 10) for l in [r.uniform(6, 10)]]
        put("pinemass", k, cv)

    def whole(cv, cx, foot, H_, wide, lum=1.0, tiers=None, stem=True):
        """A whole spruce as one sees it from far away: storeys of boughs, light from the upper left."""
        n = tiers or int(H_ / 11); (([line(cv, cx + q, foot, cx + q * .5, foot - H_ * .9, bark(.45 + .15 * q)) for q in (-1, 0, 1)]) if stem else None); items = []
        for j in range(n):
            f = (j + .4) / n; y = foot - H_ * .07 - H_ * .90 * f; R = H_ * wide * (1 - f) ** .84 + 2
            for q in np.linspace(-1, 1, max(5, int(R / 2.2))): front = np.sqrt(max(1 - q * q, 0)); items.append((j + .55 * (1 - front) * 0 - .5 * front, cx + q * R * .55 * r.uniform(.8, 1.1), y - 4 * front, np.arctan2(.70 + .5 * front, q * 1.25), R * r.uniform(.42, .64) * (1 - .25 * front), (.30 + .30 * f + .16 * front - .20 * q) * lum))
        for key, x, y, a, l, v in sorted(items, key=lambda z: z[0]): twig(cv, x, y, a, max(l, 4), v * r.uniform(.78, 1.2), fir, r.normal(0, .05), min(3.4, l * .4 + 1), 0)
        line(cv, cx, foot - H_ * .92, cx, foot - H_, fir(.7 * lum))
    for k in range(4): cv = np.zeros((4 * C, 2 * C, 4)); whole(cv, 64 + r.uniform(-2, 2), 254, r.uniform(226, 250), (.215, .19, .235, .20)[k]); put("spire", k, cv)
    for k in range(2):                                                                         # the forest as a wall, far off in the haze
        cv = np.zeros((3 * C, 4 * C, 4)); [whole(cv, x, y, h, r.uniform(.17, .24), l, stem=False) for y, h0, n, l in ((150, 104, 9, .62), (172, 116, 9, .78), (192, 122, 8, .96)) for x, h in zip(np.linspace(26, 230, n) + r.uniform(-6, 6, n), h0 * r.uniform(.70, 1.14, n))]; put("wood", k, cv)
    for k in range(4): cv = np.zeros((2 * C, C, 4)); whole(cv, 32, 126, 120, .17, 1.05, 13, True); put("tip", k, cv)
    for k in range(3):
        cv = np.zeros((C, C, 4)); [line(cv, 32, 62, 32 + r.normal(0, 14), r.uniform(20, 44), bark(.6)) for _ in range(9)]                # alpenrose: dark leaves, clusters of rose red bells
        for i in range(150): x, y = 32 + r.normal(0, 12), 39 + r.normal(0, 9) - 6 * i / 150; v = (.20 + .60 * i / 150) * r.uniform(.8, 1.2); blob(cv, x, y, 1.3, green(v, -.10))
        for i in range(26): x, y = 32 + r.normal(0, 12), 33 + r.normal(0, 8); c_ = np.array([(.86, .30, .42), (.92, .42, .52), (.74, .20, .34)][i % 3]); blob(cv, x, y + .6, 2.0, c_ * .72); blob(cv, x - .3, y - .3, 1.5, c_)
        put("berry", k, cv); cv = np.zeros((C, C, 4))
        for i in range(26):                                                                       # broad leaves of dock and gentian root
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
        cv = np.zeros((C, C, 4)); c_ = [(.96, .97, .95), (.24, .34, .82), (.86, .36, .46), (.94, .95, .90), (.40, .44, .88)][k]
        for i in range(15): x = 32 + r.normal(0, 10); H_ = r.uniform(12, 30); b = r.normal(0, 8); line(cv, x, 63, x + b, 63 - H_, green(.18), green(.55))
        for i in range(12):
            x = 32 + r.normal(0, 11); H_ = r.uniform(18, 40); b = r.normal(0, 6); line(cv, x, 63, x + b, 63 - H_, green(.22), green(.52)); X_, Y_ = x + b, 63 - H_; blob(cv, X_, Y_, 2.2, np.array(c_) * .78); blob(cv, X_ - .4, Y_ - .5, 1.6, c_); blob(cv, X_, Y_, .5, (.94, .80, .34) if k in (0, 3) else np.array(c_) * .5 + .3)
        put("flower", k, cv)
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
