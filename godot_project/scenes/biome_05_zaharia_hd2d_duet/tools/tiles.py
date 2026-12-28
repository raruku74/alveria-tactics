"""The glazed tiles of Zaharia, drawn by geometry alone: eight-pointed stars, crosses, straps, water drops and leaves. No letters, no
signs of any real faith. Every sheet is 2 m x 2 m at 512 texels per metre and repeats without a seam.

  0 medallion   one quarter of a 4 m star floor, mirrored by the shader
  1 star field  eight-pointed stars and crosses, 0.5 m apart
  2 bands       v 0..0.50 vine, 0.50..0.75 star chain, 0.75..0.875 chevrons, 0.875..1.0 fillet, 1.0..2.0 glazed bricks among sandstone
  3 dome        small glazed bricks with a lozenge pattern
  4 lattice     large stars held by golden straps, for tall wall panels

colour: rgb + metal (1 = gilt, 0 = glaze, 0.25 = bare clay).   relief: slope u, slope v, gloss, height."""
import os
import numpy as np
from small import blur, sample

S, M = 1024, 2.0                                   # texels and metres of a sheet
SS = int(os.environ.get("FINE", "2"))                # drawn twice as fine, then averaged
hexa = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
LAPIS, DEEP, COBALT, TURQ, AQUA, IVORY, GOLD, MADDER, NIGHT, CLAY, SAND = (hexa(h) for h in ("#1d3f96", "#122a6b", "#2f62c4", "#1f9fae", "#5fc7c4", "#f1e6cc", "#dca63e", "#b5402c", "#0c163c", "#b98a58", "#d9b684"))


def grid():
    n = S * SS; a = ((np.arange(n) + .5) / n * M).astype("f4"); return np.meshgrid(a, a)


def rnd(*k):
    """A steady random number for integer cells."""
    h = np.zeros(np.broadcast(*k).shape, np.int64)
    for i, q in enumerate(k): h = (h * 1540483477 + np.asarray(q).astype(np.int64) * (374761393 + 668265 * i) + 1013904223) & 0xffffffff
    h ^= h >> 15; h = (h * 2246822519) & 0xffffffff; h ^= h >> 13; return (h & 0xffff) / 65535.0


class Sheet:
    def __init__(self, base):
        n = S * SS; self.c = np.broadcast_to(np.asarray(base, "f4"), (n, n, 3)).copy(); self.m = np.zeros((n, n), "f4"); self.h = np.zeros((n, n), "f4"); self.g = np.full((n, n), .9, "f4")

    def fill(self, mask, col, metal=None, gloss=None, h=None):
        on = np.asarray(mask) > 0
        if not on.any(): return
        k = np.clip(np.asarray(mask)[on], 0, 1).astype("f4"); at = lambda a: a if np.ndim(a) == 0 or np.shape(a) == (3,) else np.broadcast_to(a, on.shape + np.shape(a)[2:])[on]; col = np.asarray(at(np.asarray(col)), "f4"); self.c[on] = self.c[on] * (1 - k[:, None]) + col * k[:, None]
        for f, v in ((self.m, metal), (self.g, gloss), (self.h, h)):
            if v is not None: f[on] = f[on] * (1 - k) + np.asarray(at(v), "f4") * k

    def strap(self, d, w, col=GOLD, metal=1.0, rim=.0035, h=.55):
        """A raised band along the zero line of a distance field, with a dark joint on either side."""
        a = np.abs(d); e = M / S * .5; self.fill(edge(w + rim - a, e), NIGHT * .8, 0.0, .1, -.35); t = np.clip(a / w, 0, 1); self.fill(edge(w - a, e), col[None, None] * (1.10 - .34 * t[..., None] ** 2), metal, .85, h * (1 - .6 * t ** 2))

    def done(self, grain=.05, seed=3, strength=1.0, wrap=True):
        X, Y = grid(); n = S * SS; r = np.random.default_rng(seed); wob = soft(n, seed)
        q = n // 108; dots = np.kron(r.random((108, 108)), np.ones((q + 1, q + 1)))[:n, :n] - .5                     # a trace of the pixel grain that all other skins have
        c = np.clip(self.c * (1 + wob[..., None] * .30 + dots[..., None] * grain), 0, 1)
        dn = lambda a: a.reshape(S, SS, S, SS, *a.shape[2:]).mean((1, 3))
        c, m, g, h = dn(c), dn(self.m), dn(self.g), dn(self.h) + .05 * dn(wob); k = strength * .9
        sx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * k; sy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * k
        if not wrap: sx[:, [0, -1]] = 0; sy[[0, -1]] = 0
        return np.concatenate([c, m[..., None]], -1), np.stack([np.clip(.5 + sx * .25, 0, 1), np.clip(.5 + sy * .25, 0, 1), np.clip(g, 0, 1), np.clip(.5 + h * .5, 0, 1)], -1)


def soft(n, seed):
    """Seamless clouds, -.5 .. .5."""
    r = np.random.default_rng(seed); out = 0.0
    for k, a in ((5, .5), (11, .3), (23, .2)): g = np.pad(r.random((k, k)), (0, 1), mode="wrap"); q = np.arange(n) / n * k; out = out + a * sample(g, q[:, None], q[None])
    return (out - .5).astype("f4")


def edge(d, e): return np.clip(d / (2 * e) + .5, 0, 1)
E_ = M / S * .5


def star(x, y, r, ratio=.7071):
    """Signed distance (metres, inside negative, near enough) to an eight-pointed star made of two squares; r = its points."""
    a = r * ratio; s1 = np.maximum(np.abs(x), np.abs(y)) - a; u, v = (x + y) * .70711, (x - y) * .70711; return np.minimum(s1, np.maximum(np.abs(u), np.abs(v)) - a)


def petals(x, y, n, r0, r1, wide):
    """n pointed leaves round a middle; distance is good near the outline only."""
    th = np.arctan2(y, x); r = np.hypot(x, y); k = np.pi / n; a = np.abs((th + k) % (2 * k) - k); t = (r - r0) / (r1 - r0); w = wide * np.maximum(np.sin(np.clip(t, 0, 1) * np.pi), 0) ** .8 * (1 - .25 * t); d = r * np.sin(np.minimum(a, 1.5)) - w; return np.where((t < 0) | (t > 1), .05, d)


def tilt(sheet, key, k=.10):
    """No two pieces of a mosaic catch the light alike."""
    sheet.c *= (1 + (key - .5) * 2 * k)[..., None]


def field():
    X, Y = grid(); c = .5; ix, iy = np.floor(X / c), np.floor(Y / c); x, y = X - (ix + .5) * c, Y - (iy + .5) * c; r = c / 2; s = Sheet(IVORY); d = star(x, y, r)
    # crosses between the stars: ivory with a turquoise heart
    cx, cy = np.floor(X / c + .5), np.floor(Y / c + .5); u, v = X - cx * c, Y - cy * c; k = rnd(cx % 4, cy % 4, 3); s.fill(d > 0, IVORY[None, None] * (.93 + .10 * k)[..., None], 0, .9, .25)
    dq = np.abs(u) + np.abs(v) - .070; s.fill(edge(-dq, E_) * (d > 0), TURQ[None, None] * (.85 + .35 * k)[..., None], 0, 1, .35); s.strap(np.where(d > 0, dq, 1), .0045, GOLD); s.fill(edge(.020 - np.hypot(u, v), E_), MADDER, 0, 1, .45)
    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)): q = petals(u * a + v * b - .098, -u * b + v * a, 1, 0, .070, .014); s.fill(edge(-q, E_), LAPIS * 1.1, 0, 1, .4)
    # stars: lapis, a turquoise ring, a golden flower
    k = rnd(ix % 4, iy % 4, 9); alt = ((ix + iy) % 2 == 0); col = np.where(alt[..., None], LAPIS, DEEP * 1.15) * (.88 + .30 * k)[..., None]; s.fill(edge(-d, E_), col, 0, 1, .3)
    d2 = star(x, y, r * .70); s.fill(edge(-d2, E_), np.where(alt[..., None], TURQ, COBALT) * (.9 + .2 * k)[..., None], 0, 1, .35); d3 = star(x, y, r * .52); s.fill(edge(-d3, E_), DEEP, 0, 1, .3); s.strap(d2, .0045)
    p = petals(x, y, 8, .018, .108, .017); s.fill(edge(-p, E_), GOLD, 1, .8, .6); s.fill(edge(.020 - np.hypot(x, y), E_), IVORY, 0, 1, .7); s.fill(edge(.009 - np.hypot(x, y), E_), MADDER, 0, 1, .8); s.strap(d, .0085); return s.done(seed=3)


def medallion():
    """Four metres across: a sixteen-fold star whose regions are told apart by how many of the straps they lie beyond."""
    X, Y = grid(); r = np.hypot(X, Y); th = np.arctan2(Y, X); s = Sheet(LAPIS); R = 1.72
    def lines(n, d, phase=0.0): return [X * np.cos(a) + Y * np.sin(a) - d for a in (np.arange(n) * 2 * np.pi / n + phase)]
    L = lines(16, .62) + lines(16, 1.10, np.pi / 16); inside = r < R; cnt = sum((l > 0).astype(int) for l in L); pal = np.stack([DEEP, TURQ, LAPIS, IVORY, COBALT, IVORY, LAPIS, TURQ, DEEP, COBALT, DEEP]); sector = np.floor((th / (2 * np.pi) * 16 + .5)) % 16; ring = np.round(r * 9)
    s.fill(inside, pal[np.clip(cnt, 0, 10)] * (.88 + .24 * rnd(cnt, ring, 5))[..., None], 0, 1, .3)
    # small fillings that sit in the middle of the larger regions
    for a in np.arange(16) * 2 * np.pi / 16:
        for rr, q, col in ((1.055, .034, GOLD), (1.40, .036, MADDER), (1.60, .026, GOLD)):
            u, v = X - rr * np.cos(a), Y - rr * np.sin(a); s.fill(edge(-star(u * np.cos(a) + v * np.sin(a), -u * np.sin(a) + v * np.cos(a), q), E_), col, float(col is GOLD), .9, .5)
    for l in L: s.strap(np.where(inside, l, 1), .0088)
    # the heart
    s.fill(edge(.60 - r, E_), DEEP * 1.05, 0, 1, .3); p = petals(X, Y, 16, .30, .585, .046); s.fill(edge(-p, E_), TURQ * 1.05, 0, 1, .42); s.strap(np.where(r < .60, p, 1), .0035); p = petals(X, Y, 16, .20, .42, .030); s.fill(edge(-p, E_), IVORY, 0, 1, .5)
    d = star(X, Y, .30); s.fill(edge(-d, E_), LAPIS, 0, 1, .4); p = petals(X, Y, 8, .05, .235, .038); s.fill(edge(-p, E_), GOLD, 1, .85, .7); s.strap(d, .010); s.fill(edge(.062 - r, E_), MADDER, 0, 1, .7); s.strap(r - .062, .006); s.strap(r - .60, .011)
    # rim: ivory beads on turquoise, then a lapis corner with a vine of drops
    s.fill((r > R) & (r < R + .11), TURQ * .92, 0, 1, .3); a = th / (np.pi / 2) * 36; u = (a % 1 - .5) * (np.pi / 2 / 36) * (R + .055); s.fill(edge(.021 - np.hypot(u, r - R - .055), E_), IVORY, 0, 1, .55); s.strap(r - R, .0125); s.strap(r - R - .11, .0085)
    out = r > R + .112; s.fill(out, DEEP * 1.1, 0, 1, .28); cx, cy = X - 1.66, Y - 1.66; d = star(cx, cy, .20); s.fill(edge(-d, E_) * out, TURQ, 0, 1, .4); q = petals(cx, cy, 8, .02, .13, .022); s.fill(edge(-q, E_), IVORY, 0, 1, .5); s.strap(np.where(out, d, 1), .0065)
    for t in np.linspace(.13, .87, 9):
        for sg in (0, 1):
            ang = t * np.pi / 2; px, py = 1.88 if ang < np.pi / 4 else 1.88 / np.tan(ang), 1.88 * np.tan(ang) if ang < np.pi / 4 else 1.88
            if np.hypot(px, py) < R + .19 or abs(px - 1.66) < .10 and abs(py - 1.66) < .10: continue
            u, v = X - px, Y - py; s.fill(edge(-petals(u * np.cos(ang) + v * np.sin(ang) + .055, -u * np.sin(ang) + v * np.cos(ang), 1, 0, .11, .018), E_) * out, AQUA if sg else GOLD, 0 if sg else 1, .9, .5)
    e = np.maximum(X, Y); s.fill(e > 1.945, IVORY, 0, .9, .25); s.strap(e - 1.945, .010); s.fill(e > 1.985, NIGHT, 0, .2, -.2); return s.done(seed=5, wrap=False)


def bands():
    X, Y = grid(); s = Sheet(DEEP); w = Y < .5
    # vine: two waves of tendrils with leaves and drops
    y = Y - .25; s.fill(w, LAPIS * .95, 0, 1, .28)
    for sg, col in ((1, AQUA), (-1, IVORY)):
        cv = .115 * np.sin(X * 2 * np.pi) * sg; d = (y - cv) / np.sqrt(1 + (.115 * 2 * np.pi * np.cos(X * 2 * np.pi)) ** 2); s.fill(edge(.0085 - np.abs(d), E_) * w, col, 0, 1, .5)
        for i in range(12):
            x0 = (i + .5) / 6; dx = (X - x0 + 1) % 2 - 1; y0 = .115 * np.sin(x0 * 2 * np.pi) * sg; sl = np.arctan(.115 * 2 * np.pi * np.cos(x0 * 2 * np.pi) * sg); a = sl + (.9 if i % 2 else -.9); u, v = dx * np.cos(a) + (y - y0) * np.sin(a), -dx * np.sin(a) + (y - y0) * np.cos(a); s.fill(edge(-petals(u, v, 1, .0, .10, .021), E_) * w, col * .96, 0, 1, .55)
    for i in range(4): dx = (X - (i + .5) * .5 + .5) % 2 - .5 - 0; dx = (X - (i * .5 + .25) + 1) % 2 - 1; yy = y; q = petals(dx, yy, 8, .012, .078, .015); s.fill(edge(.085 - np.hypot(dx, yy), E_), DEEP, 0, 1, .35); s.fill(edge(-q, E_), GOLD, 1, .8, .7); s.strap(np.hypot(dx, yy) - .085, .005); s.fill(edge(.013 - np.hypot(dx, yy), E_), MADDER, 0, 1, .7)
    for y0 in (.030, .470): s.strap(np.where(w, Y - y0, 1), .0065)
    s.fill((Y < .026) | (Y > .474) & w, TURQ * .9, 0, 1, .3)
    # star chain
    w = (Y >= .5) & (Y < .75); s.fill(w, IVORY * .96, 0, 1, .3); ix = np.floor(X / .25); x, y = X - (ix + .5) * .25, Y - .625; d = star(x, y, .112); alt = ix % 2 == 0; s.fill(edge(-d, E_) * w, np.where(alt[..., None], TURQ, LAPIS), 0, 1, .4); q = petals(x, y, 8, .008, .055, .010); s.fill(edge(-q, E_) * w, GOLD, 1, .8, .7); s.strap(np.where(w, d, 1), .0055); u = X - np.round(X / .25) * .25; s.fill(edge(.022 - np.abs(u) - np.abs(y), E_) * w, MADDER, 0, 1, .5)
    for y0 in (.506, .744): s.strap(np.where(w, Y - y0, 1), .006)
    # chevrons, fillet
    w = (Y >= .75) & (Y < .875); t = (X / .125 + np.abs((Y - .8125) / .0625) * .5) * 1.0; k = np.floor(t * 2) % 4; s.fill(w, np.stack([LAPIS, IVORY, TURQ, IVORY])[k.astype(int)], 0, 1, .3); jd = np.abs((t * 2) % 1 - .5); s.fill(edge(jd * .0625 - .0285, E_) * w, NIGHT, 0, .2, -.3)
    w = (Y >= .875) & (Y < 1); s.fill(w, TURQ * .92, 0, 1, .4); j = np.abs((X / .25) % 1 - .5) * .25; s.fill(edge(j - .1225, E_) * w, NIGHT, 0, .2, -.3); s.strap(np.where(w, Y - .886, 1), .009); s.strap(np.where(w, Y - .989, 1), .009)
    # glazed bricks set among plain ones: stepped lozenges
    w = Y >= 1; bh, bw = .0625, .125; row = np.floor((Y - 1) / bh); off = (row % 2) * .5; col_ = np.floor(X / bw + off) % 16; fx, fy = ((X / bw + off) % 1 - .5) * bw, (((Y - 1) / bh) % 1 - .5) * bh; hx = (col_ * 2 + (row % 2)) % 16; lz = np.minimum(hx, 16 - hx); rz = np.minimum(row, 16 - row); d = np.abs(lz - 0) + rz; d = np.minimum(d, np.abs(d - 16)); k = rnd(row, col_, 21)
    kind = np.where(d == 8, 1, np.where(d <= 1, 2, np.where(d == 5, 3, 0))); c = np.stack([SAND, LAPIS * 1.05, TURQ, TURQ * .95])[kind.astype(int)] * (.84 + .32 * k)[..., None]; s.fill(w, c, np.where(kind == 0, .25, 0), np.where(kind == 0, .08, 1), .3); jo = np.minimum(bw / 2 - np.abs(fx), bh / 2 - np.abs(fy)); s.fill(edge(.0045 - jo, E_) * w, CLAY * .62, .25, .05, -.35); return s.done(seed=7)


def dome():
    X, Y = grid(); bh, bw = .0625, .125; row = np.floor(Y / bh); off = (row % 2) * .5; col = np.floor(X / bw + off) % 16; fx, fy = ((X / bw + off) % 1 - .5) * bw, ((Y / bh) % 1 - .5) * bh; hx = (col * 2 + row % 2) % 32; r2 = row % 32
    a = np.minimum(hx % 16, 16 - hx % 16); b = np.minimum(r2 % 16, 16 - r2 % 16); d = a + b; k, k2 = rnd(row, col, 31), rnd(row, col, 37); kind = np.where(d == 8, 1, np.where((d == 6) | (d == 10), 2, np.where((d <= 1) | (d >= 15), 3, 0))); c = np.stack([TURQ * .92, DEEP * 1.1, COBALT * .95, IVORY])[kind] * (.80 + .36 * k)[..., None]; c = np.where((kind == 0)[..., None] & (k2 > .72)[..., None], c * [.82, .97, 1.18], c); s = Sheet(c); s.h[:] = .30 + .25 * (k2 - .5); jo = np.minimum(bw / 2 - np.abs(fx), bh / 2 - np.abs(fy)); s.fill(edge(.0040 - jo, E_), DEEP * .55, 0, .15, -.3); return s.done(seed=9)


def lattice():
    X, Y = grid(); s = Sheet(DEEP); c = 1.0; ix, iy = np.floor(X / c), np.floor(Y / c); x, y = X - (ix + .5) * c, Y - (iy + .5) * c; r, th = np.hypot(x, y), np.arctan2(y, x); u, v = X - np.round(X / c) * c, Y - np.round(Y / c) * c
    s.fill(np.ones_like(X), LAPIS * .9, 0, 1, .28); L = [x * np.cos(a) + y * np.sin(a) - .19 for a in np.arange(12) * np.pi / 6]; inside = r < .47; cnt = sum((l > 0).astype(int) for l in L); pal = np.stack([DEEP, TURQ, IVORY, LAPIS * 1.1, TURQ * .9, COBALT, LAPIS]); s.fill(inside, pal[np.clip(cnt, 0, 6)] * (.9 + .2 * rnd(cnt, np.round(r * 16), 3))[..., None], 0, 1, .32)
    for l in L: s.strap(np.where(inside, l, 1), .0062)
    q = petals(x, y, 12, .03, .165, .019); s.fill(edge(-q, E_), GOLD, 1, .85, .7); s.fill(edge(.030 - r, E_), MADDER, 0, 1, .7); s.strap(r - .030, .004); s.strap(r - .47, .010)
    d = star(u, v, .215); s.fill(edge(-d, E_), TURQ, 0, 1, .4); d2 = star(u, v, .15); s.fill(edge(-d2, E_), IVORY, 0, 1, .45); q = petals(u, v, 8, .015, .10, .018); s.fill(edge(-q, E_), LAPIS, 0, 1, .55); s.fill(edge(.02 - np.hypot(u, v), E_), GOLD, 1, .9, .7); s.strap(d2, .0045); s.strap(d, .0085)
    for a in range(4): g = a * np.pi / 2; px, py = x * np.cos(g) + y * np.sin(g), -x * np.sin(g) + y * np.cos(g); q = petals(px - .47, py, 1, 0, .06, .02); s.fill(edge(-q, E_), GOLD, 1, .8, .6)
    return s.done(seed=11)


def _one(i): return (medallion, field, bands, dome, lattice)[i]()


def sheets():
    import multiprocessing as mp
    with mp.Pool(min(4, os.cpu_count())) as p: return p.map(_one, range(5), 1)


if __name__ == "__main__":
    import sys, time
    from PIL import Image
    t = time.time(); L = sheets(); print("tiles", round(time.time() - t, 1)); l = np.array([-.45, -.5, .74]); im = []
    for a, b in L: sx, sy = (b[..., 0] - .5) * 4, (b[..., 1] - .5) * 4; n = np.stack([sx, sy, 1 + 0 * sx], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); lit = np.clip(n @ l, 0, 1) / .74; im.append(np.clip(a[..., :3] * (.35 + .65 * lit[..., None]) + .25 * np.clip(lit[..., None], 0, 2) ** 24 * b[..., 2:3], 0, 1))
    q = im[0]; q = np.concatenate([q[:, ::-1], q], 1); q = np.concatenate([q[::-1], q], 0); Image.fromarray((q * 255).astype("u1")).save(sys.argv[1] + "tile_0.png")
    for i in range(1, 5): Image.fromarray((im[i] * 255).astype("u1")).save(sys.argv[1] + "tile_%d.png" % i)
