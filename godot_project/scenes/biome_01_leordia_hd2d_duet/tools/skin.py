"""The skins of all solid materials and the painting on the ground. Colours are drawn in pixels as large as those of the figures (54 per
metre), the relief under them is twice as fine: crisp full-HD shapes and light, pixel-art skin.
layers()   23 materials: colour (rgb, 170 = the tint itself) + height, and slope u, slope v, gloss, cavity
turf()     one sheet for all grass, 19 m of it: light and dark of the blades, yellow .. blue green, slope x, slope z
noise()    one sheet for everything that drifts: soft clouds, net of light, slope x, slope z of small waves
floor()    the painting on the board: the cobbled road, trodden paths, drills of the fields, pebbles at the river, flowers, straw"""
import numpy as np
from small import blur, curve, fbm, far_from, flat, sample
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
    L = [None] * len(KIND); f = Q.random((N, N)); ff = Q.random((F, F)); Y, X = np.mgrid[0:N, 0:N]; YF, XF = np.mgrid[0:F, 0:F]; fine = tn(64, 64, 2, 900, F); one = np.ones((N, N, 3)); warm, cool = np.array([1.05, 1.0, .92]), np.array([.985, 1.0, 1.005])

    def lime(seed, lum=1.0, pit=.5):
        """Pale limestone: soft beds, shell crumbs, small pits, honey-coloured where iron ran through it."""
        g = tn(120, 120, 1, seed); v = lum + .17 * (tn(5, 5, 3, seed + 2) - .5) + .10 * (tn(26, 26, 2, seed + 3) - .5) + .10 * (g - .5) + .08 * (f - .5); pits = (tn(60, 60, 2, seed + 5) > .72) & (f > .30); v = np.where(pits, v * (1 - .30 * pit), v); v = np.where((g > .80) & (f > .5), v * 1.07, v); honey = step(tn(6, 6, 3, seed + 4), .50, .80)[..., None] * .75; return v, v[..., None] * (cool * (1 - honey) + np.array([1.08, 1.0, .84]) * honey), pits
    # 0 limestone, hewn: a rough face, tool marks, dark streaks and a breath of moss in the hollows
    v, col, pits = lime(1); c = cracks(5, 12, 40, seed=5); col = np.where((c > 0)[..., None], col * .70, col); moss = step(tn(8, 8, 4, 6), .60, .76) * (f > .30); col = mixc(col, np.array([.74, .84, .56]) * v[..., None], moss * .50); chis = np.sin((XF * 1.1 + YF * 1.7) * .24 + 7 * tn(6, 6, 2, 7, F)) * step(tn(7, 7, 2, 8, F), .35, .6); L[0] = pack(col, up(.5 * tn(22, 22, 2, 3) + .6 * tn(6, 6, 3, 2) - .5 * pits - .8 * c) + .14 * chis + .30 * fine + .06 * ff, .03)
    # 1 paving: worn smooth, darker in the hollows
    v, col, pits = lime(11, 1.0, .35); big = tn(5, 5, 3, 16); c = cracks(6, 16, 60, .3, seed=13); col = np.where((c > 0)[..., None], col * .66, col); L[1] = pack(col, up(.45 * big + .2 * tn(24, 24, 2, 12) - .25 * pits - .7 * c) + .12 * fine, .10 + .16 * step(.5 - big, .02, .20))
    # 2 oak, brown and silvered: grain along u, checks
    g, s = tn(44, 4, 2, 21), tn(12, 2, 2, 22); fi = tn(110, 5, 1, 24); kn = np.zeros((N, N))
    for _ in range(12): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .5, ((Y - cy + N / 2) % N - N / 2) * 1.6); g = np.where(d < 7, .5 + .5 * np.sin(d * 1.7), g); kn = np.maximum(kn, d < 2)
    c = cracks(30, 20, 90, .05, seed=23, drift=0.0); v = .96 + .44 * (g - .5) + .26 * (s - .5) + .22 * (fi - .5) + .06 * (f - .5); v = np.where(g < .24, v * .72, v); v = np.where(c > 0, v * .44, v); v = np.where(kn > 0, v * .55, v); gr = step(tn(8, 2, 3, 25), .50, .74)[..., None]; col = v[..., None] * (np.array([1.05, .99, .92]) * (1 - gr) + np.array([.98, 1.0, 1.03]) * 1.10 * gr); L[2] = pack(col, up(.45 * g + .30 * fi - 1.1 * c - .4 * kn) + .22 * tn(220, 9, 1, 26, F), .05, 1.1)
    # 3 wrought iron: hammered, dark, rust in the hollows
    d1, d2, w = cells(420, 31); dent = np.clip(d1 / 7, 0, 1); pa = step(tn(9, 9, 3, 34), .56, .74); v = .90 + .26 * (tn(8, 8, 3, 33) - .5) + .24 * dent + .08 * (f - .5); col = mixc(v[..., None] * one, v[..., None] * [1.9, 1.05, .62], pa * .60); L[3] = pack(col, up(dent * .5) + .15 * fine, .62 * (1 - .7 * pa))
    # 4 painted wood: doors and shutters, chipped
    g, fi = tn(36, 3, 2, 41), tn(100, 4, 1, 45); worn = step(tn(16, 6, 4, 43), .62, .70) * (f > .22); fade = tn(4, 2, 3, 46); v = .98 + .20 * (g - .5) + .14 * (fi - .5) + .20 * (fade - .5); col = v[..., None] * one; col = mixc(col, np.array([1.45, 1.20, 1.00]) * (v * .74)[..., None], worn * .70); L[4] = pack(col, up(.35 * g + .22 * fi - .5 * worn) + .10 * fine, .16 * (1 - worn))
    # 5 dressed limestone for corners, rings and ledges: finer, sawn
    v, col, pits = lime(51, 1.0, .30); c = cracks(5, 10, 40, seed=53); col = np.where((c > 0)[..., None], col * .78, col); L[5] = pack(col, up(.25 * tn(5, 5, 3, 51) + .2 * tn(26, 26, 2, 52) - .6 * c - .2 * pits) + .10 * fine, .06)
    # 6 lime plaster: the sweep of the trowel, fine cracks, patches where the coat beneath looks through, rain below the eaves
    a = tn(4, 4, 4, 61); sw = np.sin((X * .9 + Y * .35) * .10 + 6 * tn(4, 4, 2, 62)); v = 1.0 + .10 * (a - .5) + .030 * sw + .05 * (tn(40, 40, 2, 63) - .5) + .035 * (f - .5); c = cracks(9, 20, 90, .35, seed=64); old = step(tn(7, 7, 4, 65), .66, .70); run = step(tn(3, 60, 2, 66), .62, .84); col = v[..., None] * mixc(one * [1.0, .995, .97], [1.03, .97, .86], step(tn(5, 5, 3, 67), .48, .76)); col = np.where((c > 0)[..., None], col * .80, col); col = mixc(col, np.array([.93, .84, .68]) * v[..., None], old * .60); col = mixc(col, np.array([.80, .77, .70]) * v[..., None], run * .22); L[6] = pack(col, up(.45 * a + .10 * sw - .5 * c - .55 * old) + .16 * fine + .05 * ff, .02)
    # 7 sawn boards: pale, knots
    g, fi = tn(30, 3, 2, 71), tn(110, 5, 1, 72); kn = np.zeros((N, N)); ring_ = kn.copy()
    for _ in range(9): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .55, ((Y - cy + N / 2) % N - N / 2) * 1.4); kn = np.maximum(kn, d < 2.2); ring_ = np.maximum(ring_, (d < 6) * (.5 + .5 * np.sin(d * 2.2)))
    v = .98 + .24 * (g - .5) + .16 * (fi - .5) + .16 * (tn(6, 2, 3, 73) - .5) + .05 * (f - .5) - .12 * ring_; v = np.where(kn > 0, v * .52, v); L[7] = pack(v[..., None] * mixc(one * [1.04, 1.0, .92], [.97, 1.0, 1.05], step(tn(6, 2, 3, 74), .46, .70)), up(.35 * g + .22 * fi - .4 * kn) + .14 * fine, .06)
    # 8 cobbles: round heads of pale stone set close in earth, polished by wheels
    col, h, _ = stones(330, 81, f, rgb("#bfb6a2"), .20, .07); L[8] = pack(col, h + .20 * fine, up(np.clip(h[::2, ::2] * .10, 0, .20)))
    # 9 brass and gilt
    v = .92 + .30 * (tn(9, 9, 3, 91) - .5) + .10 * (f - .5); pa = step(tn(12, 12, 3, 92), .60, .74); L[9] = pack(mixc(v[..., None] * one, v[..., None] * [.70, .86, .85], pa * .5), up(.25 * tn(18, 18, 2, 93)) + .12 * fine, .90 * (1 - .5 * pa))
    # 10 glass or oiled paper with a flame behind it
    v = .97 + .12 * (tn(9, 9, 2, 101) - .5) + .06 * (f - .5); L[10] = pack(v, .1 * fine, .5)
    # 11 river boulder: broken faces, lichen, moss
    v, col, pits = lime(111, .96, .7); c = cracks(16, 14, 60, .22, seed=116); lich = (tn(13, 13, 3, 117) > .66) & (f > .25); col = np.where((c > 0)[..., None], col * .60, col); col = np.where(lich[..., None], np.array([1.04, 1.06, .82]) * v[..., None], col); moss = step(tn(6, 6, 4, 119), .56, .70) * (f > .18); col = mixc(col, np.array([.56, .72, .34]) * v[..., None], moss * .75); L[11] = pack(col, up(.75 * tn(9, 9, 3, 118) + .4 * tn(26, 26, 2, 112) - 1.0 * c + .3 * moss) + .35 * fine + .08 * ff, .05, 1.15)
    # 12 burnt clay: sand marks, soot, pale lichen; every tile takes its own piece of it
    g = tn(18, 40, 2, 121); v = .97 + .20 * (g - .5) + .16 * (tn(6, 6, 3, 122) - .5) + .10 * (f - .5); hue = tn(7, 7, 3, 123); col = v[..., None] * mixc(mixc(one, [1.10, 1.02, .86], step(hue, .52, .76)), [.86, .88, .98], step(1 - hue, .56, .80)); lich = (tn(24, 24, 3, 124) > .74) & (f > .35); col = np.where(lich[..., None], np.array([1.06, 1.30, 1.36]) * v[..., None] * .92, col); L[12] = pack(col, up(.35 * g + .3 * tn(40, 40, 1, 125)) + .16 * fine, .05)
    # 13 thatch, hay, sheaves: straws that hang down (v)
    g = tn(4, 90, 2, 131); v = .92 + .56 * (g - .5) + .22 * (tn(9, 40, 2, 132) - .5) + .10 * (f - .5); L[13] = pack(v[..., None] * mixc(one * [1.05, 1.0, .88], [.95, 1.0, 1.04], step(tn(6, 6, 3, 133), .5, .75)), up(1.1 * g) + .1 * fine, .0)
    # 14 plaited straw, rope, baskets, wattle
    a, b = (X // 4) % 2, (Y // 4) % 2; wv = np.where(a == b, np.sin((Y % 4 + .5) / 4 * np.pi), np.sin((X % 4 + .5) / 4 * np.pi)); v = .74 + .38 * wv + .16 * (f - .5) + .20 * (tn(20, 20, 2, 141) - .5); L[14] = pack(v[..., None] * mixc(one, [1.08, 1.0, .82], step(tn(14, 14, 2, 142), .4, .7)), up(.8 * wv) + .1 * fine, .03)
    # 15 sackcloth
    wv = ((X + Y) % 2) * .07 + ((X % 2) * .04); v = .95 + wv + .20 * (tn(7, 7, 3, 151) - .5) + .05 * (f - .5); L[15] = pack(v, .9 * tn(6, 6, 3, 151, F) + .10 * ((XF + YF) % 2), .0)
    # 16 leaded panes: small lozenges; the shader puts light behind the glass (height = glass)
    p = 10; a, b = (X + Y) % p, (X - Y) % p; lead = (a < 2) | (b < 2); v = np.where(lead, .30, .86 + .22 * Q.random((60, 60))[((X + Y) // p) % 60, ((X - Y) // p) % 60]); L[16] = pack(v, up(np.where(lead, .8, -.2 + .15 * tn(30, 30, 1, 161))), np.where(lead, .3, .8)); L[16][0][..., 3] = up(np.where(lead, 1.0, .10 + .08 * f))
    # 17 the side of a standing field: stalks below, a fringe of ears on top (v runs down from the ears, 1 m)
    g = tn(3, 128, 2, 171); v = .70 + .75 * (g - .5) + .18 * (f - .5); col = v[..., None] * mixc(one * [1.02, 1.0, .82], [.92, 1.0, .80], step(tn(4, 20, 2, 172), .5, .8)); L[17] = pack(col, up(1.2 * g) + .1 * fine, .0)
    # 18 the top of a standing field, seen from afar: ears in drills, dark gaps between them
    g = tn(90, 90, 1, 181); rows = .5 + .5 * np.cos(X / N * 2 * np.pi * 16 + 1.6 * (tn(6, 6, 3, 182) - .5)); v = .74 + .30 * rows + .42 * (g - .5) + .14 * (f - .5); v = np.where((g > .74) & (f > .4), v * 1.22, v); L[18] = pack(v[..., None] * mixc(one * [1.03, 1.0, .84], [1.10, .98, .72], step(tn(5, 5, 3, 183), .45, .7)), up(.8 * rows + .7 * g) + .1 * fine, .0)
    # 19 bark of a linden: long furrows that flow into each other
    g = np.abs(np.sin((X * 1.0 + 26 * (tn(3, 5, 3, 191) - .5)) * 2 * np.pi / 13)); e = np.clip(g * 1.5, 0, 1); v = .56 + .50 * e + .16 * (tn(20, 60, 2, 193) - .5) + .10 * (f - .5); moss = step(tn(5, 5, 3, 194), .56, .74); L[19] = pack(mixc(v[..., None] * mixc(one, [1.08, .98, .88], step(tn(4, 8, 2, 192), .4, .8)), np.array([.80, 1.0, .56]) * v[..., None], moss * .45), up(1.6 * e) + .3 * fine, .0)
    # 20 river pebbles of every size and colour
    col, h, w = stones(900, 201, f, rgb("#b9ae98"), .34, .16, big=60); L[20] = pack(col, h * .8 + .16 * fine, .05)
    # 21 brown earth: crumbs, small stones, straws
    g = tn(60, 60, 2, 211); v = .92 + .44 * (g - .5) + .30 * (tn(8, 8, 3, 212) - .5) + .14 * (f - .5); st = (tn(90, 90, 1, 213) > .90) & (f > .3); col = v[..., None] * mixc(one, [1.10, 1.0, .86], step(tn(9, 9, 3, 214), .5, .75)); col = np.where(st[..., None], np.array([1.45, 1.42, 1.34]), col); L[21] = pack(col, up(.9 * g + .5 * st) + .3 * fine, .02)
    # 22 loose hay: thousands of single stems, one over the other
    r = np.random.default_rng(221); v = np.full((N, N), .55); h = np.zeros((N, N)); m = 7000; big = tn(5, 5, 3, 222)
    for x, y, a, l, b, q in zip(r.uniform(0, N, m), r.uniform(0, N, m), r.normal(1.571, .62, m), r.uniform(9, 26, m), r.uniform(.66, 1.34, m), np.linspace(.2, 1, m)):
        t = np.arange(0, l, .7); k = .012 * r.normal(); i, j = (y + np.sin(a + k * t) * t).astype(int) % N, (x + np.cos(a + k * t) * t).astype(int) % N; v[i, j] = b * (.62 + .38 * q); h[i, j] = q * (.6 + .4 * b)
    v *= .86 + .34 * big; L[22] = pack(v[..., None] * mixc(one * [1.04, 1.0, .84], [.96, 1.0, .92], step(tn(6, 6, 3, 223), .5, .75)), up(1.3 * h) + .1 * fine, .0)
    return np.stack([l[0] for l in L]), np.stack([l[1] for l in L])


def stones(k, seed, f, base, spread, hue, big=0):
    """A seamless picture of rounded stones: colour (1 = the tint `base`), height in cm at twice the resolution, number of each stone."""
    r = np.random.default_rng(seed); p = r.random((k, 2)) * N
    if big:                                                                       # a few large ones push the small ones aside
        b = r.random((big, 2)) * N; dd = np.min([np.hypot((p[:, 0] - x + N / 2) % N - N / 2, (p[:, 1] - y + N / 2) % N - N / 2) for x, y in b], 0); p = np.concatenate([p[dd > 11], b])
    for _ in range(3):                                                            # they settle
        d1, d2, w = cells(len(p), seed, pts=p); Y, X = np.mgrid[0:N, 0:N] + .5
        for a, G in ((0, X), (1, Y)): o = (G - p[w, a] + N / 2) % N - N / 2; s = np.bincount(w.ravel(), o.ravel(), len(p)); n = np.maximum(np.bincount(w.ravel(), minlength=len(p)), 1); p[:, a] = (p[:, a] + .8 * s / n) % N
    d1, d2, w = cells(len(p), seed, pts=p); e = d2 - d1; c = 1 + r.uniform(-spread, spread, len(p))[:, None] + hue * r.normal(0, .6, len(p))[:, None] * np.array([1.0, .15, -1.0]) + hue * .5 * r.normal(0, .5, len(p))[:, None] * np.array([.9, -.9, .2]); dome = np.clip(e / np.maximum(np.percentile(e, 70), 1), 0, 1) ** .6; gap = e < 1.6; Y, X = np.mgrid[0:N, 0:N]; dx, dy = (X - p[w, 0] + N / 2) % N - N / 2, (Y - p[w, 1] + N / 2) % N - N / 2; lit = np.clip(1 - .020 * (dx * .4 + dy * .9), .84, 1.14)
    v = (.80 + .24 * dome) * lit + .10 * (f - .5) + .10 * (tn(40, 40, 2, seed + 7) - .5); col = c[w] * v[..., None]; earth = np.array([.46, .40, .30]) / base * .95; col = np.where(gap[..., None], earth * (.85 + .4 * f[..., None]), col); h = blur_wrap(up(np.where(gap, -.9, dome * 1.3)), .9); return col, h, w


def turf():
    """Grass from above, 19 m, drawn blade by blade; the blades lean away from the camera, so they seem to stand."""
    n = 1024; r = np.random.default_rng(220); lum = .74 + .20 * (tn(9, 9, 4, 221, n) - .5); hue = .5 + .55 * (tn(7, 7, 4, 222, n) - .5) + .10 * (tn(60, 60, 1, 223, n) - .5); thin = tn(16, 16, 4, 224, n); h = np.zeros((n, n)); m = 52000; x, y = r.uniform(0, n, m), r.uniform(0, n, m); order = np.argsort(y); x, y = x[order], y[order]; dens = thin[y.astype(int), x.astype(int)]; keep = r.random(m) < np.clip((dens - .26) * 3.2, .10, 1); x, y = x[keep], y[keep]; m = len(x)
    L = r.uniform(3, 8, m) * np.clip(dens[keep] * 1.8, .7, 1.3); a = r.normal(.5236, .42, m); b = r.uniform(.72, 1.30, m); g = r.normal(0, .13, m); big = tn(20, 20, 2, 225, n)[y.astype(int), x.astype(int)]; b *= .80 + .45 * big
    for t in np.linspace(0, 1, 9):                                               # from the foot to the tip, tips are light
        i, j = (y - np.cos(a) * L * t).astype(int) % n, (x + np.sin(a) * L * t * (1 + .5 * t)).astype(int) % n; lum[i, j] = b * (.50 + .62 * t); hue[i, j] = np.clip(.42 + g + .16 * t, 0, 1); h[i, j] = t * L / 6
    for k in range(900):                                                         # clover, daisies, buttercups keep to patches (hue 1 marks a petal)
        cx, cy = r.uniform(0, n, 2); q = r.random()
        if q < .72: q_ = r.integers(2, 6); [(lum.__setitem__(((int(cy + dy)) % n, int(cx + dx) % n), .66 + .25 * r.random()), hue.__setitem__(((int(cy + dy)) % n, int(cx + dx) % n), .16)) for _ in range(q_ * 3) for dx, dy in [r.normal(0, 3.4, 2)]]
    hs = blur_wrap(h, .8) + 1.6 * tn(26, 26, 3, 226, n); sx, sy = np.roll(hs, 1, 1) - np.roll(hs, -1, 1), np.roll(hs, 1, 0) - np.roll(hs, -1, 0); return np.stack([np.clip(lum / 1.5, 0, 1), np.clip(hue, 0, 1), np.clip(.5 + sx * .42, 0, 1), np.clip(.5 + sy * .42, 0, 1)], -1)


def noise():
    """One seamless sheet for everything that drifts: r soft clouds, g a net of fine lines, b and a slopes of small waves."""
    r = np.random.default_rng(160); Y, X = np.mgrid[0:F, 0:F] / F; soft = tn(5, 5, 5, 161, F, .52); soft = (soft - soft.mean()) / soft.std() * .16 + .5
    wx, wy = (tn(6, 6, 3, 162, F) - .5) * 30, (tn(6, 6, 3, 163, F) - .5) * 30; d1, d2, _ = cells(110, 164, F); e = d2 - d1; e = sample(np.pad(e, 40, mode="wrap"), 40 + Y * F + wy, 40 + X * F + wx); web = np.exp(-(e / 3.6) ** 2) * .75 + np.exp(-(e / 10) ** 2) * .25
    H_ = np.zeros((F, F))
    for _ in range(90):
        k = np.exp(r.uniform(np.log(3), np.log(34))); a = r.normal(1.15, .75); kx, ky = int(round(k * np.cos(a))), int(round(k * np.sin(a))); q = np.hypot(kx, ky)
        if q < 2: continue
        H_ += q ** -1.45 * np.sin(2 * np.pi * (kx * X + ky * Y) + r.uniform(0, 6.28) + .7 * (soft - .5) * 6)
    H_ = (H_ - H_.mean()) / H_.std(); H_ = H_ + .15 * (H_ ** 2 - 1); sx, sy = np.roll(H_, 1, 1) - np.roll(H_, -1, 1), np.roll(H_, 1, 0) - np.roll(H_, -1, 0); sc = .16 / np.sqrt((sx ** 2 + sy ** 2).mean() / 2); return np.stack([np.clip(soft, 0, 1), np.clip(web, 0, 1), np.clip(.5 + sx * sc, 0, 1), np.clip(.5 + sy * sc, 0, 1)], -1)


# --- the painting on the board -------------------------------------------------------------------------------------------------------------
PX, X0, Z0, NX, NZ = 54, -5.0, -5.0, 34 * 54, 28 * 54


def floor():
    """rgb + how much of it covers the grass; slope x, slope z, trodden and polished, height."""
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = flat(X, Z); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX)); h = np.zeros((NZ, NX)); hard = np.zeros((NZ, NX)); r = np.random.default_rng(6)
    n1, n2, n3, sp = fbm(P * .8, 3, 1), fbm(P * 3.1, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); S = np.full((NZ, NX), " "); on = (X >= 0) & (X < W) & (Z >= 0) & (Z < H); grid = np.array([list(t) for t in ROWS]); S[on] = grid[Z[on].astype(int), X[on].astype(int)]; isin = lambda s: np.isin(S, list(s)); paved = isin("=DkpA") | isin("BabCcd")
    EARTH, DAMP, COB, MUD = rgb("#9a7e57"), rgb("#6d5a41"), rgb("#bdb4a0"), rgb("#7d6d52")

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c); col[:] = b * (1 - t) + c * t; a[:] = np.clip(np.maximum(a, k), 0, 1)

    def pebbles(k, seed, sx=1.0):
        """Rounded stones over the whole sheet, cheap: points on a jittered grid of k per metre. Returns edge distance (cells), number, offset to the middle."""
        q = np.random.default_rng(seed); gx, gz = X * k * sx, Z * k; i, j = np.floor(gx).astype(int), np.floor(gz).astype(int); d1 = np.full(X.shape, 9.0); d2 = d1.copy(); w = np.zeros(X.shape, int); ox, oz = d1 * 0, d1 * 0; J = q.random((2, 509))
        for a_ in (-1, 0, 1):
            for b_ in (-1, 0, 1):
                id_ = ((i + a_) * 73856093 ^ (j + b_) * 19349663) & 0xffff; px, pz = i + a_ + .14 + .72 * J[0][id_ % 509], j + b_ + .14 + .72 * J[1][(id_ // 7) % 509]; dx, dz = gx - px, gz - pz; d = np.hypot(dx, dz); m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); w = np.where(m, id_, w); ox, oz = np.where(m, dx, ox), np.where(m, dz, oz); d1 = np.where(m, d, d1)
        return d2 - d1, w, ox, oz
    tint = lambda w, sd, s, hu: (1 + s * (np.random.default_rng(sd).random(1021)[w % 1021] * 2 - 1))[..., None] * (1 + hu * np.random.default_rng(sd + 1).normal(0, .6, 1021)[w % 1021][..., None] * np.array([1.0, .15, -1.0]) + hu * .5 * np.random.default_rng(sd + 2).normal(0, .5, 1021)[w % 1021][..., None] * np.array([.9, -.9, .2]))
    # fields: dark crumbs of earth, drills that show where nothing hides them
    C = land.crop(X, Z); wheat = isin("wW") | ((C > 0) & ~on)
    for i, (kind, _, deg) in enumerate(land.FIELDS):
        m = C == i + 1
        if not m.any(): continue
        t = np.radians(deg); u = X * np.sin(t) - Z * np.cos(t); row = .5 + .5 * np.cos(u * 2 * np.pi / .25 + 2.2 * (n2 - .5)); c = (rgb("#8d7149") if kind != "green" else rgb("#7f8a4a")) * (.62 + (.30 if kind != "green" else .12) * row + .30 * (n3 - .5) + .10 * (sp - .5))[..., None]; put(m & (land.rim(land.FIELDS[i][1], X, Z) > .05 + .25 * n2), c, .97); h += (.8 if kind != "green" else .15) * row * m
    # paths where feet have worn the grass away
    k = land.way(X, Z); r_ = land.road(X, Z); w_ = np.clip(k * 1.3 + (n2 - .5) * 1.0 * (k > .02) - .12, 0, 1) * ~paved * (r_ < .5); put(w_ > .04, EARTH * (.82 + .30 * n3 + .10 * (sp - .5))[..., None], .94 * w_); hard = np.maximum(hard, .4 * w_); h -= .5 * w_ * (n2 - .2)
    # 街道: cobbles in earth, two smooth ruts, grass at the rim
    e, w, ox, oz = pebbles(4.9, 11); rim_ = np.clip(r_ * 1.5 + (n2 - .5) * .9 * (r_ < .9) - .30, 0, 1); lane = np.zeros(X.shape); lz = np.interp(X, [p[0] for p in land.ROAD], [p[1] for p in land.ROAD]); [np.maximum(lane, np.exp(-((Z - lz - q) / .11) ** 2) * (X < 5.2), out=lane) for q in (-.42, .42)]
    dome = np.clip(e / .42, 0, 1) ** .6; gap = e < .085; c = COB * tint(w, 5, .15, .05) * ((.80 + .26 * dome) * np.clip(1 - .22 * (ox * .4 + oz * .9), .84, 1.14) + .10 * (sp - .5) + .10 * (n3 - .5))[..., None]; c = np.where(gap[..., None], EARTH * .66 * (.85 + .4 * n3[..., None]), c); lost = (np.random.default_rng(9).random(1021)[w % 1021] < .07) | ((n1 > .66) & (n2 > .5)); c = np.where((lost & (r_ > .2))[..., None], EARTH * (.80 + .3 * n3)[..., None], c); m = rim_ > .25 + .5 * np.random.default_rng(10).random(1021)[w % 1021] * (r_ < .85); put(m & ~paved, c, .98); h += np.where(m & ~paved, np.where(gap | lost, -.8, dome * 1.5), 0) * (1 - .5 * lane); hard = np.maximum(hard, m * ~gap * ~lost * (.30 + .5 * lane) * ~paved)
    # the river: pebbles of every size, wet sand, weed in the deep
    s = land.shore(X, Z); y = land.wild(X, Z); wet = np.clip((.95 - s + (n2 - .5) * 1.1) / .55, 0, 1) * (y < .10) * ~paved * ~((X > 15) & (Z < land.BZ0)); wet = np.maximum(wet, (s < .05) * 1.0)
    e1, w1, o1, q1 = pebbles(5.2, 21); e2, w2, o2, q2 = pebbles(11.0, 22); big_ = np.random.default_rng(12).random(1021)[w1 % 1021] < .42 + .4 * (n1 - .5); dome = np.where(big_, np.clip(e1 / .5, 0, 1) ** .6, np.clip(e2 / .5, 0, 1) ** .6); gap = np.where(big_, e1 < .07, e2 < .13); PEB = rgb("#a89f8a"); c = np.where(big_[..., None], tint(w1, 31, .26, .09), tint(w2, 33, .30, .10)) * PEB * ((.76 + .28 * dome) * np.clip(1 - .24 * np.where(big_, o1 * .4 + q1 * .9, o2 * .4 + q2 * .9), .82, 1.16) + .08 * (sp - .5))[..., None]; c = np.where(gap[..., None], MUD * (.75 + .4 * n3)[..., None], c); deep = np.clip((-.60 - y) / .5, 0, 1); weed = np.clip((n1 - .50) * 5, 0, 1) * np.clip((-.45 - y) * 3, 0, 1); c = c * (1 - .42 * deep[..., None]); c = c * (1 - .55 * weed[..., None]) + rgb("#5d6b38") * (.6 + .6 * n3[..., None]) * .55 * weed[..., None]
    sand = np.clip((n1 - .52) * 5, 0, 1) * np.clip(1 - np.abs(s - .1) / .8, 0, 1); c = c * (1 - .8 * sand[..., None]) + rgb("#c2ad82") * (.86 + .2 * n3[..., None]) * .8 * sand[..., None]; put(wet > .04, c, np.clip(wet * 1.4 + (n3 - .5) * .8 * (wet < .9), 0, 1)); h += np.where(wet > .5, np.where(gap, -.6, dome * (1.6 * big_ + .6)), 0)
    # what lies on the paving of the town: dust in the joints, straw from the carts, damp at the well and the mill
    dust = np.clip((n2 - .46) * 3.0 + (n1 - .5) * 1.6 + (n3 - .5) * .9 - .10, 0, 1) * paved; put(dust > .05, EARTH * 1.12 * (.9 + .2 * n3)[..., None], .42 * dust); jt = np.minimum(np.abs(X * 2 - np.round(X * 2)), np.abs(Z * 2 - np.round(Z * 2))) / 2; g_ = np.clip((.030 - jt) * 40, 0, 1) * (n1 > .52) * (n2 > .42) * paved * ~isin("BabCcdk"); put(g_ > .1, rgb("#6f8a3e") * (.7 + .5 * n3)[..., None], .85 * g_)
    for x, z, q in ((22.5, 10.5, 1.15), (15.2, 6.2, .8)): d = np.hypot(X - x, Z - z); k = np.clip(1.2 - d / q + (n2 - .5) * .8, 0, 1) * paved; put(k > .05, DAMP * (.9 + .2 * n3)[..., None], .5 * k); hard = np.maximum(hard, .9 * k)

    def litter(cx, cz, rx_, rz_, c, m, lo=2, hi=6):
        for _ in range(m):
            x, z = cx + r.normal(0, rx_), cz + r.normal(0, rz_); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
            if not (8 < i0 < NX - 9 and 8 < j0 < NZ - 9) or y[j0, i0] < -.25: continue
            q = r.uniform(0, 6.28)
            for t in range(r.integers(lo, hi)): i_, j_ = int(i0 + np.cos(q) * t), int(j0 + np.sin(q) * t * .8); col[j_, i_] = c * r.uniform(.75, 1.15); a[j_, i_] = .94
    STRAW = rgb("#d6b45f"); [litter(x, z, p, q, STRAW, m) for x, z, p, q, m in ((21.5, 5.4, .9, .5, 220), (16.6, 6.4, .7, .4, 120), (3.0, 10.6, .6, .5, 130), (20.4, 11.8, .5, .9, 150), (2.0, 9.0, 2.4, .5, 150), (20.5, 15, .3, 2.4, 160), (5.2, 13.6, .3, 2.4, 160))]
    # flowers in the grass: they stand together, never alone
    free = (a < .3) & (y > -.12); P_, WH, YE, BL = rgb("#d5462c"), rgb("#f6f2e4"), rgb("#f0c738"), rgb("#6f86d6")
    for _ in range(230):
        cx, cz = r.uniform(X0, X0 + NX / PX), r.uniform(Z0, Z0 + NZ / PX); c = [WH, YE, WH, BL, P_][r.integers(0, 5)]
        for _ in range(r.integers(5, 22)):
            x, z = cx + r.normal(0, .42), cz + r.normal(0, .36); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
            if 3 < i0 < NX - 4 and 3 < j0 < NZ - 4 and free[j0, i0]:
                for dx, dz in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1))[:r.integers(2, 6)]: col[j0 + dz, i0 + dx] = c * r.uniform(.86, 1.06); a[j0 + dz, i0 + dx] = .95
                if c is WH: col[j0, i0] = YE
                col[j0 + 2, i0] = rgb("#4c6a2a"); a[j0 + 2, i0] = .6
    # a thin broken line round every open tile, so that grass and gravel can be counted like paving
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z))); put((jt < .5 / PX + .001) & isin("wW"), rgb("#4d3c24"), .16)
    h += .45 * (n3 - .5) + .5 * (n2 - .5)
    return np.concatenate([col, a[..., None]], -1), np.stack([np.clip(.5 - np.gradient(h, axis=1) * PX / 100 * .5, 0, 1), np.clip(.5 - np.gradient(h, axis=0) * PX / 100 * .5, 0, 1), np.clip(hard, 0, 1), np.clip(.5 + h * .2, 0, 1)], -1)


if __name__ == "__main__":
    from PIL import Image
    import sys, time
    from concurrent.futures import ProcessPoolExecutor
    t = time.time(); pool = ProcessPoolExecutor(3); fa, fb, fc = pool.submit(layers), pool.submit(turf), pool.submit(floor); A, B = fa.result(); l = np.array([-.45, -.55, .70]); im = []
    T = ["#c9c3b2", "#c3bba8", "#6b4f38", "#5a5e66", "#2f5d3a", "#d6d0c0", "#efe6d2", "#b08c5e", "#bfb6a2", "#d9a548", "#ffc873", "#a9a592", "#a8513a", "#c9a55a", "#b9945e", "#c4ae84", "#7a7050", "#d9b24c", "#d9b24c", "#6f5c48", "#b9ae98", "#8d7149"]
    for a, b, h in zip(A, B, T): sx, sy = (b[..., 0] - .5) * 4, (b[..., 1] - .5) * 4; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(a[..., :3] * 1.5 * rgb(h) * (.35 + .65 * lit[..., None]), 0, 1))
    im += [im[0] * 0] * 2; Image.fromarray((np.concatenate([np.concatenate(im[i * 6:i * 6 + 6], 1) for i in range(4)], 0)[::2, ::2] * 255).astype("u1")).save(sys.argv[1] + "skin.png")
    g = fb.result(); c = g[..., :1] * 1.5 * (rgb("#8a9a3e") * (1 - g[..., 1:2]) + rgb("#5f8a46") * g[..., 1:2]) * 1.1; Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "turf.png")
    q, rel = fc.result(); x, z = np.meshgrid(np.arange(NX) % 1024, np.arange(NZ) % 1024); base = np.clip(c, 0, 1)[z, x]; o = base * (1 - q[..., 3:]) + q[..., :3] * q[..., 3:]; Image.fromarray((np.clip(o, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "floor.png"); print(round(time.time() - t, 1))
