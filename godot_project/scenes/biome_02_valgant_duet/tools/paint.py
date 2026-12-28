"""Pixel textures at 40 texels per metre: one grain layer per material (light, slope x, slope y, patches) and the painting on the floors."""
import numpy as np
from mason import fbm, noise3, rgb, KIND
from board import W, H, sym, level, E

Q = np.random.default_rng(77)
N = 256


def tn(fy, fx, o=3, seed=0, n=N):
    """Seamless value noise, fy x fx cells."""
    r = np.random.default_rng(seed); out = np.zeros((n, n)); a = 1; t = 0
    for k in range(o):
        gy, gx = max(1, fy * 2 ** k), max(1, fx * 2 ** k); g = r.random((gy, gx)); y, x = np.arange(n) / n * gy, np.arange(n) / n * gx
        i, j = y.astype(int), x.astype(int); u, v = (y - i), (x - j); u, v = (u * u * (3 - 2 * u))[:, None], (v * v * (3 - 2 * v))[None]
        c = lambda p, q: g[p % gy][:, q % gx]
        out += a * ((c(i, j) * (1 - v) + c(i, j + 1) * v) * (1 - u) + (c(i + 1, j) * (1 - v) + c(i + 1, j + 1) * v) * u); t += a; a *= .55
    return out / t


def pack(lum, h, extra, k=2.0, q=20):
    lum = np.round(np.clip(lum, 0, 1) * q) / q
    return np.stack([lum, np.clip(.5 - (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k, 0, 1), np.clip(.5 - (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k, 0, 1), extra], -1)


def cracks(n, lo, hi, wild=.42):
    c = np.zeros((N, N))
    for _ in range(n):
        x, y, a = Q.uniform(0, N), Q.uniform(0, N), Q.uniform(0, 6.28)
        for _ in range(int(Q.uniform(lo, hi))):
            c[int(y) % N, int(x) % N] = 1; a += Q.normal(0, wild); x += np.cos(a); y += np.sin(a)
            if Q.random() < .04: a += Q.choice([-1, 1]) * 1.2
    return c


def cells(n, seed, jitter=1.0):
    """Seamless Voronoi: distance to the nearest and the second point, and the cell id."""
    r = np.random.default_rng(seed); p = r.random((n, 2)) * N; Y, X = np.mgrid[0:N, 0:N] + .5; d1 = np.full((N, N), 1e9); d2 = d1.copy(); k = np.zeros((N, N), int)
    for i, (px, py) in enumerate(p):
        dx, dy = np.abs(X - px), np.abs(Y - py); d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy)); m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); k[m] = i; d1 = np.where(m, d, d1)
    return d1, d2, k


def layers():
    L = [None] * len(KIND); f = Q.random((N, N)); pat = tn(5, 5, 3, 9)
    # stone: chisel strokes, pits, hairline cracks
    big, mid = tn(6, 6, 3, 1), tn(22, 22, 2, 2); ch = np.sin((np.mgrid[0:N, 0:N][0] * .9 + np.mgrid[0:N, 0:N][1] * .7) + 7 * tn(4, 4, 2, 5)) * (tn(9, 9, 1, 6) > .55)
    c = cracks(20, 10, 46); pit = (tn(50, 50, 1, 3) > .80) & (f > .3); h = .5 * big + .36 * mid + .10 * f - pit * .25 - c * .35 + ch * .03
    lum = .78 + .40 * (big - .5) + .30 * (mid - .5) + .13 * (f - .5) + ch * .035; lum = np.where(pit, lum * .70, lum); lum = np.where(c > 0, lum * .50, lum); lum = np.where((np.roll(c, 1, 0) > 0) & (c == 0), lum * 1.12, lum); L[0] = pack(lum, h, pat)
    # paving: worn smooth, scratched
    big, mid = tn(5, 5, 3, 11), tn(26, 26, 2, 12); c = cracks(13, 14, 60, .3); pit = (tn(60, 60, 1, 13) > .82) & (f > .4); h = .6 * big + .25 * mid + .05 * f - pit * .2 - c * .35
    lum = .82 + .26 * (big - .5) + .20 * (mid - .5) + .07 * (f - .5); lum = np.where(pit, lum * .80, lum); lum = np.where(c > 0, lum * .56, lum); lum = np.where((np.roll(c, 1, 0) > 0) & (c == 0), lum * 1.10, lum); L[1] = pack(lum, h, tn(6, 6, 3, 19), 1.6)
    # wood: grain along u
    g, s = tn(40, 5, 2, 21), tn(11, 3, 2, 22); Y, X = np.mgrid[0:N, 0:N]
    for _ in range(16):
        cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .55, ((Y - cy + N / 2) % N - N / 2) * 1.7); g = np.where(d < 6, .5 + .5 * np.sin(d * 1.8), g)
    lum = .74 + .55 * (g - .5) + .25 * (s - .5) + .07 * (f - .5); lum = np.where(g < .26, lum * .66, lum); L[2] = pack(lum, g, s, 1.5)
    # iron: hammer dents, scratches, rust in the patches
    d1, d2, k = cells(520, 31); dent = np.clip(d1 / 6, 0, 1); sc = (tn(2, 90, 1, 32) > .78) & (f > .5); lum = .76 + .24 * (tn(8, 8, 3, 33) - .5) - .14 * (1 - dent) + .06 * (f - .5) + .12 * sc; L[3] = pack(lum, dent * .4 + .1 * f, tn(14, 14, 3, 34), 1.8)
    # brick: 8 x 4 texels, mortar dark
    row = Y // 4; col = (X + (row % 2) * 4) // 8 % (N // 8); hh = np.random.default_rng(41).random((N // 4, N // 8)); b = hh[row, col]; mort = (Y % 4 == 3) | ((X + (row % 2) * 4) % 8 == 7)
    lum = .62 + .42 * b + .16 * (tn(12, 12, 2, 42) - .5) + .10 * (f - .5); gone = (b > .965); lum = np.where(gone, .34, lum); lum = np.where(mort, .40 + .1 * f, lum); L[4] = pack(lum, np.where(mort | gone, 0, .5 + .1 * f), tn(7, 7, 3, 43), .9)
    # gravel: rounded pebbles
    d1, d2, k = cells(3600, 51); e = np.clip((d2 - d1) / 2.2, 0, 1); v = np.random.default_rng(52).random(3600)[k]; lum = (.50 + .46 * v) * (.52 + .48 * e) + .06 * (f - .5); lum = np.where(d1 < 1.0, lum * 1.12, lum); L[5] = pack(lum + .10, e * (.4 + .6 * v), tn(6, 6, 3, 53), .8)
    lum = .78 + .34 * (tn(6, 60, 2, 61) - .5) + .24 * (tn(18, 18, 2, 62) - .5) + .12 * (f - .5); L[6] = pack(lum, tn(18, 18, 2, 62), tn(8, 8, 3, 63), 1.0)
    d1, d2, k = cells(1500, 71); v = np.random.default_rng(72).random(1500)[k]; e = np.clip((d2 - d1) / 2.5, 0, 1); lum = (.40 + .75 * v ** 2) * (.5 + .5 * e); L[7] = pack(lum, e * v, tn(9, 9, 2, 73), .9)
    L[8] = pack(.84 + .06 * ((X + Y) % 2) + .20 * (tn(5, 5, 3, 81) - .5) + .05 * (f - .5), tn(5, 5, 3, 81), tn(9, 9, 3, 82), .8)
    L[9] = pack(.84 + .22 * (tn(10, 10, 3, 91) - .5) + .08 * (f - .5), tn(10, 10, 3, 91), tn(9, 9, 3, 92), 1.2)
    L[10] = pack(.80 + .30 * (tn(24, 24, 2, 101) - .5), tn(24, 24, 2, 101), tn(9, 9, 3, 102), .5)
    c = cracks(34, 24, 110, .25); st = tn(26, 5, 3, 111); lum = .74 + .46 * (st - .5) + .26 * (tn(9, 9, 3, 112) - .5) + .12 * (f - .5); lum = np.where(c > 0, lum * .52, lum); L[11] = pack(lum, st - c * .4, tn(6, 6, 3, 113), 1.8)
    L[12] = pack(.80 + .36 * (tn(60, 60, 1, 121) - .5) + .12 * (f - .5), f, tn(9, 9, 3, 122), .3)
    return np.stack(L)


# --- the floor painting ---------------------------------------------------------------------------------------------------------
PX, X0, Z0, NX, NZ = 40, -1.0, 0.0, 22 * 40, 27 * 40


def floor():
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = np.stack([X, 0 * X, Z], -1); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX))
    n1, n2, n3, sp = fbm(P * .9, 3, 1), fbm(P * 3.3, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); lev = np.array([[level(x, z) for x in range(W)] for z in range(H)]); hi = np.zeros((NZ, NX)); m = (X >= 0) & (X < W) & (Z < H); hi[m] = lev[Z[m].astype(int), X[m].astype(int)]

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c)
        col[:] = b * (1 - t) + c * t; a[:] = np.maximum(a, k) * (k > 0) + a * (k <= 0); a[:] = np.clip(a, 0, 1)
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z)))
    # moss and dirt out of the joints
    out = Z > 20.9
    damp = np.clip((Z - 10) / 14, 0, 1) * .05 + .05 * (Z > 15.5) * (Z < 17); g = n1 * .5 + n2 * .5 + damp - np.minimum(jt * 1.1, .16)
    for t, c in ((.49, (.23, .215, .175)), (.54, (.27, .265, .185)), (.60, (.335, .335, .215))): put((g + .05 * (sp - .5) - .055 * out > t) & (hi < 2.9 * E), np.array(c) * np.where(out[..., None], [.86, .84, .86], 1), .72 - .30 * out)
    # coal dust and scale round the furnace and along the rails
    d = np.hypot((X - 15.2) * .8, Z - 13.6); r = np.where(Z > 12.9, np.abs(X - 2.5), np.minimum(np.abs(Z - 12.5), 9)); r = np.where((X < 2.2) & (Z < 12.9), 9, r); dust = np.clip(1.25 - d / 4.6, 0, 1) * .8 + np.clip(.62 - r * .9, 0, .6) * (Z > 12) * (Z < 18.0)
    k = np.clip((dust + (n2 - .5) * 1.5 + (n1 - .5) * .9) * 1.5, 0, 1); put((hi == E) & (k > .10), np.array([.150, .135, .130]) * (.8 + .5 * n3[..., None]), np.floor(k * 4 + sp * .5) / 4 * .80)
    # rust running from the iron kerbs
    ch = np.minimum(np.where((X > 11.2) & (X < 15), np.abs(Z - 13.5), 9), np.where((Z > 13.2) & (Z < 16.2), np.abs(X - 11.5), 9)); k = np.clip((.95 - ch) * 1.4 + (n2 - .5) * 2.0, 0, 1) * (ch > .40); put((hi == E) & (k > .25), np.array([.40, .235, .155]) * (.75 + .5 * n3[..., None]), k * .55)
    # soot of the braziers and trampled ways
    for x, z in ((8.8, 6.4), (11.2, 6.4), (9.5, 8.5)): q = np.hypot(X - x, Z - z); put((q < .7) & (n2 + q * .3 < .62), np.array([.17, .15, .15]), .55)
    way = np.exp(-((X - 10 - .25 * np.sin(Z * .8)) / .9) ** 2) * (hi == 2 * E) * (Z > 6) * (Z < 11); put(way * (.4 + n1) > .42, np.array([.60, .57, .53]), .22)
    # gunnery circle under each ballista
    for bx in (3.5, 16.5):
        q = np.hypot(X - bx, Z - 8.5); an = np.arctan2(X - bx, Z - 8.5); worn = n2 > .36; put((np.abs(q - 1.36) < .035) & worn, np.array([.72, .64, .50]), .75); put((np.abs(q - 1.22) < .022) & worn, np.array([.60, .17, .16]), .75); put((np.abs(q - 1.29) < .06) & (np.abs((an * 12 / np.pi) % 1 - .5) < .10) & worn, np.array([.72, .64, .50]), .75)
    # inlay before the citadel: anvil and fire in a ring of iron
    cx, cz = 10.0, 2.55; q = np.hypot(X - cx, Z - cz); an = np.arctan2(X - cx, Z - cz); worn = n2 > .30; gold, red, dk, ivory = rgb("#b98f45"), rgb("#7d2027"), rgb("#33333b"), rgb("#b9ada0")
    put((q < 1.95) & worn, dk, .86)
    for r0, r1, c in ((1.86, 1.95, gold), (1.62, 1.66, gold), (.98, 1.03, gold)): put((q > r0) & (q < r1) & worn, c, .9)
    tooth = np.abs(((an / (2 * np.pi / 24)) % 1) - .5) < .20; put((q > 1.68) & (q < 1.84) & tooth & worn, ivory, .82); ray = np.abs(((an / (2 * np.pi / 12)) % 1) - .5) * 2; put((q > 1.05) & (q < 1.60) & (ray < (1.60 - q) / .62) & worn, red, .88); put((q > 1.05) & (q < 1.60) & (1 - ray < (q - 1.05) / 1.1) & worn, ivory * .8, .75)
    # crimson runner: from the portal down the great stair
    u = (X - 10 - .015 * np.sin(Z * 2.3)) / .74; run = (np.abs(u) < 1 + .06 * (n3 - .5)) & (Z > 1.02) & (Z < 7.15 + .16 * np.sin(X * 9) + .3 * (n2 - .5)); hole = (fbm(P * 2.4, 3, 9) > .73) & (Z > 4.4); run &= ~hole
    weave = (.84 + .16 * ((xx + zz) % 2) + .34 * (n2 - .5))[..., None]; b = rgb("#8f1d27") * weave; au = np.abs(u); b = np.where(((au > .80) & (au < .90))[..., None], rgb("#c79a45") * weave, b); b = np.where((np.abs(au - .68) < .018)[..., None], rgb("#c79a45") * weave, b)
    dm = au / .50 + np.abs((Z * .72) % 1 - .5) / .40; b = np.where(((dm < 1) & (dm > .82))[..., None], rgb("#b98a3c") * weave, b); b = np.where((dm < .46)[..., None], rgb("#4d0f18") * weave, b); dirt = np.clip((n1 - .46) * 3 + (Z > 5.5) * .15, 0, .5)[..., None]; b = b * (1 - dirt) + np.array([.24, .17, .16]) * dirt
    col[run] = b[run]; a[run] = 1.0
    keep = run.copy()
    for _ in range(900):                               # ash flakes, cinders, straw
        i, j = Q.integers(2, NZ - 2), Q.integers(2, NX - 3)
        if keep[i, j] and Q.random() < .8: continue
        c = ((.52, .50, .49), (.12, .11, .12), (.62, .53, .32))[Q.integers(3)]; col[i, j] = c; a[i, j] = .9
        if c[2] == .32: col[i, j + 1] = np.array(c) * .85; a[i, j + 1] = .9
    a[~keep] = np.minimum(a[~keep], .94); rim = np.clip(np.minimum(np.minimum(X + .9, 20.9 - X), 26.8 - Z) / 1.6 + (n2 - .5) * .7, 0, 1); a = np.where(out, a * rim, a)
    return np.concatenate([np.clip(col, 0, 1), a[..., None]], -1), dict(x0=X0, z0=Z0, w=NX / PX, h=NZ / PX)
