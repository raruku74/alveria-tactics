"""The skins of all solid materials and the painting on the ground. Colours are drawn in pixels as large as those of the figures (54 per
metre), the relief under them is twice as fine: crisp full-HD shapes and light, pixel-art skin.
layers()   17 materials: colour (rgb, 170 = the tint itself) + height, and slope u, slope v, gloss, cavity
sand()     one sheet for all dunes: slope x, slope z of the wind ripples, grains, height
noise()    one sheet for everything that drifts: soft clouds, net of light, slope x, slope z of small waves
floor()    the painting on the board: what the wind carried onto the paving, paths, footprints, wet sand"""
import numpy as np
from small import blur, fbm, far_from, flat, sample
from kit import rgb, KIND
from board import *
import land

Q = np.random.default_rng(77)
N, F = 256, 512                                                                  # pixels of the drawing, texels of the relief


def tn(fy, fx, o=3, seed=0, n=N, fall=.55):
    """Seamless value noise with fy x fx cells."""
    r = np.random.default_rng(seed); out = np.zeros((n, n)); a = 1; t = 0
    for k in range(o):
        gy, gx = max(1, fy * 2 ** k), max(1, fx * 2 ** k); g = r.random((gy, gx)); y, x = np.arange(n) / n * gy, np.arange(n) / n * gx; i, j = y.astype(int), x.astype(int); u, v = (y - i), (x - j); u, v = (u * u * (3 - 2 * u))[:, None], (v * v * (3 - 2 * v))[None]; c = lambda p, q: g[p % gy][:, q % gx]
        out += a * ((c(i, j) * (1 - v) + c(i, j + 1) * v) * (1 - u) + (c(i + 1, j) * (1 - v) + c(i + 1, j + 1) * v) * u); t += a; a *= fall
    return out / t


def cells(k, seed, n=N, sx=1.0, sy=1.0, pts=None):
    """Seamless Voronoi: distance to the nearest and the second point, and the cell number."""
    r = np.random.default_rng(seed); p = r.random((k, 2)) * n if pts is None else pts; Y, X = np.mgrid[0:n, 0:n] + .5; d1 = np.full((n, n), 1e9); d2 = d1.copy(); w = np.zeros((n, n), int)
    for i, (px, py) in enumerate(p): dx, dy = np.abs(X - px), np.abs(Y - py); d = np.hypot(np.minimum(dx, n - dx) * sx, np.minimum(dy, n - dy) * sy); m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); w[m] = i; d1 = np.where(m, d, d1)
    return d1, d2, w


def cracks(k, lo, hi, wild=.42, n=N, seed=1, drift=None):
    r = np.random.default_rng(seed); c = np.zeros((n, n))
    for _ in range(k):
        x, y, a = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28) if drift is None else drift + r.normal(0, .1)
        for _ in range(int(r.uniform(lo, hi))):
            c[int(y) % n, int(x) % n] = 1; a += r.normal(0, wild)
            if drift is not None: a += (drift - a) * .2
            x += np.cos(a); y += np.sin(a)
            if r.random() < .04: a += r.choice([-1, 1]) * 1.1
    return c


up = lambda a: np.repeat(np.repeat(a, 2, 0), 2, 1)
mixc = lambda a, b, t: a * (1 - t[..., None]) + np.asarray(b) * t[..., None]
step = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)


def pack(col, h, gloss=.0, k=1.0, q=30):
    """col: N x N x 3 (1 = the tint), h: F x F height in centimetres."""
    col = np.asarray(col, float); col = np.repeat(col[..., None], 3, -1) if col.ndim == 2 else col; col = np.round(np.clip(col / 1.5, 0, 1) * q * 2) / (q * 2)
    sx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * k * 1.08 / 2; sy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * k * 1.08 / 2; cav = np.clip(.5 + (h - blur_wrap(h, 5)) * 1.2, 0, 1); hh = (h - h.min()) / max(np.ptp(h), 1e-6)
    a = np.concatenate([up(col[..., 0])[..., None], up(col[..., 1])[..., None], up(col[..., 2])[..., None], hh[..., None]], -1); b = np.stack([np.clip(.5 + sx * .25, 0, 1), np.clip(.5 + sy * .25, 0, 1), np.broadcast_to(np.asarray(gloss, float), (F, F)) if np.ndim(gloss) != 2 or np.shape(gloss)[0] == F else up(gloss), cav], -1)
    return a, b


def blur_wrap(a, s): r = int(3 * s) + 1; return blur(np.pad(a, r, mode="wrap"), s)[r:-r, r:-r]


def layers():
    L = [None] * 17; f = Q.random((N, N)); ff = Q.random((F, F)); Y, X = np.mgrid[0:N, 0:N]; YF, XF = np.mgrid[0:F, 0:F]; fine = tn(64, 64, 2, 900, F); one = np.ones((N, N, 3))
    warm, cool = np.array([1.06, 1.0, .90]), np.array([.95, .99, 1.05]); rosy = np.array([1.07, .97, .88])
    # 0 sandstone, hewn: beds of the old dune run through it, chisel strokes, pits where wind has eaten it
    bed = tn(30, 3, 2, 1); big, mid = tn(5, 5, 3, 2), tn(22, 22, 2, 3); pit = (tn(56, 56, 1, 4) > .80) & (f > .35); c = cracks(8, 12, 36, seed=5); v = .96 + .22 * (bed - .5) + .20 * (big - .5) + .16 * (mid - .5) + .11 * (f - .5); v = np.where(pit, v * .83, v); v = np.where(c > 0, v * .70, v); v = np.where((np.roll(c, 1, 0) > 0) & (c == 0), v * 1.10, v)
    col = v[..., None] * (warm * (1 - step(tn(4, 4, 3, 6), .35, .65)[..., None]) + rosy * step(tn(4, 4, 3, 6), .35, .65)[..., None]); chis = np.sin((XF * 1.3 + YF * 1.7) * .30 + 7 * tn(6, 6, 2, 7, F)) * step(tn(7, 7, 2, 8, F), .35, .6); L[0] = pack(col, up(.40 * bed + .40 * mid + .3 * big - .45 * pit - .8 * c) + .10 * chis + .25 * fine + .05 * ff, .04)
    # 1 paving: worn hollow by feet, dust in the pores
    big, mid = tn(5, 5, 3, 11), tn(24, 24, 2, 12); c = cracks(7, 16, 60, .3, seed=13); pit = (tn(64, 64, 1, 13) > .85) & (f > .4); v = .98 + .18 * (big - .5) + .16 * (mid - .5) + .08 * (f - .5); v = np.where(pit, v * .82, v); v = np.where(c > 0, v * .64, v); col = v[..., None] * (cool + (warm - cool) * tn(6, 6, 3, 19)[..., None]); L[1] = pack(col, up(.4 * big + .25 * mid - .25 * pit - .7 * c) + .12 * fine, .08)
    # 2 timber: grain along u, cracks, silver where the sun bleached it
    g, s = tn(44, 4, 2, 21), tn(12, 2, 2, 22); fi = tn(110, 5, 1, 24); kn = np.zeros((N, N))
    for _ in range(12): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .5, ((Y - cy + N / 2) % N - N / 2) * 1.6); g = np.where(d < 7, .5 + .5 * np.sin(d * 1.7), g); kn = np.maximum(kn, d < 2)
    c = cracks(26, 20, 80, .05, seed=23, drift=0.0); v = .94 + .42 * (g - .5) + .26 * (s - .5) + .22 * (fi - .5) + .06 * (f - .5); v = np.where(g < .24, v * .70, v); v = np.where(c > 0, v * .42, v); v = np.where(kn > 0, v * .55, v); gr = step(tn(8, 2, 3, 25), .48, .70); col = v[..., None] * (np.array([1.07, .99, .90]) * (1 - gr[..., None]) + np.array([.98, 1.0, 1.0]) * 1.06 * gr[..., None]); L[2] = pack(col, up(.45 * g + .30 * fi - 1.1 * c - .4 * kn) + .22 * tn(220, 9, 1, 26, F), .05, 1.1)
    # 3 brass: hammered, dark in the hollows
    d1, d2, w = cells(420, 31); dent = np.clip(d1 / 7, 0, 1); pa = step(tn(9, 9, 3, 34), .52, .70); v = .92 + .24 * (tn(8, 8, 3, 33) - .5) + .22 * dent + .08 * (f - .5); col = mixc(v[..., None] * one, v[..., None] * [.62, .80, .78], pa * .55); L[3] = pack(col, up(dent * .5) + .15 * fine, .80 * (1 - .5 * pa))
    # 4 painted wood: turquoise or blue over boards, chipped and faded
    g, fi = tn(36, 3, 2, 41), tn(100, 4, 1, 45); worn = step(tn(16, 6, 4, 43), .60, .70) * (f > .22); fade = tn(4, 2, 3, 46); v = .98 + .20 * (g - .5) + .14 * (fi - .5) + .22 * (fade - .5); col = v[..., None] * one; col = mixc(col, np.array([1.55, 1.10, .82]) * (v * .80)[..., None], worn * .85); L[4] = pack(col, up(.35 * g + .22 * fi - .5 * worn) + .10 * fine, .16 * (1 - worn))
    # 5 pale limestone for corners, rings and ledges: smooth, with sawn lines
    big, mid = tn(5, 5, 3, 51), tn(26, 26, 2, 52); c = cracks(6, 10, 40, seed=53); v = 1.0 + .13 * (big - .5) + .11 * (mid - .5) + .06 * (f - .5); v = np.where((tn(52, 52, 1, 54) > .87) & (f > .4), v * .84, v); v = np.where(c > 0, v * .70, v); col = v[..., None] * (cool + (warm - cool) * tn(5, 5, 3, 55)[..., None]); L[5] = pack(col, up(.25 * big + .25 * mid - .6 * c) + .10 * fine, .08)
    # 6 mud plaster with chopped straw, washed by rare rain
    st = np.zeros((N, N)); r = np.random.default_rng(61)
    for _ in range(520):
        x, y, a = r.uniform(0, N), r.uniform(0, N), r.uniform(0, 6.28)
        for t in range(r.integers(2, 6)): st[int(y + np.sin(a) * t) % N, int(x + np.cos(a) * t) % N] = 1
    big, mid = tn(4, 4, 3, 62), tn(18, 18, 2, 63); run = tn(3, 30, 2, 64); c = cracks(9, 20, 70, .5, seed=65); v = .97 + .22 * (big - .5) + .16 * (mid - .5) + .08 * (f - .5); v = v * (1 - .07 * step(run, .50, .9)); v = np.where(st > 0, v * 1.16, v); v = np.where((np.roll(st, 1, 0) > 0) & (st == 0), v * .88, v); v = np.where(c > 0, v * .66, v); col = v[..., None] * (warm * (1 - big[..., None]) + rosy * big[..., None]); L[6] = pack(col, up(.35 * mid + .25 * big + .30 * st - .7 * c) + .9 * tn(9, 9, 3, 66, F) + .25 * fine, .0)
    # 7 lime plaster: trowel marks, hair cracks, a bare patch or two where mud shows
    run = tn(3, 34, 2, 71); c = cracks(6, 30, 110, .35, seed=72); bare = step(tn(4, 4, 4, 76), .70, .72); v = .985 + .09 * (tn(5, 5, 3, 73) - .5) + .05 * (tn(30, 30, 1, 74) - .5) + .03 * (f - .5); v = v * (1 - .035 * step(run, .50, .90)) * (1 + .07 * (tn(14, 9, 2, 77) - .5)); v = np.where((c > 0) & (f > .42), v * .86, v); col = mixc(v[..., None] * (1 + np.array([.01, 0, -.03]) * step(run, .5, .8)[..., None]), L[6][0][::2, ::2, :3] * 1.5 * [.86, .70, .52], bare * .92); L[7] = pack(col, .30 * tn(14, 9, 2, 75, F) + .14 * fine + up(-.6 * c - .5 * bare), .02)
    # 8 carpet: a full picture, 2.37 m wide and repeating; the tint should stay near white
    L[8] = carpet(f)
    # 9 gilt
    v = .92 + .30 * (tn(9, 9, 3, 91) - .5) + .10 * (f - .5); pa = step(tn(12, 12, 3, 92), .60, .74); L[9] = pack(mixc(v[..., None] * one, v[..., None] * [.70, .86, .85], pa * .5), up(.25 * tn(18, 18, 2, 93)) + .12 * fine, .95 * (1 - .5 * pa))
    # 10 glass or oiled paper with a flame behind it
    v = .97 + .12 * (tn(9, 9, 2, 101) - .5) + .06 * (f - .5); L[10] = pack(v, .1 * fine, .5)
    # 11 red rock: tilted beds, cracks, wind-worn hollows
    c = cracks(20, 14, 60, .12, seed=111); st, mid = tn(22, 4, 3, 111), tn(26, 26, 2, 112); v = .95 + .40 * (st - .5) + .24 * (mid - .5) + .13 * (f - .5); v = np.where(c > 0, v * .60, v); v = np.where((np.roll(c, 1, 0) > 0) & (c == 0), v * 1.10, v); col = v[..., None] * mixc(one * rosy, warm, step(tn(7, 3, 3, 114), .40, .62)); L[11] = pack(col, up(.75 * st + .55 * mid - 1.0 * c) + .35 * fine + .08 * ff, .03, 1.15)
    # 12 trunk of a date palm: rows of old leaf feet, set like scales (v runs up)
    r_, k = 24, 8; v0 = (Y / N * r_); row = np.floor(v0); x = (X / N * k + (row % 2) * .5) % 1 - .5; y = v0 - row; h = np.clip(1 - np.abs(x) * 2 * (.55 + .9 * y), 0, 1) * (.35 + .65 * y); g = tn(60, 60, 1, 124); v = .62 + .55 * h + .22 * (g - .5) + .10 * (f - .5); v = np.where(y > .86, v * 1.16, v); v = np.where(h < .05, v * .55, v); col = v[..., None] * mixc(one * [1.02, 1.0, .96], [1.10, .96, .82], step(tn(5, 14, 3, 125), .40, .66)); L[12] = pack(col, up(h * 2.0 + .4 * g) + .25 * fine, .0)
    # 13 fired clay and glaze: rings from the wheel
    rg = tn(70, 1, 1, 131); v = .97 + .12 * (rg - .5) + .14 * (tn(6, 6, 3, 132) - .5) + .07 * (f - .5); L[13] = pack(v, .22 * tn(120, 1, 1, 133, F) + .10 * fine, .30)
    # 14 plaited straw, rope, baskets
    a, b = (X // 4) % 2, (Y // 4) % 2; wv = np.where(a == b, np.sin((Y % 4 + .5) / 4 * np.pi), np.sin((X % 4 + .5) / 4 * np.pi)); v = .74 + .38 * wv + .16 * (f - .5) + .20 * (tn(20, 20, 2, 141) - .5); L[14] = pack(v[..., None] * mixc(one, [1.08, 1.0, .82], step(tn(14, 14, 2, 142), .4, .7)), up(.8 * wv) + .1 * fine, .03)
    # 15 sackcloth and cushions
    wv = ((X + Y) % 2) * .07 + ((X % 2) * .04); v = .95 + wv + .20 * (tn(7, 7, 3, 151) - .5) + .05 * (f - .5); L[15] = pack(v, .9 * tn(6, 6, 3, 151, F) + .10 * ((XF + YF) % 2), .0)
    # 16 turned lattice in windows: a net of small stars before darkness
    p = 16; x, y = np.abs(X % p - p / 2 + .5), np.abs(Y % p - p / 2 + .5); hole = (np.maximum(x, y) < 4) | (x + y < 5.8); ring = (np.maximum(x, y) < 5.2) | (x + y < 7.4); v = np.where(hole, .10, np.where(ring, 1.18, .92)) * (.94 + .12 * f); L[16] = pack(v, up(np.where(hole, -2.2, np.where(ring, .5, .1))), .10)
    return np.stack([l[0] for l in L]), np.stack([l[1] for l in L])


def carpet(f):
    """Madder, indigo and cream: border of stepped waves, a field of lozenges with stars."""
    n = N; Y, X = np.mgrid[0:n, 0:n]; M_, I, C_, G, T = rgb("#a8322c"), rgb("#243a78"), rgb("#e8d8b4"), rgb("#d39a3a"), rgb("#2b8f98"); c = np.zeros((n, n, 3)); c[:] = M_; x, y = X % 128, Y % 128; e = np.minimum(np.minimum(x, 127 - x), np.minimum(y, 127 - y)); u, v = np.abs(x - 63.5), np.abs(y - 63.5)
    d = u + v; lz = (d // 5) % 4; c[:] = np.stack([M_, M_ * .86, I, M_])[lz.astype(int)]
    gx, gy = np.abs(x % 16 - 7.5), np.abs(y % 16 - 7.5); st = (gx + gy < 4.2); c[st & (e > 26)] = C_; c[(gx + gy < 2) & (e > 26)] = G
    c[(d < 34)] = I; c[(d < 30)] = T; c[(d < 24)] = C_; c[(d < 21)] = M_; c[(np.maximum(u, v) < 9) | (d < 13)] = G; c[(np.maximum(u, v) < 6) | (d < 9)] = I; c[d < 4] = C_
    c[e < 26] = C_; c[e < 25] = I; t = np.where(np.minimum(x, 127 - x) < np.minimum(y, 127 - y), y, x); w = np.abs(t % 16 - 7.5); k = e - 6; c[(e < 25) & (k > w) & (k < w + 5)] = C_; c[(e < 25) & (k > w + 8)] = M_; c[(e < 7)] = G * .95; c[e < 5] = M_ * .9; c[e < 2] = C_ * .92
    c = c * (.90 + .16 * f[..., None]) * (1 - .10 * ((Y % 2) == 0))[..., None]; a = np.concatenate([up(np.clip(c[..., i] / 1.5, 0, 1))[..., None] for i in range(3)] + [np.full((F, F, 1), .5)], -1); h = .16 * ((np.mgrid[0:F, 0:F][0] % 4) < 2) + .3 * tn(9, 9, 3, 81, F); return a, pack(np.ones((N, N)), h)[1]


def sand():
    """Ripples the wind combs into the sand, 4 m of them: they fork, end and lean; between them grains of several colours."""
    n = 1024; a = np.arange(n) / n; X, Y = np.meshgrid(a, a); w1, w2, w3 = tn(3, 3, 4, 201, n) - .5, tn(9, 6, 3, 202, n) - .5, tn(4, 4, 3, 203, n)
    ph = 30 * X + 4 * Y + 5.2 * w1 + 1.0 * w2; t = ph % 1; t = np.where(t < .66, t / .66, (1 - t) / .34); h = np.sin(np.clip(t, 0, 1) * np.pi / 2) ** 1.5; ph2 = 22 * X - 3 * Y + 6 * (tn(3, 3, 4, 206, n) - .5); t2 = ph2 % 1; t2 = np.where(t2 < .66, t2 / .66, (1 - t2) / .34); h2 = np.sin(np.clip(t2, 0, 1) * np.pi / 2) ** 1.5; k = step(w3, .42, .60); h = h * (1 - k) + h2 * k; h = h * (.55 + .45 * step(tn(5, 5, 3, 204, n), .25, .55))
    r = np.random.default_rng(205); g = np.kron(r.random((216, 216)), np.ones((5, 5)))[:n, :n]; sx, sy = np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0); q = 1.35 / 2 * n / 400 * 1.0
    return np.stack([np.clip(.5 + sx * q * .5, 0, 1), np.clip(.5 + sy * q * .5, 0, 1), np.clip(.5 + .42 * (g - .5) + .30 * (tn(40, 40, 2, 207, n) - .5), 0, 1), np.clip(h, 0, 1)], -1)


def noise():
    """One seamless sheet for everything that drifts: r soft clouds, g the net of light on the bed of the pool, b and a slopes of small waves."""
    r = np.random.default_rng(160); Y, X = np.mgrid[0:F, 0:F] / F; soft = tn(5, 5, 5, 161, F, .52); soft = (soft - soft.mean()) / soft.std() * .16 + .5
    wx, wy = (tn(6, 6, 3, 162, F) - .5) * 30, (tn(6, 6, 3, 163, F) - .5) * 30; d1, d2, _ = cells(110, 164, F); e = d2 - d1; e = sample(np.pad(e, 40, mode="wrap"), 40 + Y * F + wy, 40 + X * F + wx); web = np.exp(-(e / 3.6) ** 2) * .75 + np.exp(-(e / 10) ** 2) * .25
    H_ = np.zeros((F, F))
    for _ in range(90):
        k = np.exp(r.uniform(np.log(3), np.log(34))); a = r.normal(1.15, .75); kx, ky = int(round(k * np.cos(a))), int(round(k * np.sin(a))); q = np.hypot(kx, ky)
        if q < 2: continue
        H_ += q ** -1.45 * np.sin(2 * np.pi * (kx * X + ky * Y) + r.uniform(0, 6.28) + .7 * (soft - .5) * 6)
    H_ = (H_ - H_.mean()) / H_.std(); H_ = H_ + .15 * (H_ ** 2 - 1); sx, sy = np.roll(H_, 1, 1) - np.roll(H_, -1, 1), np.roll(H_, 1, 0) - np.roll(H_, -1, 0); sc = .16 / np.sqrt((sx ** 2 + sy ** 2).mean() / 2); return np.stack([np.clip(soft, 0, 1), np.clip(web, 0, 1), np.clip(.5 + sx * sc, 0, 1), np.clip(.5 + sy * sc, 0, 1)], -1)


# --- the painting on the board -------------------------------------------------------------------------------------------------------------
PX, X0, Z0, NX, NZ = 54, -3.0, -3.0, 28 * 54, 24 * 54


def floor():
    """rgb + how much of it covers what lies below; slope x, slope z, wetness, grit."""
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = flat(X, Z); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX)); h = np.zeros((NZ, NX)); r = np.random.default_rng(6)
    n1, n2, n3, sp = fbm(P * .8, 3, 1), fbm(P * 3.1, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); S = np.full((NZ, NX), " "); on = (X >= 0) & (X < W) & (Z >= 0) & (Z < H); grid = np.array([list(t) for t in ROWS]); S[on] = grid[Z[on].astype(int), X[on].astype(int)]; isin = lambda s: np.isin(S, list(s))
    built = isin("TMlcmFs2LG#O"); sand_ = ~built & ~isin("S"); bed = land.bed(X, Z); shore = land.pool(X, Z)                                       # metres to the water, negative inside
    DUST, PATH, DARK = rgb("#e0bd84"), rgb("#c79c67"), rgb("#8a6642")

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c); col[:] = b * (1 - t) + c * t; a[:] = np.clip(np.maximum(a, k), 0, 1)
    # paths: trodden, darker, with crumbs of paving
    way = np.zeros((NZ, NX))
    for pts in ([(-3, 10.6), (0, 9.6), (3, 9.0)], [(3, 9.0), (2.6, 10.4), (6, 11.5), (10, 11.6), (12.5, 12)], [(15.5, 11.8), (18, 11.6), (22, 11.9), (25, 12.6)], [(4, 3), (6, 2.0), (8, 1.5)], [(6, 2.0), (5.8, 4), (6.2, 6)], [(6.2, 1), (5.8, -3)], [(9.5, 16), (9.2, 21)], [(9.5, 16.2), (4, 18), (-3, 18.6)]):
        for (x0, z0), (x1, z1) in zip(pts[:-1], pts[1:]): dx, dz = x1 - x0, z1 - z0; t = np.clip(((X - x0) * dx + (Z - z0) * dz) / (dx * dx + dz * dz), 0, 1); way = np.maximum(way, np.clip(1.25 - np.hypot(X - x0 - t * dx, Z - z0 - t * dz) / .72 + (n2 - .5) * 1.3, 0, 1))
    way = np.maximum(way, isin(",;") * np.clip(.35 + (n2 - .45) * 2.4, 0, 1)) * sand_ * (shore > .1); put(way > 0, PATH[None, None] * (.84 + .30 * n3 + .10 * (sp - .5))[..., None], .62 * way); h -= .7 * way
    foot = np.zeros((NZ, NX)); mark = [(0, 0), (1, 0), (2, 0), (3, 0), (0, 1), (1, 1), (2, 1), (3, 1), (4, 0), (4, 1), (1, 2), (2, 2)]
    for i in range(2600):
        x, z = r.uniform(X0, X0 + NX / PX), r.uniform(Z0, Z0 + NZ / PX); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
        if not (6 < i0 < NX - 8 and 2 < j0 < NZ - 12) or way[j0, i0] < .25 and i % 16: continue
        sg = r.choice([-1, 1]); [foot.__setitem__((j0 + dz, i0 + dx * sg), 1) for dx, dz in mark]
    foot *= sand_; put(foot > 0, DARK * 1.12, .42); h -= 1.3 * blur(foot, .8)
    # round the water: dark wet sand, a pale rim of salt, grass
    wet = np.clip((.55 + .28 * (n2 - .5) - shore) / .32, 0, 1) * sand_; put((wet > 0) & sand_, rgb("#8f7148")[None, None] * (.86 + .28 * n2)[..., None], .80 * wet); put(sand_ & (np.abs(shore - .62 - .30 * (n1 - .5)) < .028) & (n3 > .42), rgb("#f0dcb0"), .55)
    lush = np.clip((1.75 + 1.3 * (n1 - .5) - shore) / .8, 0, 1) * np.clip((shore - .10) / .3, 0, 1) * sand_; g = n2 * .55 + n3 * .30 + sp * .15
    for t, c, k in ((.54, "#9c8f4e", .55), (.47, "#7f8a44", .75), (.40, "#66793c", .80), (.33, "#526a33", .85)): put((g < t * (.45 + .75 * lush)) & (lush > .05), rgb(c) * (.84 + .34 * sp)[..., None], k)
    for z in range(H):
        for x in range(W):
            if sym(x, z) in "Pp": q = np.hypot(X - x - .76, Z - z - .22); put((q < 1.5) & (n3 + q * .24 < .62) & (sp > .3) & sand_, rgb("#8d6a3e") * (.8 + .4 * sp)[..., None], .7)
    # dust the wind left on the paving: in corners, along walls and steps, in tongues that point downwind
    if built.any():
        edge = np.zeros((NZ, NX)); solid = isin("#OmF") | ~on; d = np.minimum(far_from(solid[::3, ::3]) * 3 / PX, 6); d = np.repeat(np.repeat(d, 3, 0), 3, 1)[:NZ, :NX]; step2 = np.minimum(np.abs(Z - 6.0) + 9 * ((X < 9) | (Z < 5.95)), np.abs(X - 4.0) + 9 * (Z < 6)); d = np.minimum(d, np.abs(step2)); tongue = fbm(np.stack([(X * .80 + Z * .55) * .35, 0 * X, (X * -.55 + Z * .80) * 1.5], -1), 3, 9)
        dust = np.clip((.62 - d * .75) * 1.2 + (tongue - .52) * 4.4 + (n2 - .5) * .9, 0, 1) * built; star = isin("M"); dust = np.where(star, np.clip((tongue - .60) * 5, 0, .8) * .8, dust); put(dust > .03, DUST[None, None] * (.90 + .16 * n2 + .10 * (sp - .5))[..., None], np.clip(dust * 1.25 + (sp - .5) * .22 * (dust > .06), 0, 1) * .92); h += 1.0 * dust * (.6 + .8 * n2); put(built & (sp > .9972) & ~star, rgb("#caa56c"), .85)
    for i in range(1500):                                                                                      # crumbs of stone and shard, two or three pixels each
        x, z = r.uniform(X0, X0 + NX / PX), r.uniform(Z0, Z0 + NZ / PX); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
        if not (1 < i0 < NX - 4 and 1 < j0 < NZ - 3) or not sand_[j0, i0] or shore[j0, i0] < .1: continue
        c = rgb(r.choice(["#f0dfbd", "#c9a274", "#a27a52", "#8a6a4c", "#b9836a", "#3f8f98"])); w = r.integers(1, 4); col[j0:j0 + r.integers(1, 3), i0:i0 + w] = c; a[j0:j0 + 1, i0:i0 + w] = .92; col[j0 + 1, i0:i0 + w] = c * .60; a[j0 + 1, i0:i0 + w] = np.maximum(a[j0 + 1, i0:i0 + w], .7)
    # a thin broken line round every tile people can stand on, so that sand can be counted like paving
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z))); put((jt < .5 / PX + .001) & isin(".,g:;Ppr") & (n2 > .40) & (shore > .05), rgb("#94704a"), .40)
    h += .45 * (n3 - .5) + .5 * (n2 - .5) * sand_; damp = np.clip(np.clip((.30 - shore) / .25, 0, 1), 0, 1) * sand_
    return np.concatenate([col, a[..., None]], -1), np.stack([np.clip(.5 - np.gradient(h, axis=1) * PX / 100 * .5, 0, 1), np.clip(.5 - np.gradient(h, axis=0) * PX / 100 * .5, 0, 1), damp, np.clip(.5 + h * .2, 0, 1)], -1)


if __name__ == "__main__":
    from PIL import Image
    import sys, time
    t = time.time(); A, B = layers(); print("layers", round(time.time() - t, 1)); l = np.array([-.45, -.55, .70]); im = []
    T = ["#d8b27c", "#d9bd90", "#8a6545", "#c08a3e", "#2f9aa4", "#efe0c0", "#c99a68", "#efe3cb", "#ffffff", "#e0ac48", "#ffc873", "#b9714a", "#8d6a48", "#b5653e", "#c9a45e", "#b9945e", "#8a5f3c"]
    for a, b, h in zip(A, B, T): sx, sy = (b[..., 0] - .5) * 4, (b[..., 1] - .5) * 4; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(a[..., :3] * 1.5 * rgb(h) * (.35 + .65 * lit[..., None]), 0, 1))
    s = sand(); sx, sy = (s[..., 0] - .5) * 2, (s[..., 1] - .5) * 2; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(rgb("#e2bd82") * (.8 + .4 * s[..., 2:3]) * (.35 + .65 * lit[..., None]), 0, 1)[:512, :512])
    while len(im) < 20: im.append(np.zeros((F, F, 3)))
    Image.fromarray((np.concatenate([np.concatenate(im[i * 5:i * 5 + 5], 1) for i in range(4)], 0) * 255).astype("u1")).save(sys.argv[1] + "skin.png")
