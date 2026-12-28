"""The skins of all materials and the painting on the ground. Colours are drawn in pixels as large as those of the figures (54 per
metre), the relief under them is twice as fine. That is the HD-2D idea: crisp full-HD shapes and light, pixel-art skin.
layers()   16 materials: colour (rgb, 170 = the tint itself) + height, and slope x, slope y, gloss, cavity
floor()    the beach, the flats and the terraces of the board: colour + strength, and slope x, slope z, puddles, grit
sea()      what the water has to know about the ground below it"""
import numpy as np
from small import blur, fbm, far_from, flat, sample
from kit import rgb, KIND
from board import *
import shore

Q = np.random.default_rng(77)
N, F = 256, 512                                                                  # pixels of the drawing, texels of the relief


def tn(fy, fx, o=3, seed=0, n=N, fall=.55):
    """Seamless value noise with fy x fx cells."""
    r = np.random.default_rng(seed); out = np.zeros((n, n)); a = 1; t = 0
    for k in range(o):
        gy, gx = max(1, fy * 2 ** k), max(1, fx * 2 ** k); g = r.random((gy, gx)); y, x = np.arange(n) / n * gy, np.arange(n) / n * gx; i, j = y.astype(int), x.astype(int); u, v = (y - i), (x - j); u, v = (u * u * (3 - 2 * u))[:, None], (v * v * (3 - 2 * v))[None]; c = lambda p, q: g[p % gy][:, q % gx]
        out += a * ((c(i, j) * (1 - v) + c(i, j + 1) * v) * (1 - u) + (c(i + 1, j) * (1 - v) + c(i + 1, j + 1) * v) * u); t += a; a *= fall
    return out / t


def cells(k, seed, n=N, sx=1.0, sy=1.0):
    """Seamless Voronoi: distance to the nearest and the second point, and the cell number."""
    r = np.random.default_rng(seed); p = r.random((k, 2)) * n; Y, X = np.mgrid[0:n, 0:n] + .5; d1 = np.full((n, n), 1e9); d2 = d1.copy(); w = np.zeros((n, n), int)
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
    L = [None] * 16; f = Q.random((N, N)); ff = Q.random((F, F)); Y, X = np.mgrid[0:N, 0:N]; fine = tn(64, 64, 2, 900, F); one = np.ones((N, N, 3))
    warm, cool = np.array([1.06, 1.0, .90]), np.array([.93, .99, 1.06])
    # 0 hewn granite: speckled, chisel marks, a few lichens
    big, mid, pat = tn(5, 5, 3, 1), tn(20, 20, 2, 2), tn(4, 4, 3, 9); c = cracks(9, 14, 40, seed=5); pit = (tn(60, 60, 1, 3) > .78) & (f > .35); v = .92 + .30 * (big - .5) + .30 * (mid - .5) + .20 * (f - .5); v = np.where(pit, v * .70, v); v = np.where(c > 0, v * .55, v); v = np.where((np.roll(c, 1, 0) > 0) & (c == 0), v * 1.14, v)
    col = v[..., None] * (cool + (warm - cool) * step(pat, .35, .65)[..., None]); d1, _, w = cells(26, 7); spot = (d1 < 4 + 5 * np.random.default_rng(8).random(26)[w] * (np.random.default_rng(9).random(26)[w] > .45)) & (f > .22); col = np.where(spot[..., None], col * [.98, 1.02, .78] * 1.08, col); chis = np.sin((np.mgrid[0:F, 0:F][1] * 2.1 + np.mgrid[0:F, 0:F][0] * .9) * .28 + 6 * tn(6, 6, 2, 4, F)); L[0] = pack(col, up(.5 * big + .45 * mid - .35 * pit - .8 * c) + .10 * chis + .25 * fine + .06 * ff, .06)
    # 1 paving: worn smooth by feet
    big, mid = tn(5, 5, 3, 11), tn(24, 24, 2, 12); c = cracks(7, 16, 60, .3, seed=13); pit = (tn(64, 64, 1, 13) > .84) & (f > .4); v = .97 + .22 * (big - .5) + .20 * (mid - .5) + .10 * (f - .5); v = np.where(pit, v * .78, v); v = np.where(c > 0, v * .58, v); col = v[..., None] * (cool + (warm - cool) * tn(6, 6, 3, 19)[..., None]); L[1] = pack(col, up(.4 * big + .25 * mid - .25 * pit - .7 * c) + .12 * fine, .10)
    # 2 timber: grain along u, cracks, grey where the weather bites
    g, s = tn(44, 4, 2, 21), tn(12, 2, 2, 22); fi = tn(110, 5, 1, 24); kn = np.zeros((N, N))
    for _ in range(12): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .5, ((Y - cy + N / 2) % N - N / 2) * 1.6); g = np.where(d < 7, .5 + .5 * np.sin(d * 1.7), g); kn = np.maximum(kn, d < 2)
    c = cracks(26, 20, 80, .05, seed=23, drift=0.0); v = .94 + .42 * (g - .5) + .26 * (s - .5) + .22 * (fi - .5) + .06 * (f - .5); v = np.where(g < .24, v * .70, v); v = np.where(c > 0, v * .42, v); v = np.where(kn > 0, v * .55, v); gr = step(tn(8, 2, 3, 25), .48, .70); col = v[..., None] * (np.array([1.07, .99, .90]) * (1 - gr[..., None]) + np.array([.93, .98, 1.02]) * 1.06 * gr[..., None]); L[2] = pack(col, up(.45 * g + .30 * fi - 1.1 * c - .4 * kn) + .22 * tn(220, 9, 1, 26, F), .05, 1.1)
    # 3 iron: hammered, with rust
    d1, d2, w = cells(420, 31); dent = np.clip(d1 / 7, 0, 1); ru = step(tn(9, 9, 3, 34), .50, .64) * (f > .25); v = .92 + .30 * (tn(8, 8, 3, 33) - .5) + .14 * dent + .10 * (f - .5); col = mixc(v[..., None] * one, v[..., None] * [1.9, 1.05, .62], ru * .8); L[3] = pack(col, up(dent * .5 - .2 * ru) + .2 * fine, .35 * (1 - ru))
    # 4 vermilion lacquer: brushed, fine checks along the grain, bleached and worn places where the wood shows
    g, fi = tn(36, 3, 2, 41), tn(100, 4, 1, 45); chk_ = (tn(76, 4, 1, 42) > .90) & (f > .2); worn = step(tn(10, 3, 4, 43), .68, .84) * .8 * (.7 + .3 * (f > .4)); fade = tn(4, 2, 3, 46); v = .98 + .26 * (g - .5) + .16 * (fi - .5) + .20 * (fade - .5); v = np.where(chk_, v * .76, v)
    col = v[..., None] * (np.array([1.0, .92, .92]) + np.array([.10, .34, .34]) * step(fade, .52, .78)[..., None]); col = mixc(col, np.array([.62, 1.45, 1.75]) * v[..., None] * .62, worn * .85); L[4] = pack(col, up(.35 * g + .22 * fi - .8 * chk_ - .35 * worn) + .10 * fine, .28 * (1 - worn) * (1 - chk_))
    # 5 sand: grains of several colours, small hollows, crumbs of shell
    big = tn(8, 8, 3, 51); gr = tn(52, 52, 1, 52); v = .97 + .16 * (big - .5) + .16 * (gr - .5) + .14 * (f - .5); v = np.where(f > .985, v * .62, v); col = v[..., None] * (1 + (Q.random((N, N, 3)) - .5) * .07); col = np.where((f < .006)[..., None], [1.35, 1.32, 1.28], col); L[5] = pack(col, .55 * tn(9, 9, 3, 51, F) + .25 * tn(70, 70, 2, 54, F) + .20 * ff, .03)
    # 6 smoked clay: a silver skin, stains, dots of lichen. Rows of tiles for roofs far away lie in the relief of layer 15
    big, mid = tn(5, 5, 3, 61), tn(22, 22, 2, 62); li = (tn(48, 48, 1, 64) > .87) & (f > .4); v = .95 + .34 * (big - .5) + .20 * (mid - .5) + .12 * (f - .5); col = v[..., None] * (np.array([.96, .99, 1.05]) * (1 - step(big, .4, .7)[..., None]) + np.array([1.04, 1.01, .96]) * step(big, .4, .7)[..., None]); col = np.where(li[..., None], [1.30, 1.32, 1.12], col); L[6] = pack(col, up(.30 * mid) + .22 * fine + .05 * ff, .30 + .2 * (big - .5) - .3 * li)
    # 7 lime plaster: trowel marks, hair cracks, grey runs from the rain (v is up)
    run = tn(3, 34, 2, 71); c = cracks(6, 30, 110, .35, seed=72); v = .985 + .09 * (tn(5, 5, 3, 73) - .5) + .05 * (tn(30, 30, 1, 74) - .5) + .03 * (f - .5); v = v * (1 - .16 * step(run, .56, .80)); v = np.where((c > 0) & (f > .2), v * .74, v); col = v[..., None] * (1 + np.array([.01, 0, -.03]) * step(run, .5, .8)[..., None]); L[7] = pack(col, .30 * tn(14, 9, 2, 75, F) + .14 * fine + up(-.6 * c), .02)
    # 8 cloth
    wv = ((X + Y) % 2) * .05 + ((X % 2) * .03); v = .96 + wv + .14 * (tn(5, 5, 3, 81) - .5) + .04 * (f - .5); L[8] = pack(v, .25 * tn(6, 6, 3, 81, F) + .10 * ((np.mgrid[0:F, 0:F][0] + np.mgrid[0:F, 0:F][1]) % 2), .0)
    # 9 gilt metal
    v = .92 + .34 * (tn(9, 9, 3, 91) - .5) + .10 * (f - .5); pa = step(tn(12, 12, 3, 92), .56, .70); L[9] = pack(mixc(v[..., None] * one, v[..., None] * [.70, .92, .95], pa * .6), up(.25 * tn(18, 18, 2, 93)) + .12 * fine, .75 * (1 - .6 * pa))
    # 10 paper
    v = .97 + .10 * (tn(9, 9, 2, 101) - .5) + .06 * (f - .5); v = np.where(cracks(60, 5, 14, .3, seed=103) > 0, v * .90, v); L[10] = pack(v, .1 * fine, .0)
    # 11 boulders: strata, cracks, specks, dots of moss
    c = cracks(20, 14, 60, .12, seed=111); st, mid = tn(16, 5, 3, 111), tn(26, 26, 2, 112); v = .94 + .42 * (st - .5) + .30 * (mid - .5) + .16 * (f - .5); v = np.where(c > 0, v * .62, v); v = np.where((np.roll(c, 1, 0) > 0) & (c == 0), v * 1.10, v); col = v[..., None] * (cool + (warm * [1.02, 1, .96] - cool) * step(tn(5, 5, 3, 114), .35, .65)[..., None]); ms = step(tn(30, 30, 2, 115), .66, .74); col = mixc(col, v[..., None] * [.86, 1.00, .66], ms * .7)
    L[11] = pack(col, up(.75 * st + .55 * mid - 1.0 * c + .25 * ms) + .35 * fine + .08 * ff, .05, 1.15)
    # 12 bark: plates that climb the trunk (u is up)
    d1, d2, w = cells(330, 121, sx=.24); e = d2 - d1 + 5.0 * (tn(30, 48, 3, 125) - .5); q = np.clip(e / 3.4, 0, 1); r_ = np.random.default_rng(122); v = (.90 + .18 * r_.random(330)[w]) * (.70 + .30 * q) * (1 + .34 * (tn(9, 40, 3, 123) - .5)) * (.94 + .12 * f)
    col = v[..., None] * mixc(np.array([1.0, 1.0, .98]) * one, np.array([1.10, .97, .86]) * one, step(tn(5, 14, 3, 124), .40, .66)); L[12] = pack(col, up(q * 1.2 + .5 * tn(9, 40, 3, 123)) + .25 * fine, .0)
    # 13 charred cedar: deep grain with a silver edge
    g = tn(64, 4, 2, 131); c = cracks(60, 14, 60, .06, seed=132, drift=0.0); x_ = (tn(3, 60, 1, 133) > .80) & (f > .4); v = .88 + .55 * (g - .5) + .12 * (f - .5); v = np.where(c > 0, v * .35, v); v = np.where(x_, v * .62, v); v = np.where(g > .74, v * 1.25, v); col = v[..., None] * mixc(one * [1.05, .98, .92], [.95, 1.0, 1.08], step(g, .55, .8)); L[13] = pack(col, up(.8 * g - 1.0 * c - .4 * x_) + .2 * tn(230, 8, 1, 134, F), .14)
    # 14 straw
    g = tn(90, 6, 2, 141); v = .92 + .60 * (g - .5) + .14 * (f - .5); v = np.where(g < .22, v * .6, v); L[14] = pack(v[..., None] * mixc(one, [1.08, 1.02, .82], step(tn(20, 5, 2, 142), .4, .7)), up(.9 * g) + .2 * tn(240, 14, 1, 143, F), .03)
    # 15 floor of the wood: leaves, needles, soil; its alpha and cavity are not needed, so nothing else hides here
    d1, d2, w = cells(900, 151, sx=.8); rr = np.random.default_rng(152); a, h_ = rr.random(900)[w], rr.random((900, 3))[w]; leaf = (a > .42) & (d2 - d1 > .5); v = .80 + .26 * (tn(7, 7, 3, 153) - .5) + .20 * (f - .5); col = v[..., None] * one; lc = np.where((a > .86)[..., None], [1.22, 1.00, .72], np.where((a > .62)[..., None], [1.02, 1.04, .74], [.80, .98, .66])) * (.72 + .42 * h_[..., :1]); col = np.where(leaf[..., None], lc * (.85 + .3 * f[..., None]), col * .82); L[15] = pack(col, up(np.where(leaf, .5 + .5 * a, 0) + .3 * tn(16, 16, 2, 154)) + .2 * fine, .0)
    # 16 roofs far away, painted
    t = far_tiles(); t = np.tile(t, (2, 2, 1)); L.append((np.concatenate([np.repeat(t[..., :1], 3, -1), t[..., :1]], -1), np.concatenate([t[..., 1:3], np.full((F, F, 1), .30), np.full((F, F, 1), .6)], -1)))
    return np.stack([l[0] for l in L]), np.stack([l[1] for l in L])


def noise():
    """One seamless sheet for everything that drifts: r soft clouds, g a net of foam, b and a the slopes of a choppy sea."""
    r = np.random.default_rng(160); Y, X = np.mgrid[0:F, 0:F] / F; soft = tn(5, 5, 5, 161, F, .52); soft = (soft - soft.mean()) / soft.std() * .16 + .5
    wx, wy = (tn(6, 6, 3, 162, F) - .5) * 30, (tn(6, 6, 3, 163, F) - .5) * 30; d1, d2, _ = cells(110, 164, F); e = d2 - d1; e = sample(np.pad(e, 40, mode="wrap"), 40 + Y * F + wy, 40 + X * F + wx); web = np.exp(-(e / 3.6) ** 2) * .75 + np.exp(-(e / 10) ** 2) * .25
    sx, sy = np.zeros((F, F)), np.zeros((F, F)); H_ = np.zeros((F, F))
    for _ in range(90):
        k = np.exp(r.uniform(np.log(3), np.log(34))); a = r.normal(1.15, .62); kx, ky = int(round(k * np.cos(a))), int(round(k * np.sin(a))); q = np.hypot(kx, ky)
        if q < 2: continue
        am = q ** -1.45; ph = 2 * np.pi * (kx * X + ky * Y) + r.uniform(0, 6.28) + .7 * (soft - .5) * 6; H_ += am * np.sin(ph)
    H_ = (H_ - H_.mean()) / H_.std(); H_ = H_ + .20 * (H_ ** 2 - 1)                                             # crests sharper than troughs
    sx, sy = np.roll(H_, 1, 1) - np.roll(H_, -1, 1), np.roll(H_, 1, 0) - np.roll(H_, -1, 0); sc = .16 / np.sqrt((sx ** 2 + sy ** 2).mean() / 2); return np.stack([np.clip(soft, 0, 1), np.clip(web, 0, 1), np.clip(.5 + sx * sc, 0, 1), np.clip(.5 + sy * sc, 0, 1)], -1)


def far_tiles():
    """Relief and shade of a tiled roof for houses the camera never comes close to: 8 rows and columns in 2.24 m x 2 m."""
    n = 256; Y, X = np.mgrid[0:n, 0:n] / n; x, y = (X * 8) % 1 - .5, (Y * 8) % 1; h = np.where(np.abs(x) < .26, np.sqrt(np.clip(1 - (x / .26) ** 2, 0, 1)) * .8 + .1, 0) + .30 * (1 - y); r = np.random.default_rng(3).uniform(.80, 1.18, (8, 8)); t = r[(Y * 8).astype(int) % 8, (X * 8).astype(int) % 8]
    sh = t * np.where(np.abs(x) < .26, 1.06, .74) * np.where(y > .90, .50, 1.0) * np.where(y < .10, 1.10, 1); k = 5.0; return np.stack([np.clip(sh / 1.5, 0, 1), np.clip(.5 + (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * k * .25, 0, 1), np.clip(.5 + (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * k * .25, 0, 1), h / 1.3], -1)


# --- the painting on the ground of the board -------------------------------------------------------------------------------------------------
PX, X0, Z0, NX, NZ = 54, -1.0, -1.0, 30 * 54, 18 * 54


def tide_ripples(X, Z):
    """Ripple marks the tide combs into the flats: height in centimetres, bent and broken like real ones."""
    P = flat(X, Z); wx = X + .90 * (fbm(P * .55, 3, 71) - .5) * 2 + .16 * (fbm(P * 2.1, 2, 73) - .5); ph = (wx * .94 + Z * .26 + .12 * np.sin(Z * 2.1 + X)) / .165; s = np.sin(ph * 2 * np.pi + .8 * np.sin(ph * 2 * np.pi)); brk = step(fbm(P * [1.1, 1, 1.1], 2, 72), .30, .52); return s * brk, brk


def floor():
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = flat(X, Z); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX)); bed = shore.bed(X, Z)
    n1, n2, n3, sp = fbm(P * .9, 3, 1), fbm(P * 3.3, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); S = np.full((NZ, NX), " "); on = (X >= 0) & (X < W) & (Z >= 0) & (Z < H); grid = np.array([list(r) for r in ROWS]); S[on] = grid[Z[on].astype(int), X[on].astype(int)]
    isin = lambda s: np.isin(S, list(s)); one, two = isin("1CekKv"), isin("2FcES"); sand = isin(".lofnBputAdrs") | ~on | (isin("~jbv") & (bed < .0)); low = np.clip((-.10 - bed) / .4, 0, 1)

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c); col[:] = b * (1 - t) + c * t; a[:] = np.clip(np.maximum(a, k), 0, 1)
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z))); rip, brk = tide_ripples(X, Z); depth = step(-bed, .14, .30); share = np.where(isin("t"), 1, .72) * depth * sand
    # the flats: dark wet hollows, light crests, silt
    put(sand & (depth > 0), rgb("#846e54") * (.78 + .44 * n1 + .16 * (n2 - .5))[..., None], .55 * depth); put(sand & (rip > .52), rgb("#b89f7c"), .52 * share); put(sand & (rip < -.55), rgb("#57483a"), .55 * share); put(sand & (depth > 0) & (n1 * .6 + n2 * .4 < .40), rgb("#5d5444"), .42 * depth)
    # what the last tide left: a dark line of weed, dried salt above it, shells
    gb = np.hypot(*np.gradient(bed)) * PX; edge = np.abs(bed + .055 + .03 * (n1 - .5)); put(sand & (gb > .10) & (edge < .032) & (n2 > .45) & (sp > .30), np.array([.34, .29, .18]) * (.8 + .5 * n3[..., None]), .62); put(sand & (gb > .16) & (np.abs(bed + .012) < .012) & (n2 > .40), rgb("#cdbd9c"), .45)
    put(sand & (bed > -.06) & (n3 > .60) & (n1 > .5), rgb("#a48f6b"), .35); r = np.random.default_rng(6)
    for i in range(1500):                                                                                      # crumbs: shells, pebbles, bits of weed, two or three pixels each
        x, z = r.uniform(-1, 21.8), r.uniform(-1, 17); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX)
        if not (1 < i0 < NX - 4 and 1 < j0 < NZ - 3) or not sand[j0, i0]: continue
        c = rgb(r.choice(["#efe6d4", "#d8ccb6", "#c9b08e", "#6a6258", "#8a7f70", "#4b4a30", "#e6c7b4"])); w = r.integers(1, 4); col[j0:j0 + r.integers(1, 3), i0:i0 + w] = c; a[j0:j0 + 1, i0:i0 + w] = .92; col[j0 + 1, i0:i0 + w] = c * .62; a[j0 + 1, i0:i0 + w] = np.maximum(a[j0 + 1, i0:i0 + w], .7)
    # the way people go: a trodden band with footprints
    way = np.exp(-((Z - 9.5 - .30 * np.sin(X * .55)) / .62) ** 2) * sand * (X < 21.2) * (1 - depth * .6); put(way * (.35 + n1) > .42, np.array([.55, .47, .355])[None, None], .24)
    foot_ = np.zeros((NZ, NX)); mask = [(0, 0), (1, 0), (2, 0), (3, 0), (0, 1), (1, 1), (2, 1), (3, 1), (4, 0), (4, 1), (1, 2), (2, 2)]
    for i in range(420):
        x = r.uniform(-.8, 21); z = 9.5 + .30 * np.sin(x * .55) + r.normal(0, .42) if i % 3 else r.uniform(0, 16); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX) + r.integers(0, 2) * 7; sg = r.choice([-1, 1])
        for dx, dz in mask:
            jj, ii = j0 + dz, i0 + dx * sg
            if 0 <= ii < NX and 0 <= jj < NZ and sand[jj, ii]: foot_[jj, ii] = 1
    put(foot_ > 0, np.array([.42, .35, .265]), .50)
    # terraces: moss from the joints and the walls, grass in the gravel, needles below the pines
    g = n1 * .55 + n2 * .45 - np.minimum(jt * .9, .15); gr = sp * .22 + n3 * .5
    put(one, rgb("#8f8872") * (.80 + .30 * n2 + .26 * (sp - .5))[..., None], .72)
    for t, c in ((.40, (.30, .32, .185)), (.47, (.35, .40, .20)), (.54, (.43, .49, .24))): put((g + .10 * (gr - .36) > t) & one, np.array(c) * (.86 + .34 * sp)[..., None], .82)
    for t, c in ((.485, (.33, .34, .22)), (.535, (.39, .43, .25))): put((g + .06 * (sp - .5) > t) & two, np.array(c) * (.88 + .28 * sp)[..., None], .66)
    for z in range(H):
        for x in range(W):
            if sym(x, z) == "f": q = np.hypot(X - x - .72, (Z - z - .24) * 1.1); [put(sand & (q * .55 + (n1 - .5) * 1.5 + (n2 - .5) * .7 < t), rgb(c) * (.86 + .30 * sp)[..., None], k_) for t, c, k_ in ((.72, "#8b8154", .55), (.56, "#73793f", .70), (.40, "#5f6b36", .75))]
            if sym(x, z) in "fe": q = np.hypot(X - x - .72, Z - z - .24); put((q < 1.6) & (n3 + q * .26 < .66) & (sp > .30), rgb("#7d6440") * (.8 + .4 * sp)[..., None], .66)
            if sym(x, z) == "E": q = np.hypot(X - x - .70, Z - z - .3); put((q < 2.4) & (sp > .74 + .09 * q) & (S != "~"), rgb("#f0c2cf"), .92)
    put(two & (sp > .9945), rgb("#f3c6d2"), .9); put(one & (sp > .9970), rgb("#f3c6d2"), .85)
    # the board: a thin, broken line round every tile people can stand on, so that sand can be counted like paving
    line = (jt < .5 / PX + .001) & isin(".lofnButArp1CekK") & (n2 > .36); put(line, np.where(low[..., None] > .5, rgb("#4a3c2e"), rgb("#6f5d46")), .46)
    # relief: ripples, footprints, gravel; puddles in the hollows of the flats
    h = 1.35 * rip * share + 1.1 * (n2 - .5) * sand + .5 * (n3 - .5) - 1.0 * blur(foot_, .8) + (one * 1.0 * (n3 - .5) + one * .5 * (sp - .5)); pool = step(fbm(P * [.52, 1, .70], 3, 74) - .10 * (bed + .72) / .3 * (bed > -.62) + .10 * (n2 - .5) - .035 * rip * share, .515, .545) * step(-bed, .22, .34) * sand; rel = np.stack([np.clip(.5 - np.gradient(h, axis=1) * PX / 100 * .5, 0, 1), np.clip(.5 - np.gradient(h, axis=0) * PX / 100 * .5, 0, 1), pool, np.clip(.5 + h * .2, 0, 1)], -1)
    return np.concatenate([col, a[..., None]], -1), rel, dict(x0=X0, z0=Z0, w=NX / PX, h=NZ / PX)


# --- what the water has to know --------------------------------------------------------------------------------------------------------------------
SEA = dict(x0=-34.0, z0=-56.0, w=96.0, h=90.0, res=6)


def sea(round_):
    """Per spot: height of the bed, distance to the nearest thing that stands in the water, distance to dry land (metres), slope of the bed."""
    r = SEA["res"]; nx, nz = int(SEA["w"] * r), int(SEA["h"] * r); X, Z = np.meshgrid(SEA["x0"] + (np.arange(nx) + .5) / r, SEA["z0"] + (np.arange(nz) + .5) / r); b = shore.bed(X, Z); b = np.where(X > 28, np.maximum(b, shore.hill(X, Z)), b); d = np.full(X.shape, 4.0)
    for o in round_:
        if o[0] == "disc": d = np.minimum(d, np.hypot(X - o[1], Z - o[2]) - o[3])
        else: dx, dz = np.maximum(o[1] - X, X - o[3]), np.maximum(o[2] - Z, Z - o[4]); d = np.minimum(d, np.hypot(np.maximum(dx, 0), np.maximum(dz, 0)) + np.minimum(np.maximum(dx, dz), 0))
    land = far_from(b < -.02) / r; return np.stack([b, np.clip(d, -.5, 4), np.clip(land, 0, 8), np.hypot(*np.gradient(b, 1 / r))], -1).astype("<f2"), nx, nz


if __name__ == "__main__":
    from PIL import Image
    import sys, time
    t = time.time(); A, B = layers(); print("layers", time.time() - t); nz = noise(); Image.fromarray((np.concatenate([np.concatenate([nz[..., 0], nz[..., 1]], 1), np.concatenate([nz[..., 2], nz[..., 3]], 1)], 0) * 255).astype("u1")).save(sys.argv[1] + "noise.png"); T = [(.65, .62, .57), (.65, .61, .56), (.6, .45, .34), (.25, .26, .29), (.81, .25, .15), (.72, .62, .46), (.42, .44, .47), (.86, .83, .77), (.93, .91, .86), (.79, .63, .3), (1, .8, .5), (.56, .53, .48), (.38, .30, .25), (.30, .22, .19), (.75, .64, .39), (.42, .36, .24)]
    l = np.array([-.45, -.55, .70]); im = []
    for a, b, t_ in zip(A, B, T): sx, sy = (b[..., 0] - .5) * 4, (b[..., 1] - .5) * 4; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .7; im.append(np.clip(a[..., :3] * 1.5 * t_ * (.35 + .65 * lit[..., None]), 0, 1))
    s = np.concatenate([np.concatenate(im[i * 4:i * 4 + 4], 1) for i in range(4)], 0); Image.fromarray((s * 255).astype("u1")).save(sys.argv[1] + "skin.png")
    t = time.time(); fl, rel, _ = floor(); print("floor", time.time() - t); base = np.array([.61, .53, .39]); c = base * (1 - fl[..., 3:]) + fl[..., :3] * fl[..., 3:]; sx, sy = (rel[..., 0] - .5) * 2, (rel[..., 1] - .5) * 2; lit = np.clip((sx * -.45 + sy * -.55 + .7) / np.sqrt(sx ** 2 + sy ** 2 + 1), 0, 1) / .7
    c = c * (.35 + .65 * lit[..., None]); c = c * (1 - rel[..., 2:3] * .5) + np.array([.4, .5, .6]) * rel[..., 2:3] * .4; Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(sys.argv[1] + "floor.png")
