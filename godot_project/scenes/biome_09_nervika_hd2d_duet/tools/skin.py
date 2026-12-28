"""The skins of all solid materials and the painting on the ground. Colours are drawn in pixels as large as those of the figures (54 per
metre), the relief under them is twice as fine: crisp full-HD shapes and light, pixel-art skin.
layers()   20 materials: colour (rgb, 170 = the tint itself) + height, and slope u, slope v, gloss, cavity
snow()     one sheet for all snow: slope x, slope z of what the wind carves, grains, height
ice()      one sheet for all lake ice: long cracks, veins that froze shut, bubbles, white ice
noise()    one sheet for everything that drifts: soft clouds, net of light, slope x, slope z of small waves
floor()    the painting on the board: trodden paths, sledge tracks, footprints, straw and chips, soot, slush at the fire"""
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
    L = [None] * 20; f = Q.random((N, N)); ff = Q.random((F, F)); Y, X = np.mgrid[0:N, 0:N]; YF, XF = np.mgrid[0:F, 0:F]; fine = tn(64, 64, 2, 900, F); one = np.ones((N, N, 3))
    warm, cool = np.array([1.05, 1.0, .93]), np.array([.985, 1.0, 1.025]); rosy = np.array([1.05, .985, .95])

    def granite(seed, dark=.22, lum=1.0):
        """Crystals of pale feldspar, grey quartz and black mica, each one or two pixels large."""
        g1, g2 = tn(150, 150, 1, seed), tn(140, 140, 1, seed + 1); v = lum + .16 * (tn(5, 5, 3, seed + 2) - .5) + .08 * (tn(24, 24, 2, seed + 3) - .5) + .12 * (g1 - .5) + .10 * (f - .5); mica = (g2 > .74) & (f > .50); pale = (g1 > .74) & (f > .35); v = np.where(mica, v * (1 - dark * .30), v); v = np.where(pale, v * 1.08, v); pink = step(tn(7, 7, 3, seed + 4), .54, .80)[..., None] * .55; return v, v[..., None] * (cool * (1 - pink) + rosy * pink), mica
    # 0 granite, hewn: a rough face with chisel marks, darker where water ran
    v, col, mica = granite(1); c = cracks(5, 12, 40, seed=5); col = np.where((c > 0)[..., None], col * .66, col); chis = np.sin((XF * 1.1 + YF * 1.9) * .26 + 7 * tn(6, 6, 2, 7, F)) * step(tn(7, 7, 2, 8, F), .35, .6); L[0] = pack(col, up(.45 * tn(22, 22, 2, 3) + .5 * tn(6, 6, 3, 2) - .15 * mica - .8 * c) + .14 * chis + .30 * fine + .06 * ff, .05)
    # 1 granite paving: worn, a little ice in the hollows
    v, col, mica = granite(11, .16); col = col * .5 + v[..., None] * .5; big = tn(5, 5, 3, 16); c = cracks(6, 16, 60, .3, seed=13); col = np.where((c > 0)[..., None], col * .62, col); L[1] = pack(col, up(.45 * big + .2 * tn(24, 24, 2, 12) - .25 * mica - .7 * c) + .12 * fine, .10 + .30 * step(.5 - big, .02, .20))
    # 2 timber, grey and brown: grain along u, cracks, silver where frost has worked
    g, s = tn(44, 4, 2, 21), tn(12, 2, 2, 22); fi = tn(110, 5, 1, 24); kn = np.zeros((N, N))
    for _ in range(12): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .5, ((Y - cy + N / 2) % N - N / 2) * 1.6); g = np.where(d < 7, .5 + .5 * np.sin(d * 1.7), g); kn = np.maximum(kn, d < 2)
    c = cracks(26, 20, 80, .05, seed=23, drift=0.0); v = .94 + .42 * (g - .5) + .26 * (s - .5) + .22 * (fi - .5) + .06 * (f - .5); v = np.where(g < .24, v * .70, v); v = np.where(c > 0, v * .42, v); v = np.where(kn > 0, v * .55, v); gr = step(tn(8, 2, 3, 25), .48, .70); col = v[..., None] * (np.array([1.06, .99, .92]) * (1 - gr[..., None]) + np.array([.96, 1.0, 1.05]) * 1.08 * gr[..., None]); L[2] = pack(col, up(.45 * g + .30 * fi - 1.1 * c - .4 * kn) + .22 * tn(220, 9, 1, 26, F), .05, 1.1)
    # 3 wrought iron: hammered, dark, rust in the hollows
    d1, d2, w = cells(420, 31); dent = np.clip(d1 / 7, 0, 1); pa = step(tn(9, 9, 3, 34), .56, .74); v = .90 + .26 * (tn(8, 8, 3, 33) - .5) + .24 * dent + .08 * (f - .5); col = mixc(v[..., None] * one, v[..., None] * [1.9, 1.05, .62], pa * .60); L[3] = pack(col, up(dent * .5) + .15 * fine, .62 * (1 - .7 * pa))
    # 4 painted wood: boards in blue or red ochre, chipped
    g, fi = tn(36, 3, 2, 41), tn(100, 4, 1, 45); worn = step(tn(16, 6, 4, 43), .62, .70) * (f > .22); fade = tn(4, 2, 3, 46); v = .98 + .20 * (g - .5) + .14 * (fi - .5) + .20 * (fade - .5); col = v[..., None] * one; col = mixc(col, np.array([1.45, 1.20, 1.00]) * (v * .74)[..., None], worn * .80); L[4] = pack(col, up(.35 * g + .22 * fi - .5 * worn) + .10 * fine, .16 * (1 - worn))
    # 5 dressed granite for corners, rings and ledges: finer grain, sawn
    v, col, mica = granite(51, .16, 1.0); c = cracks(5, 10, 40, seed=53); col = np.where((c > 0)[..., None], col * .74, col); L[5] = pack(col, up(.25 * tn(5, 5, 3, 51) + .2 * tn(26, 26, 2, 52) - .6 * c - .12 * mica) + .10 * fine, .10)
    # 6 logs under tar: long grain, deep checks that open along the middle
    g, s = tn(60, 3, 2, 61), tn(14, 2, 3, 62); fi = tn(120, 6, 1, 63); c = cracks(34, 30, 120, .03, seed=64, drift=0.0); v = .95 + .46 * (g - .5) + .32 * (s - .5) + .18 * (fi - .5) + .06 * (f - .5); v = np.where(c > 0, v * .34, v); v = np.where((np.roll(c, 1, 0) > 0) & (c == 0), v * 1.16, v); gr = step(tn(7, 2, 3, 65), .50, .74)[..., None]; L[6] = pack(v[..., None] * (np.array([1.05, .99, .93]) * (1 - gr) + np.array([1.05, 1.06, 1.10]) * 1.10 * gr), up(.5 * g + .3 * fi - 1.5 * c) + .2 * tn(230, 8, 1, 66, F), .14, 1.15)
    # 7 sawn boards of birch and pine: pale, knots
    g, fi = tn(30, 3, 2, 71), tn(110, 5, 1, 72); kn = np.zeros((N, N)); ring_ = kn.copy()
    for _ in range(9): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .55, ((Y - cy + N / 2) % N - N / 2) * 1.4); kn = np.maximum(kn, d < 2.2); ring_ = np.maximum(ring_, (d < 6) * (.5 + .5 * np.sin(d * 2.2)))
    v = .98 + .24 * (g - .5) + .16 * (fi - .5) + .16 * (tn(6, 2, 3, 73) - .5) + .05 * (f - .5) - .12 * ring_; v = np.where(kn > 0, v * .52, v); L[7] = pack(v[..., None] * mixc(one * [1.04, 1.0, .92], [.97, 1.0, 1.05], step(tn(6, 2, 3, 74), .46, .70)), up(.35 * g + .22 * fi - .4 * kn) + .14 * fine, .06)
    # 8 woven blanket: a full picture, 2.37 m wide and repeating; the tint should stay near white
    L[8] = blanket(f)
    # 9 brass and gilt
    v = .92 + .30 * (tn(9, 9, 3, 91) - .5) + .10 * (f - .5); pa = step(tn(12, 12, 3, 92), .60, .74); L[9] = pack(mixc(v[..., None] * one, v[..., None] * [.70, .86, .85], pa * .5), up(.25 * tn(18, 18, 2, 93)) + .12 * fine, .90 * (1 - .5 * pa))
    # 10 glass or oiled paper with a flame behind it
    v = .97 + .12 * (tn(9, 9, 2, 101) - .5) + .06 * (f - .5); L[10] = pack(v, .1 * fine, .5)
    # 11 granite boulder: broken faces, lichen
    v, col, mica = granite(111, .30); c = cracks(16, 14, 60, .22, seed=116); lich = (tn(13, 13, 3, 117) > .66) & (f > .25); col = np.where((c > 0)[..., None], col * .58, col); col = np.where(lich[..., None], col * [.95, 1.0, .84], col); L[11] = pack(col, up(.75 * tn(9, 9, 3, 118) + .4 * tn(26, 26, 2, 112) - 1.0 * c) + .35 * fine + .08 * ff, .05, 1.15)
    # 12 birch bark: white paper, black eyes and dashes that run round the stem (u round, v up)
    v = 1.0 + .10 * (tn(26, 3, 2, 121) - .5) + .05 * (f - .5); mark = np.zeros((N, N)); r = np.random.default_rng(122)
    for _ in range(150): y, x, l = r.integers(0, N), r.integers(0, N), int(r.exponential(9)) + 2; mark[y, np.arange(x, x + l) % N] = 1; (mark.__setitem__(((y + 1) % N, np.arange(x + 1, x + max(l - 2, 2)) % N), 1) if l > 9 else None)
    for _ in range(16):
        y, x, s_ = r.integers(0, N), r.integers(0, N), r.integers(4, 9)
        for q in range(s_): mark[(y + q) % N, np.arange(x - (s_ - q) - 2, x + (s_ - q) + 3) % N] = 1
    peel = step(tn(18, 5, 3, 123), .62, .74); col = mixc(v[..., None] * one, v[..., None] * [1.0, .86, .72], peel * .6); col = np.where(mark[..., None] > 0, np.array([.20, .19, .20]) * (1 + .5 * f[..., None]), col); L[12] = pack(col, up(.25 * tn(40, 6, 1, 124) - .9 * mark + .3 * peel) + .10 * fine, .05)
    # 13 thatch and hay: straws that hang down (v)
    g = tn(4, 90, 2, 131); v = .90 + .60 * (g - .5) + .22 * (tn(9, 40, 2, 132) - .5) + .10 * (f - .5); L[13] = pack(v[..., None] * mixc(one * [1.05, 1.0, .88], [.95, 1.0, 1.04], step(tn(6, 6, 3, 133), .5, .75)), up(1.1 * g) + .1 * fine, .0)
    # 14 plaited straw, rope, baskets
    a, b = (X // 4) % 2, (Y // 4) % 2; wv = np.where(a == b, np.sin((Y % 4 + .5) / 4 * np.pi), np.sin((X % 4 + .5) / 4 * np.pi)); v = .74 + .38 * wv + .16 * (f - .5) + .20 * (tn(20, 20, 2, 141) - .5); L[14] = pack(v[..., None] * mixc(one, [1.08, 1.0, .82], step(tn(14, 14, 2, 142), .4, .7)), up(.8 * wv) + .1 * fine, .03)
    # 15 sackcloth
    wv = ((X + Y) % 2) * .07 + ((X % 2) * .04); v = .95 + wv + .20 * (tn(7, 7, 3, 151) - .5) + .05 * (f - .5); L[15] = pack(v, .9 * tn(6, 6, 3, 151, F) + .10 * ((XF + YF) % 2), .0)
    # 16 leaded panes: small lozenges, frost creeping in from the lead; the shader puts light behind the glass (height = glass)
    p = 12; a, b = (X + Y) % p, (X - Y) % p; lead = (a < 2) | (b < 2); near = np.minimum(np.minimum(a - 1, p - a), np.minimum(b - 1, p - b)); v = np.where(lead, .22, .92 + .12 * f); L[16] = pack(v, up(np.where(lead, .8, -.2 + .15 * tn(30, 30, 1, 161))), np.where(lead, .3, .7)); L[16][0][..., 3] = up(np.where(lead, 1.0, .10 + .10 * (near < 2) + .08 * f))
    # 17 snow on roofs and rails: hardly any drawing, only soft lumps and grains
    v = 1.0 + .035 * (tn(7, 7, 3, 171) - .5) + .030 * (tn(40, 40, 1, 172) - .5) + .035 * (f - .5); L[17] = pack(v, 1.3 * tn(9, 9, 3, 173, F) + .35 * tn(40, 40, 2, 174, F) + .12 * ff, .0)
    # 18 slate: split faces, blue grey, some violet, some green
    g = tn(20, 6, 3, 181); v = .95 + .36 * (g - .5) + .14 * (tn(48, 14, 1, 182) - .5) + .10 * (f - .5); hue = tn(8, 8, 3, 183); L[18] = pack(v[..., None] * mixc(mixc(one, [1.07, .98, 1.05], step(hue, .55, .75)), [.94, 1.03, .98], step(1 - hue, .55, .75)), up(.9 * np.round(g * 5) / 5 + .2 * tn(48, 14, 1, 182)) + .12 * fine, .34)
    # 19 bark of spruce and pine: scales
    d1, d2, w = cells(300, 191, sx=1.6, sy=.8); e = np.clip((d2 - d1) / 4, 0, 1); q = np.random.default_rng(192).random(300)[w]; v = .55 + .45 * e + .25 * (q - .5) + .12 * (f - .5); L[19] = pack(v[..., None] * mixc(one, [1.10, .96, .84], step(q, .4, .9)), up(1.4 * e + .4 * q) + .2 * fine, .0)
    return np.stack([l[0] for l in L]), np.stack([l[1] for l in L])


def blanket(f):
    """Wool in deep blue, white, red and gold: rows of eight-petalled roses, pines and small steps between narrow stripes."""
    n = N; Y, X = np.mgrid[0:n, 0:n]; B, W_, R_, G = rgb("#23407f"), rgb("#ece8dc"), rgb("#a8323a"), rgb("#d6a548"); c = np.zeros((n, n, 3)); c[:] = B; y = Y % 64; x = X % 32
    dx, dy = np.abs(x - 15.5), np.abs(y - 19.5); star_ = ((dx < 12) & (dy < 12)) & ((np.abs(dx - dy) < 2.2) | ((dx < 2.2) & (dy < 11)) | ((dy < 2.2) & (dx < 11))) | (dx + dy < 7); c[(y < 40) & star_] = W_; c[(y < 40) & (dx + dy < 3)] = R_
    k = y - 46; tr = (k >= 0) & (k < 12) & (np.abs((X % 16) - 7.5) < 1 + (k % 6)); c[(y >= 42) & (y < 62)] = R_; c[tr] = W_
    for a, col in ((0, G), (1, W_), (40, W_), (41, G), (62, G), (63, W_)): c[y == a] = col
    c = c * (.90 + .16 * f[..., None]) * (1 - .10 * ((Y % 2) == 0))[..., None]; a = np.concatenate([up(np.clip(c[..., i] / 1.5, 0, 1))[..., None] for i in range(3)] + [np.full((F, F, 1), .5)], -1); h = .16 * ((np.mgrid[0:F, 0:F][0] % 4) < 2) + .5 * tn(9, 9, 3, 81, F); return a, pack(np.ones((N, N)), h)[1]


def snow():
    """What wind and frost do to snow, 4 m of it: long low ridges cut by the wind, soft hollows, a crust of grains."""
    n = 1024; a = np.arange(n) / n; X, Y = np.meshgrid(a, a); w1, w2, w3 = tn(3, 3, 4, 201, n) - .5, tn(9, 6, 3, 202, n) - .5, tn(4, 4, 3, 203, n)
    ph = 9 * X + 2 * Y + 3.4 * w1 + 1.2 * w2; t = ph % 1; t = np.where(t < .78, t / .78, (1 - t) / .22); ridge = np.sin(np.clip(t, 0, 1) * np.pi / 2) ** 1.8 * step(w3, .38, .66); h = .55 * ridge + .75 * tn(6, 6, 3, 204, n) + .28 * tn(18, 18, 3, 205, n) + .09 * tn(70, 70, 2, 206, n)
    r = np.random.default_rng(205); g = np.kron(r.random((216, 216)), np.ones((5, 5)))[:n, :n]; sx, sy = np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0); q = 5.5
    return np.stack([np.clip(.5 + sx * q, 0, 1), np.clip(.5 + sy * q, 0, 1), np.clip(.5 + .42 * (g - .5) + .30 * (tn(40, 40, 2, 207, n) - .5), 0, 1), (h - h.min()) / np.ptp(h)], -1)


def ice():
    """Lake ice, 6 m of it: r long cracks that run through, g veins that opened and froze shut, b bubbles in stacks, a white ice."""
    n = 1024; r = np.random.default_rng(211); Y, X = np.mgrid[0:n, 0:n]; warp = lambda a, k, s: sample(np.pad(a, 60, mode="wrap"), 60 + Y + (tn(5, 5, 3, s, n) - .5) * k, 60 + X + (tn(5, 5, 3, s + 1, n) - .5) * k)

    def net(k, seed, width, wob): d1, d2, _ = cells(k, seed, n); e = warp(d2 - d1, wob, seed + 2); return np.exp(-(e / width) ** 2), np.exp(-(e / (width * 5)) ** 2)
    a1, a2 = net(11, 212, 1.5, 70); b1, b2 = net(46, 216, 1.1, 40); keep = step(tn(4, 4, 3, 220, n), .42, .56); keep2 = step(tn(7, 7, 3, 221, n), .48, .62); long_ = np.clip(a1 * .85 + a2 * .22, 0, 1); vein = np.clip((b1 * .75 + b2 * .20) * keep2 + a2 * .25 * keep, 0, 1)
    bub = np.zeros((n, n))
    for _ in range(70):
        cx, cy, s = r.uniform(0, n), r.uniform(0, n), r.uniform(10, 46)
        for _ in range(int(r.uniform(5, 22))):
            x, y, q = cx + r.normal(0, s), cy + r.normal(0, s), r.uniform(1.2, 7.5) * r.random() ** .6 + 1; i0 = int(q + 3); yy, xx = np.mgrid[-i0:i0 + 1, -i0:i0 + 1]; d = np.hypot(xx, yy); v = np.clip(1 - np.abs(d - q) / 1.3, 0, 1) * .8 + np.clip(1 - d / q, 0, 1) * .45; jy, jx = (int(y) + yy) % n, (int(x) + xx) % n; bub[jy, jx] = np.maximum(bub[jy, jx], v)
    white = step(tn(4, 4, 5, 224, n), .47, .66) * (.55 + .45 * tn(30, 30, 2, 225, n)); return np.clip(np.stack([long_, vein, bub, white], -1), 0, 1)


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
PX, X0, Z0, NX, NZ = 54, -3.0, -3.0, 28 * 54, 24 * 54


def floor():
    """rgb + how much of it covers what lies below; slope x, slope z, trodden hard (1) .. loose (0), grit."""
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = flat(X, Z); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX)); h = np.zeros((NZ, NX)); hard = np.zeros((NZ, NX)); r = np.random.default_rng(6)
    n1, n2, n3, sp = fbm(P * .8, 3, 1), fbm(P * 3.1, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); S = np.full((NZ, NX), " "); on = (X >= 0) & (X < W) & (Z >= 0) & (Z < H); grid = np.array([list(t) for t in ROWS]); S[on] = grid[Z[on].astype(int), X[on].astype(int)]; isin = lambda s: np.isin(S, list(s)); bare = land.bare(X, Z)
    TROD, SOOT, STRAW, CHIP = rgb("#c3cde0"), rgb("#4a4650"), rgb("#c9a75e"), rgb("#a87c50")

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c); col[:] = b * (1 - t) + c * t; a[:] = np.clip(np.maximum(a, k), 0, 1)
    # where feet go: a little lower, bluer and harder than the snow beside it
    way = land.way(X, Z); snow_ = bare < .5; k = np.clip(way * 1.25 + (n2 - .5) * .9 * (way > .02), 0, 1) * snow_; put(k > .03, TROD[None, None] * (.90 + .16 * n3 + .06 * (sp - .5))[..., None], .62 * k); hard = np.maximum(hard, k); h -= .35 * k * (n2 - .3)
    run = step(X, 1.15, 1.75) * (1 - step(X, 3.15, 3.75)) * step(Z, 5.75, 6.3) * (1 - step(Z, 9.9, 10.9)); st_ = fbm(np.stack([X * 3.6, 0 * X, Z * .42], -1), 3, 31); k = run * np.clip((st_ - .36) * 3.6, 0, 1); put(k > .04, mixc(rgb("#a9cbe8") * np.ones((NZ, NX, 1)), rgb("#6fa3cf"), np.clip((st_ - .50) * 5, 0, 1)) * (.94 + .10 * n3)[..., None], .85 * k); hard = np.maximum(hard, k); h -= .5 * k       # 雪滑り坂: worn to ice by everybody who came down
    foot = np.zeros((NZ, NX)); mark = [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (3, 1), (0, 2), (1, 2), (2, 2), (3, 2), (1, 3), (2, 3), (1, 5), (2, 5), (1, 6), (2, 6)]
    walks = [((-1, 13.4), (6, 12.6)), ((6, 12.6), (8.0, 12.0)), ((4.5, 15.6), (6.4, 12.9)), ((2.4, 5.6), (8, 5.4)), ((8, 5.4), (12.6, 5.7)), ((12.8, 6), (12.6, 4.9)), ((9.0, 5.4), (8.9, .6)), ((8.9, .5), (16.3, .5)), ((16.4, .6), (16.4, 5.6)), ((19.2, 8.9), (21.6, 9.6)), ((6.4, 5.3), (6.4, 4.2)), ((3.2, 10.2), (3.6, 13.0)), ((2.6, 5.4), (3.8, 1.0)), ((8.4, 14.4), (10.6, 14.6)), ((10.6, 14.6), (17, 15.6)), ((-2, 14.2), (3.4, 13.0)), ((13.0, 12), (12.9, 14.0)), ((5.4, 7.9), (15.8, 9.4)), ((8.0, 10.8), (12.6, 7.2))]
    for (xa, za), (xb, zb) in walks * 2:                                           # people one after the other, left foot, right foot
        L_ = np.hypot(xb - xa, zb - za); d = np.array([xb - xa, zb - za]) / L_; sd = np.array([-d[1], d[0]]); off = r.normal(0, .22); m = int(L_ / .29)
        for i in range(m):
            q = np.array([xa, za]) + d * (i + r.uniform(-.12, .12)) * .29 + sd * (off + (.085 if i % 2 else -.085) + .05 * np.sin(i * .4)); i0, j0 = int((q[0] - X0) * PX), int((q[1] - Z0) * PX)
            if not (8 < i0 < NX - 9 and 8 < j0 < NZ - 9): continue
            for mx, mz in mark: t = d * (mz - 3) * -1 + sd * (mx - 1.5); foot[int(round(j0 + t[1])), int(round(i0 + t[0]))] = 1
    foot *= bare < .8; put(foot > 0, rgb("#9fb0d0"), .55); h -= 1.5 * blur(foot, .8); hard = np.maximum(hard, .7 * foot)
    # runners of sledges: two narrow grooves, polished
    for pts in land.TRACKS:
        pts = np.asarray(pts, float); t = np.linspace(0, 1, 160); s = np.linspace(0, 1, len(pts)); cx, cz = curve(s, pts[:, 0])(t), curve(s, pts[:, 1])(t); dx, dz = np.gradient(cx), np.gradient(cz); L_ = np.hypot(dx, dz)
        for sg in (-1, 1):
            qx, qz = cx - dz / L_ * .235 * sg, cz + dx / L_ * .235 * sg; d = np.full((NZ, NX), 9.0)
            for i in range(0, 159, 1):
                x0, x1, z0, z1 = min(qx[i], qx[i + 1]) - .2, max(qx[i], qx[i + 1]) + .2, min(qz[i], qz[i + 1]) - .2, max(qz[i], qz[i + 1]) + .2; ia, ib, ja, jb = [int(np.clip(v, 0, m)) for v, m in (((x0 - X0) * PX, NX), ((x1 - X0) * PX, NX), ((z0 - Z0) * PX, NZ), ((z1 - Z0) * PX, NZ))]
                if ib <= ia or jb <= ja: continue
                xx_, zz_ = X[ja:jb, ia:ib], Z[ja:jb, ia:ib]; ex, ez = qx[i + 1] - qx[i], qz[i + 1] - qz[i]; u = np.clip(((xx_ - qx[i]) * ex + (zz_ - qz[i]) * ez) / (ex * ex + ez * ez + 1e-9), 0, 1); d[ja:jb, ia:ib] = np.minimum(d[ja:jb, ia:ib], np.hypot(xx_ - qx[i] - u * ex, zz_ - qz[i] - u * ez))
            g = np.clip(1 - d / .042, 0, 1) * (bare < .5) * (n3 > .28); put(g > .05, rgb("#a9bbdc"), .75 * np.minimum(g * 2, 1)); h -= 2.0 * np.clip(1 - d / .05, 0, 1) * (bare < .5); h += .8 * np.clip(1 - np.abs(d - .085) / .035, 0, 1) * (bare < .5); hard = np.maximum(hard, g)
    # straw where the store is unloaded, chips at the woodpile, needles below the trees, soot and slush round the fire
    def litter(cx, cz, rx_, rz_, c, m, lo=2, hi=6):
        for _ in range(m):
            x, z = cx + r.normal(0, rx_), cz + r.normal(0, rz_); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
            if not (8 < i0 < NX - 9 and 8 < j0 < NZ - 9): continue
            q = r.uniform(0, 6.28)
            for t in range(r.integers(lo, hi)): i_, j_ = int(i0 + np.cos(q) * t), int(j0 + np.sin(q) * t * .8); col[j_, i_] = c * r.uniform(.75, 1.15); a[j_, i_] = .92
    litter(12.9, 5.6, .8, .35, STRAW, 260); litter(15.2, 8.6, .8, .5, STRAW, 200); litter(6.0, 8.2, .6, .25, CHIP, 170, 1, 4); litter(7.3, 8.6, .35, .3, CHIP, 150, 1, 4); litter(13.0, 9.4, 2.4, 1.2, STRAW, 90)
    for x, z in ((.4, 2.2), (.3, 7.4), (.2, 9.0), (4.5, 8.4), (19.6, 1.4), (5.6, 13.2)): litter(x + .2, z + .2, .45, .4, rgb("#7f8d8c"), 46, 1, 3)
    d = np.hypot(X - 10.5, Z - 9.5); k = np.clip(1.25 - d / .95 + (n2 - .5) * .9, 0, 1); put(k > .05, SOOT[None, None] * (.8 + .5 * n3)[..., None], .60 * k); hard = np.maximum(hard, np.clip(1.6 - d / 1.1 + (n2 - .5) * .8, 0, 1))
    # frost and blown snow in the joints and corners of the paving: what the brooms left
    dust = np.clip((n2 - .50) * 3.2 + (.55 - bare) * 1.6 + (n3 - .5) * 1.3 - .25, 0, 1) * (bare > .02); jt = np.minimum(np.abs(X * 2 - np.round(X * 2)), np.abs(Z * 2 - np.round(Z * 2))) / 2; dust = np.maximum(dust, np.clip((.030 - jt) * 40, 0, 1) * (n2 > .44) * (bare > .02) * .85) * np.clip((d - .7) / .8, 0, 1); put((dust > .06) & (bare > .02), np.array([.90, .93, .985]) * (.94 + .08 * n3)[..., None], np.clip(dust * 1.2 + (sp - .5) * .30 * (dust > .1), 0, 1) * .94); h += .7 * dust * (bare > .02)
    # a thin broken line round every tile people can stand on, so that snow and ice can be counted like paving
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z))); put((jt < .5 / PX + .001) & isin(":2L._b;,rABCDl") & (n2 > .42) & snow_, rgb("#9db0d4"), .20)
    h += .45 * (n3 - .5) + .4 * (n2 - .5) * snow_
    return np.concatenate([col, a[..., None]], -1), np.stack([np.clip(.5 - np.gradient(h, axis=1) * PX / 100 * .5, 0, 1), np.clip(.5 - np.gradient(h, axis=0) * PX / 100 * .5, 0, 1), np.clip(hard, 0, 1), np.clip(.5 + h * .2, 0, 1)], -1)


if __name__ == "__main__":
    from PIL import Image
    import sys, time
    t = time.time(); A, B = layers(); print("layers", round(time.time() - t, 1)); l = np.array([-.45, -.55, .70]); im = []
    T = ["#a9acb0", "#a4a8ae", "#7d6a5a", "#5a5e66", "#2f5a9a", "#c6c8cc", "#5a4334", "#cdb591", "#ffffff", "#d9a548", "#ffc873", "#9da0a4", "#ece8e2", "#bd9c62", "#b9945e", "#b9a27c", "#6f6250", "#e7edf7", "#66788e", "#6a5344"]
    for a, b, h in zip(A, B, T): sx, sy = (b[..., 0] - .5) * 4, (b[..., 1] - .5) * 4; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(a[..., :3] * 1.5 * rgb(h) * (.35 + .65 * lit[..., None]), 0, 1))
    s = snow(); sx, sy = (s[..., 0] - .5) * 2, (s[..., 1] - .5) * 2; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(rgb("#dfe7f4") * (.8 + .4 * s[..., 2:3]) * (.35 + .65 * lit[..., None]), 0, 1)[::2, ::2]); i = ice()
    im += [np.repeat(i[::2, ::2, k:k + 1], 3, -1) for k in range(4)]
    Image.fromarray((np.concatenate([np.concatenate(im[i * 5:i * 5 + 5], 1) for i in range(5)], 0) * 255).astype("u1")).save(sys.argv[1] + "skin.png"); print(round(time.time() - t, 1))
