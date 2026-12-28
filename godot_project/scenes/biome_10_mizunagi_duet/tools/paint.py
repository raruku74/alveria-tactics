"""Pixel textures at 40 texels per metre: one grain layer per material (light, slope x, slope y, patches) and the painting on the floors."""
import numpy as np
from mason import fbm, noise3, rgb, KIND
from board import *
import shore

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
    L = [None] * len(KIND); f = Q.random((N, N)); pat = tn(5, 5, 3, 9); Y, X = np.mgrid[0:N, 0:N]
    # stone: worn granite, speckled
    big, mid = tn(6, 6, 3, 1), tn(22, 22, 2, 2); c = cracks(12, 10, 40); pit = (tn(50, 50, 1, 3) > .80) & (f > .3); h = .5 * big + .36 * mid + .10 * f - pit * .25 - c * .35
    lum = .80 + .32 * (big - .5) + .24 * (mid - .5) + .12 * (f - .5); lum = np.where(pit, lum * .76, lum); lum = np.where(c > 0, lum * .58, lum); lum = np.where((np.roll(c, 1, 0) > 0) & (c == 0), lum * 1.10, lum); L[0] = pack(lum, h, pat)
    # paving: worn smooth
    big, mid = tn(5, 5, 3, 11), tn(26, 26, 2, 12); c = cracks(8, 14, 50, .3); pit = (tn(60, 60, 1, 13) > .84) & (f > .4); h = .6 * big + .25 * mid + .05 * f - pit * .2 - c * .35
    lum = .83 + .22 * (big - .5) + .16 * (mid - .5) + .06 * (f - .5); lum = np.where(pit, lum * .84, lum); lum = np.where(c > 0, lum * .64, lum); L[1] = pack(lum, h, tn(6, 6, 3, 19), 1.5)
    # wood: grain along u
    g, s = tn(40, 5, 2, 21), tn(11, 3, 2, 22)
    for _ in range(14): cx, cy = Q.integers(0, N, 2); d = np.hypot(((X - cx + N / 2) % N - N / 2) * .55, ((Y - cy + N / 2) % N - N / 2) * 1.7); g = np.where(d < 6, .5 + .5 * np.sin(d * 1.8), g)
    lum = .78 + .46 * (g - .5) + .22 * (s - .5) + .06 * (f - .5); lum = np.where(g < .26, lum * .72, lum); L[2] = pack(lum, g, s, 1.4)
    d1, d2, k = cells(520, 31); dent = np.clip(d1 / 6, 0, 1); lum = .80 + .20 * (tn(8, 8, 3, 33) - .5) - .10 * (1 - dent) + .05 * (f - .5); L[3] = pack(lum, dent * .4 + .1 * f, tn(14, 14, 3, 34), 1.5)
    # lacquer: brushed vermilion with fine checks along the grain and worn places
    g = tn(34, 4, 2, 41); chk_ = (tn(70, 5, 1, 42) > .80) & (f > .25); lum = .84 + .20 * (g - .5) + .14 * (tn(5, 5, 3, 43) - .5); lum = np.where(chk_, lum * .74, lum); L[4] = pack(lum, g * .6 - chk_ * .4, tn(8, 8, 3, 44), 1.1)
    # sand: grains, soft hollows
    big = tn(9, 9, 3, 51); lum = .84 + .13 * (big - .5) + .11 * (tn(48, 48, 1, 52) - .5) + .05 * (f - .5); lum = np.where(f > .988, lum * .74, lum); lum = np.where(f < .010, lum * 1.12, lum); L[5] = pack(lum, big * .8 + .10 * tn(48, 48, 1, 52), tn(6, 6, 3, 53), 1.3)
    # smoked tiles: columns of round cover tiles every 8 texels, a step every 8 texels down the slope
    row = Y // 8; r = np.random.default_rng(61).random((N // 8, N // 8)); tone_ = r[row, X // 8]; cx = X % 8; cy = Y % 8; prof = np.array([0, .15, .62, .95, 1.0, .82, .38, .06])[cx]; shade = np.array([.62, .70, .92, 1.16, 1.22, 1.02, .78, .60])[cx]; lip = np.array([1.12, 1.0, 1.0, 1.0, 1.0, .98, .92, .58])[cy]
    lum = .74 * shade * lip * (.86 + .26 * tone_) + .05 * (f - .5); L[6] = pack(lum, prof * 1.0 - (cy == 7) * .25, tn(7, 7, 3, 63), .55)
    # plaster: nearly even, rain streaks near the foot come from the shader
    lum = .89 + .10 * (tn(5, 5, 3, 71) - .5) + .05 * (tn(30, 30, 1, 72) - .5) + .02 * (f - .5); L[7] = pack(lum, tn(30, 30, 1, 72) * .4, tn(6, 6, 3, 73), .6)
    L[8] = pack(.86 + .05 * ((X + Y) % 2) + .16 * (tn(5, 5, 3, 81) - .5) + .04 * (f - .5), tn(5, 5, 3, 81), tn(9, 9, 3, 82), .8)
    L[9] = pack(.84 + .22 * (tn(10, 10, 3, 91) - .5) + .08 * (f - .5), tn(10, 10, 3, 91), tn(9, 9, 3, 92), 1.2)
    L[10] = pack(.86 + .14 * (tn(10, 10, 2, 101) - .5) - .10 * (Y % 4 == 0), tn(24, 24, 2, 101), tn(9, 9, 3, 102), .4)
    c = cracks(26, 24, 100, .25); st = tn(18, 6, 3, 111); lum = .80 + .34 * (st - .5) + .20 * (tn(9, 9, 3, 112) - .5) + .10 * (f - .5); lum = np.where(c > 0, lum * .60, lum); L[11] = pack(lum, st - c * .4, tn(6, 6, 3, 113), 1.6)
    # needles: short strokes; blossom: small round petals
    ne = tn(64, 22, 1, 121) * .5 + tn(22, 64, 1, 122) * .5; lum = .80 + .56 * (ne - .5) + .10 * (f - .5); L[12] = pack(lum, ne, tn(9, 9, 3, 123), .8)
    d1, d2, k = cells(2600, 131); v = np.random.default_rng(132).random(2600)[k]; e = np.clip((d2 - d1) / 2.4, 0, 1); lum = (.80 + .22 * v) * (.74 + .26 * e); L[13] = pack(lum, e * .5, v, .6)
    return np.stack(L)


# --- the floor painting ---------------------------------------------------------------------------------------------------------
PX, X0, Z0, NX, NZ = 40, -1.0, -1.0, 30 * 40, 18 * 40


def floor():
    zz, xx = np.mgrid[0:NZ, 0:NX]; X, Z = X0 + (xx + .5) / PX, Z0 + (zz + .5) / PX; P = np.stack([X, 0 * X, Z], -1); col = np.zeros((NZ, NX, 3)); a = np.zeros((NZ, NX)); bed = shore.bed(X, Z)
    n1, n2, n3, sp = fbm(P * .9, 3, 1), fbm(P * 3.3, 3, 2), fbm(P * 9, 2, 3), Q.random((NZ, NX)); S = np.full((NZ, NX), " "); on = (X >= 0) & (X < W) & (Z >= 0) & (Z < H); grid = np.array([list(r) for r in ROWS]); S[on] = grid[Z[on].astype(int), X[on].astype(int)]
    isin = lambda s: np.isin(S, list(s)); one, two = isin("1CeEkK") & ~isin("E"), isin("2FcES"); one = isin("1Cekv") | isin("K"); sand = isin(".lofnBputAdr") | ~on; low = np.clip((-.10 - bed) / .4, 0, 1)

    def put(mask, c, k):
        c = np.broadcast_to(np.asarray(c, float), col.shape); k = np.clip(np.broadcast_to(np.asarray(k, float), a.shape), 0, 1) * mask; t = k[..., None]; b = np.where((a > 0)[..., None], col, c); col[:] = b * (1 - t) + c * t; a[:] = np.clip(np.maximum(a, k), 0, 1)
    jt = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z)))
    # ripple marks: the tide combs the flats, crests light, hollows dark
    wx = X + .55 * (fbm(P * .7, 3, 71) - .5) * 2; ph = (wx * .92 + Z * .30 + .10 * np.sin(Z * 2.3 + X)) / .185; rip = np.sin(ph * 2 * np.pi); brk = fbm(P * [1.4, 1, 1.4], 2, 72)
    flats = sand & (bed < -.20) & (bed > -1.0); k = np.clip((brk - .34) * 4, 0, 1) * np.where(isin("t"), 1, .55); put(flats & (rip > .55), rgb("#b39c78"), .45 * k); put(flats & (rip < -.62), rgb("#5f4f3d"), .45 * k)
    # what the last tide left: a dark line of weed, foam-dried salt above it
    edge = np.abs(bed + .055 + .03 * (n1 - .5)); put(sand & (np.hypot(*np.gradient(bed)) * PX > .12) & (edge < .030) & (n2 > .47) & (sp > .30), np.array([.42, .36, .24]) * (.8 + .5 * n3[..., None]), .46); steep = np.hypot(*np.gradient(bed)) * PX > .20; put(sand & steep & (np.abs(bed + .018) < .012) & (n2 > .40), rgb("#c2b08c"), .40)
    put(sand & (bed > -.06) & (sp > .9965), rgb("#efe6d4"), .9); put(sand & (bed < -.2) & (sp > .9972), rgb("#d8ccb6"), .8)
    # the way people really go: a trodden, slightly darker band with footprints
    way = np.exp(-((Z - 9.15 - .30 * np.sin(X * .55)) / .55) ** 2) * sand * (X < 21.2); put(way * (.35 + n1) > .42, np.array([.55, .47, .355])[None, None] * (1 - .16 * low[..., None]), .26)
    r = np.random.default_rng(5)
    for i in range(150):
        x = r.uniform(-.6, 21); z = 9.15 + .30 * np.sin(x * .55) + r.normal(0, .34); i0, j0 = int((x - X0) * PX), int((z - Z0) * PX); q = r.integers(0, 2) * 5
        for dx, dz in ((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (3, 0)):
            jj, ii = j0 + dz + q, i0 + dx
            if 0 <= ii < NX and 0 <= jj < NZ and sand[jj, ii]: put_ = (jj, ii); col[put_] = np.array([.44, .37, .285]); a[put_] = max(a[put_], .52)
    # terraces: moss from the joints and the walls, needles below the pines
    g = n1 * .55 + n2 * .45 - np.minimum(jt * .9, .15)
    for t, c in ((.44, (.27, .29, .165)), (.50, (.32, .36, .19)), (.57, (.40, .45, .23))): put((g + .05 * (sp - .5) > t) & one, np.array(c), .62)
    for t, c in ((.485, (.31, .32, .21)), (.535, (.36, .40, .23))): put((g + .04 * (sp - .5) > t) & two, np.array(c), .60)
    for z in range(H):
        for x in range(W):
            if sym(x, z) == "f": q = np.hypot(X - x - .66, (Z - z - .30) * 1.15); [put(sand & (q * .62 + (n1 - .5) * 1.5 + (n2 - .5) * .7 < t), rgb(c), k_) for t, c, k_ in ((.62, "#8b8154", .55), (.48, "#73793f", .62), (.34, "#5f6b36", .62))]
            if sym(x, z) in "fe": q = np.hypot(X - x - .66, Z - z - .30); put((q < 1.05) & (n3 + q * .36 < .72) & (sp > .35), rgb("#7d6440"), .55)
            if sym(x, z) == "E": q = np.hypot(X - x - .62, Z - z - .5); put((q < 1.5) & (sp > .80 + .10 * q) & (S != "~"), rgb("#f3c6d2"), .92)
    put(two & (sp > .9955), rgb("#f3c6d2"), .9); put(one & (sp > .9980), rgb("#f3c6d2"), .85)
    # the board: a thin, broken line round every tile people can stand on, so that sand can be counted like paving
    line = (jt < .5 / PX + .001) & isin(".lofnButArp1CekK") & (n2 > .30); put(line, np.where(low[..., None] > .5, rgb("#4d3f31"), rgb("#75624a")), .46)
    return np.concatenate([col, a[..., None]], -1), dict(x0=X0, z0=Z0, w=NX / PX, h=NZ / PX)


# --- what the water has to know ----------------------------------------------------------------------------------------------------
SEA = dict(x0=-14.0, z0=-22.0, w=56.0, h=50.0, res=8)


def sea(round_):
    """Per spot: height of the bed, distance to the nearest thing that stands in the water, distance to the nearest dry land (all in metres), slope of the bed."""
    from scipy.ndimage import distance_transform_edt
    r = SEA["res"]; nx, nz = int(SEA["w"] * r), int(SEA["h"] * r); X, Z = np.meshgrid(SEA["x0"] + (np.arange(nx) + .5) / r, SEA["z0"] + (np.arange(nz) + .5) / r); b = shore.bed(X, Z); d = np.full(X.shape, 4.0)
    for o in round_:
        if o[0] == "disc": d = np.minimum(d, np.hypot(X - o[1], Z - o[2]) - o[3])
        else: dx, dz = np.maximum(o[1] - X, X - o[3]), np.maximum(o[2] - Z, Z - o[4]); d = np.minimum(d, np.hypot(np.maximum(dx, 0), np.maximum(dz, 0)) + np.minimum(np.maximum(dx, dz), 0))
    land = distance_transform_edt(b < -.02) / r
    return np.stack([b, np.clip(d, -.5, 4), np.clip(land, 0, 8), np.hypot(*np.gradient(b, 1 / r))], -1).astype("<f2"), nx, nz
