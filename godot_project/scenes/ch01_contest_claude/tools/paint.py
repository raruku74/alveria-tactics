"""Pixel textures of the contest chapter: stone and timber grain, the floor painting (mosaic, carpet, moss) and foliage."""
import numpy as np, os
from PIL import Image
from forge import fbm, noise3, unit

R = np.random.default_rng(44)


def save(path, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), "RGBA" if a.shape[-1] == 4 else "RGB").save(path)


def tile_noise(n, freq, oct=3, seed=0, stretch=(1, 1)):
    """Seamless fbm on an n x n texture (torus sampling)."""
    out = np.zeros((n, n)); amp = 1; tot = 0
    r = np.random.default_rng(seed)
    for o in range(oct):
        fy, fx = max(1, int(freq * 2 ** o * stretch[0])), max(1, int(freq * 2 ** o * stretch[1]))
        g = r.random((fy, fx))
        y, x = np.arange(n) / n * fy, np.arange(n) / n * fx
        iy, ix = np.floor(y).astype(int), np.floor(x).astype(int); ty, tx = y - iy, x - ix
        ty, tx = (ty * ty * (3 - 2 * ty))[:, None], (tx * tx * (3 - 2 * tx))[None]
        a = g[iy % fy][:, ix % fx]; b = g[iy % fy][:, (ix + 1) % fx]; c = g[(iy + 1) % fy][:, ix % fx]; d = g[(iy + 1) % fy][:, (ix + 1) % fx]
        out += amp * ((a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty); tot += amp; amp *= .55
    return out / tot


def slope(h):
    return np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)


def grain(lum, h, extra, k=2.2):
    dx, dy = slope(h)
    return np.stack([lum, np.clip(.5 - dx * k, 0, 1), np.clip(.5 - dy * k, 0, 1), extra], -1)


def stone():
    n = 256
    big, mid, fine = tile_noise(n, 5, 3, 1), tile_noise(n, 20, 2, 2), R.random((n, n))
    h = .55 * big + .35 * mid + .10 * fine
    pits = (tile_noise(n, 48, 1, 3) > .80) & (fine > .25)
    crack = np.zeros((n, n))
    for _ in range(15):                        # wandering hairline cracks
        x, y, a = R.uniform(0, n), R.uniform(0, n), R.uniform(0, 6.28)
        for i in range(int(R.uniform(14, 60))):
            crack[int(y) % n, int(x) % n] = 1
            a += R.normal(0, .42); x += np.cos(a); y += np.sin(a)
            if R.random() < .03: a += R.choice([-1, 1]) * 1.1
    h = h - pits * .22 - crack * .35
    lum = .80 + .30 * (big - .5) + .26 * (mid - .5) + .10 * (fine - .5)
    lum = np.where(pits, lum * .74, lum); lum = np.where(crack > 0, lum * .52, lum)
    edge = np.roll(crack, 1, 0) * (1 - crack); lum = np.where(edge > 0, lum * 1.10, lum)
    lum = np.round(lum * 22) / 22
    return grain(np.clip(lum, 0, 1), h, tile_noise(n, 9, 3, 9))


def wood():
    n = 128
    g = tile_noise(n, 30, 2, 21, (1, .10)); s = tile_noise(n, 9, 2, 22, (1, .22)); fine = R.random((n, n))
    y, x = np.mgrid[0:n, 0:n]
    for _ in range(7):                         # knots bend the grain
        cx, cy = R.integers(0, n, 2); d = np.hypot((x - cx + n / 2) % n - n / 2, ((y - cy + n / 2) % n - n / 2) * 1.9)
        g = np.where(d < 7, .5 + .5 * np.sin(d * 1.7), g)
    lum = .74 + .42 * (g - .5) + .22 * (s - .5) + .06 * (fine - .5)
    lum = np.where(g < .22, lum * .70, lum); lum = np.round(lum * 18) / 18
    return grain(np.clip(lum, 0, 1), g, s, 1.4)


# --- floor painting: x 0..17, z -2..15 at 32 px per metre ------------------------------------------------------------
FP, FZ0 = 32, -2.0


def floor():
    N = 17 * FP
    zz, xx = np.mgrid[0:N, 0:N]; X, Z = (xx + .5) / FP, (zz + .5) / FP + FZ0
    rgb = np.zeros((N, N, 3)); a = np.zeros((N, N))
    p3 = lambda s, o=0: np.stack([X * s + o, Z * s, 0 * X + o], -1)
    n1, n2, n3 = fbm(p3(1.1), 3), fbm(p3(3.1, 5), 3), fbm(p3(9.0, 2), 2)
    speck = R.random((N, N))

    def put(m, c, k=1.0):
        c = np.asarray(c, float); k = np.broadcast_to(np.asarray(k, float), m.shape)
        rgb[m] = (rgb * (1 - k[..., None]) * (a > 0)[..., None] + (c if c.ndim == 3 else c[None, None]) * np.where(a > 0, k, 1)[..., None])[m] if c.ndim == 3 else rgb[m] * 0 + c
        a[m] = np.maximum(a[m], k[m])
    # inlaid rosette before the altar
    cx, cz = 8.5, 2.5; r = np.hypot(X - cx, Z - cz); th = np.arctan2(X - cx, Z - cz)
    blue, gold, ivory, red, teal = np.array([.16, .30, .50]), np.array([.80, .60, .28]), np.array([.86, .82, .72]), np.array([.56, .17, .16]), np.array([.16, .44, .46])
    worn = n2 > .33
    m = (r < 1.44) & worn
    put(m, blue, .82)
    for q0, q1, c in ((1.34, 1.44, gold), (1.22, 1.27, ivory), (.62, .66, gold), (.18, .22, ivory)): put((r > q0) & (r < q1) & worn, c, .85)
    star = r < .62 + .56 * np.abs(((th / (2 * np.pi / 16)) % 1) - .5) * 2 * (np.floor(th / (2 * np.pi / 16)) * 0 + 1)
    put((r > .66) & star & worn, ivory, .80); put((r > .66) & (r < .60 + .44 * np.abs(((th / (2 * np.pi / 16) + .5) % 1) - .5) * 2) & worn, red, .80)
    put((r < .62) & (np.abs(((th / (2 * np.pi / 8)) % 1) - .5) * 2 > .5 + r * .3) & (r > .22) & worn, teal, .82); put((r < .18) & worn, gold, .9)
    # border bands of the chancel, terrace and the drowned nave
    def band(x0, x1, z0, z1, w, c, k):
        m = (X > x0) & (X < x1) & (Z > z0) & (Z < z1); inn = (X > x0 + w) & (X < x1 - w) & (Z > z0 + w) & (Z < z1 - w)
        put(m & ~inn & (n2 > .40), c, k)
    band(3.32, 13.68, .30, 3.72, .10, gold, .60); band(3.50, 13.50, .48, 3.54, .05, blue, .62)
    band(4.22, 12.78, 5.24, 6.78, .08, gold, .52)
    for x0, x1 in ((1.3, 6.7), (10.3, 13.7)):
        k = (np.floor(X * 2) + np.floor(Z * 2)) % 2 == 0
        q = np.hypot((X * 1) % 1 - .5, (Z * 1) % 1 - .5)
        m = (X > x0) & (X < x1) & (Z > 7.2) & (Z < 12.8) & (n1 > .36)
        put(m & (np.abs(q - .36) < .035), ivory, .60); put(m & (q < .13), gold, .62); put(m & (q >= .13) & (q < .325) & k, teal, .42); put(m & (q >= .13) & (q < .325) & ~k, red * .9, .36)
    # crimson runner of the occupation: altar, great stair, terrace, causeway
    cxl = 8.5 + .02 * np.sin(Z * 2.1); u = (X - cxl) / .56
    ragged = .05 * (n3 - .5) * 4
    run = (np.abs(u) < 1 + ragged * .35) & (Z > .55) & (Z < 8.55 + .5 * (n2 - .5) + .35 * np.sin(X * 23))
    hole = (fbm(p3(2.6, 9), 3) > .70) & (Z > 4.9)
    run &= ~hole
    weave = .86 + .14 * ((xx + zz) % 2) + .30 * (n2 - .5)
    base = np.array([.60, .095, .115]) * weave[..., None]
    base = np.where((np.abs(np.abs(u) - .84) < .055)[..., None], np.array([.86, .62, .26]) * weave[..., None], base)
    dm = np.abs(u) / .52 + np.abs((Z * .86) % 1 - .5) / .40
    base = np.where(((dm < 1) & (dm > .80))[..., None], np.array([.84, .58, .24]) * weave[..., None], base)
    base = np.where((dm < .42)[..., None], np.array([.32, .05, .08]) * weave[..., None], base)
    dirt = np.clip((n1 - .45) * 3, 0, .55)[..., None]
    base = base * (1 - dirt) + np.array([.30, .20, .17]) * dirt
    rgb[run] = base[run]; a[run] = 1.0
    carpet = run.copy()
    # moss creeping out of the joints, thicker towards the water
    joint = np.minimum(np.abs(X - np.round(X)), np.abs(Z - np.round(Z)))
    half = np.minimum(np.abs(X * 2 - np.round(X * 2)), np.abs(Z * 2 - np.round(Z * 2))) / 2
    damp = np.clip((Z - 3.0) / 8, 0, 1) * .055
    g = n1 * .55 + n2 * .45 + damp - np.minimum(joint * .95, half * 1.25) - .055 - .05 * (a > 0)
    for t, c in ((.47, (.25, .31, .16)), (.51, (.33, .41, .19)), (.56, (.45, .53, .25))):
        m = (g + .05 * (speck - .5) > t) & ~carpet
        rgb[m] = np.array(c) * (.85 + .3 * speck[m])[:, None]; a[m] = .92
    # drifted petals
    for _ in range(420):
        x, z = R.integers(2, N - 2), R.integers(2, N - 2)
        c = np.array([.95, .90, .84]) if R.random() < .7 else np.array([.94, .76, .72])
        rgb[z, x] = c; a[z, x] = .95
        if R.random() < .5: rgb[z, x + 1] = c * .86; a[z, x + 1] = .95
    a[carpet & (a < .99)] = 1.0
    a[~carpet] = np.minimum(a[~carpet], .95)
    return np.concatenate([rgb, a[..., None]], -1)


# --- foliage atlas: 8 cells of 64 px ------------------------------------------------------------------------------------
def leaf_stamp(cv, x, y, ang, L, W, pal, shade):
    n = int(L * 2) + 1
    for i in range(n):
        t = i / (n - 1); w = W * np.sin(np.pi * min(1, .12 + t * .9)) ** .8
        cx, cy = x + np.cos(ang) * L * t, y + np.sin(ang) * L * t
        for j in np.arange(-w, w + .01, .5):
            px, py = int(round(cx - np.sin(ang) * j)), int(round(cy + np.cos(ang) * j))
            if 0 <= px < 64 and 0 <= py < 64:
                k = shade + (.9 if j < -.2 else (-.7 if j > w * .4 else 0)) + (.5 if t > .75 else 0)
                cv[py, px] = (*pal[int(np.clip(round(k), 0, len(pal) - 1))], 1)


def hexes(*h): return [tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)) for s in h]


IVY = hexes("131f1d", "1d352a", "2c4f33", "43703a", "658f42", "93ad50")
BLOOM = hexes("5c4a5e", "9a7f92", "d2b6bd", "f2e0dc", "fff6ea", "ffffff")
REED = hexes("1f2c24", "37452d", "566239", "7b7f44", "a39a54", "c6b66c")
LILY = hexes("14302c", "1f4a3c", "2f6a4c", "4b8c58", "7bb06a", "b8d68c")


def foliage():
    A = np.zeros((128, 256, 4)); r = np.random.default_rng(8)
    def cell(i): return A[(i // 4) * 64:(i // 4) * 64 + 64, (i % 4) * 64:(i % 4) * 64 + 64]
    # 0,1 leafy clump   2 blossom clump   3 ivy curtain   4 reeds   5 fern/grass   6 lily pads   7 lily flower
    # Drawn at 32 px and doubled: from the battle camera one card texel of this art lands on one screen pixel.
    def lobes(pal, n, rad, leafy, seed, dots=0):
        q = np.random.default_rng(seed); c = np.zeros((32, 32, 4)); yy, xx = np.mgrid[0:32, 0:32]
        blobs = [(16 + 9.0 * np.sqrt(q.random()) * np.cos(t), 16.5 + 8.4 * np.sqrt(q.random()) * np.sin(t), q.uniform(*rad)) for t in np.linspace(0, 6.28 * 2.6, n)]
        for bx, by, br in sorted(blobs, key=lambda b: b[1] * .7 + b[2]):
            ang = np.arctan2(yy - by, xx - bx); d = np.hypot(xx - bx, (yy - by) * 1.12)
            edge = br * (1 + leafy * np.sign(np.sin(ang * 7 + bx)))
            m = d < edge
            lum = 2.5 - ((xx - bx) * .55 + (yy - by) * .95) / br * 1.75 - (by - 13) / 11.0
            lum += .75 * (((xx * 2 + yy * 3 + int(bx)) % 5) == 0) - .55 * (((xx + yy * 2 + int(by)) % 4) == 0)
            lum -= 1.6 * (d > edge - 1.0) * ((yy - by) > br * .1)
            c[m] = np.concatenate([np.array(pal)[np.clip(np.round(lum), 0, 5).astype(int)][m], np.ones((m.sum(), 1))], 1)
        for _ in range(dots):
            x, y = q.integers(6, 26, 2)
            if c[y, x, 3] > 0: c[y, x] = (*IVY[3], 1); c[y, min(31, x + 1)] = (*IVY[2], 1)
        return c.repeat(2, 0).repeat(2, 1)
    cell(0)[:] = lobes(IVY, 11, (3.6, 5.6), .10, 3); cell(1)[:] = lobes(IVY, 9, (3.2, 5.2), .13, 12)
    cell(2)[:] = lobes(BLOOM, 14, (3.0, 4.8), .12, 21, 5)
    q = np.random.default_rng(6); c = np.zeros((32, 32, 4))
    # ivy: single heart-shaped leaves on strings; the top is uneven, the bottom thins out, the wall shows between
    leaf = {(0, 0): 1, (1, 0): .6, (2, 0): 0, (-1, 1): .8, (0, 1): .7, (1, 1): .2, (2, 1): -.5, (0, 2): -.3, (1, 2): -1.1}
    items = []
    for k in range(8):
        x, y, L = 2.0 + k * 4.0 + q.uniform(-.9, .9), q.uniform(0, 5.5), q.uniform(15, 31)
        while y < L:
            t = y / 31
            for side in (-1, 1):
                if q.random() < .97 - t * .55: items.append((y + q.uniform(-.6, .6), x + side * q.uniform(.6, 2.2), 3.9 - t * 2.5 + q.uniform(-.75, .75)))
            x += q.uniform(-.6, .6); y += q.uniform(1.7, 2.7)
    for y, x, lum in sorted(items, reverse=True):
        for (dx, dy), k in leaf.items():
            px, py = int(round(x)) + dx - 1, int(round(y)) + dy
            if 0 <= px < 32 and 0 <= py < 32: c[py, px] = (*IVY[int(np.clip(round(lum + k * .9), 0, 5))], 1)
    cell(3)[:] = c.repeat(2, 0).repeat(2, 1)
    # reeds, also at 32 px: broad blades in front of thin ones, only a few cattails
    q = np.random.default_rng(15); c = np.zeros((32, 32, 4))
    for k in range(17):
        front = k / 16; x, h, b = q.uniform(6, 26), q.uniform(13, 30) * (1 - .30 * front), q.uniform(-7, 7)
        for i in range(int(h * 2)):
            t = i / (h * 2); px, py = int(round(x + b * t * t)), int(31 - h * t)
            lum = .3 + 1.3 * front + t * 2.6
            for ox in ((0, 1) if t < .55 and front > .35 else (0,)):
                if 0 <= px + ox < 32: c[py, px + ox] = (*REED[int(np.clip(round(lum - ox * .9), 0, 5))], 1)
        if k in (1, 4, 7) and h > 18:
            px, py = int(np.clip(round(x + b), 1, 30)), int(31 - h)
            for i in range(4): c[py + i, px] = (*hexes("6b4a30", "5a3b28", "5a3b28", "432b22")[i], 1)
    cell(4)[:] = c.repeat(2, 0).repeat(2, 1)
    cv = cell(5)
    for k in range(34):
        ang = r.uniform(-2.75, -.39); L = r.uniform(12, 34); x, y = 32 + r.uniform(-9, 9), 63
        for i in range(int(L * 1.6)):
            t = i / (L * 1.6); ang2 = ang + (.9 if ang > -1.57 else -.9) * t * .8
            x += np.cos(ang2) * .62; y += np.sin(ang2) * .62
            if 0 <= int(x) < 64 and 0 <= int(y) < 64:
                cv[int(y), int(x)] = (*IVY[int(np.clip(1.4 + t * 3.6 + r.uniform(-.5, .5), 0, 5))], 1)
                if i % 3 == 0 and t < .8 and int(x) + 1 < 64: cv[int(y), int(x) + 1] = (*IVY[2], 1)
    cv = cell(6)
    yy, xx = np.mgrid[0:64, 0:64]
    for (x, y, q) in ((22, 24, 15), (45, 38, 12), (20, 50, 9), (47, 14, 8), (34, 55, 6)):
        d = np.hypot(xx - x, yy - y); an = np.arctan2(yy - y, xx - x); cut = r.uniform(-3, 3); k = np.abs((an - cut + np.pi) % (2 * np.pi) - np.pi) > .28
        m = (d < q) & k; vein = np.abs(np.sin(an * 5)) < .16
        idx = np.clip(3.2 - (yy - y + xx - x) / q * .8 - (d > q - 1.4) * -1.2 - vein * 1.1, 0, 5).astype(int)
        cv[m] = np.concatenate([np.array(LILY)[idx[m]], np.ones((m.sum(), 1))], 1)
    cv = cell(7)
    for ring, L, sh in ((9, 15, 2.4), (8, 11, 3.6), (6, 7, 4.8)):
        for k in range(ring): leaf_stamp(cv, 32, 44, -np.pi * (.06 + .88 * (k + .5) / ring), L, 3.0, BLOOM, sh)
    cv[42:45, 29:36] = (*hexes("f3c24a")[0], 1)
    return A


def all_textures(out):
    save(os.path.join(out, "stone.png"), stone()); save(os.path.join(out, "wood.png"), wood())
    save(os.path.join(out, "floor.png"), floor()); save(os.path.join(out, "foliage.png"), foliage())


if __name__ == "__main__":
    import sys
    all_textures(sys.argv[1])
