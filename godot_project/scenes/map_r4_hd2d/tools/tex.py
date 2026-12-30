"""Paints the materials of the irrigation village (method from map_k7_hd2d, colours from biome_05_zaharia_hd2d_duet): 1024 x 1024 texels for 4 x 4 metres, all of them tile.
Two pictures per material:  a = colour + sheen,  b = normal x, normal y, cavity, roughness.
python tex.py <out_dir> [name ...]"""
import os, sys, zlib
import numpy as np
from PIL import Image

N = 1024; PX = 4.0 / N
NAMES = ["plaster", "mudwall", "adobe", "trim", "pave", "canal", "sand", "loam", "rock", "timber", "iron", "field", "cloth", "bed"]
Q = np.random.default_rng(1)


def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(lo, hi, beta=1.0, sx=1.0, sy=1.0):
    """Tiling noise with waves between lo and hi per picture; mean 0, spread 1. sx, sy > 1 stretch it along that axis."""
    f = np.fft.fft2(Q.normal(size=(N, N))); fy = np.fft.fftfreq(N)[:, None] * N * sy; fx = np.fft.fftfreq(N)[None] * N * sx; r = np.hypot(fx, fy)
    a = np.where(r > 0, 1 / np.maximum(r, 1) ** beta, 0) * np.exp(-(r / hi) ** 4) * (1 - np.exp(-(r / lo) ** 4)); n = np.fft.ifft2(f * a).real
    return (n - n.mean()) / n.std()


def blur(h, s):
    f = np.fft.fftfreq(N); g = np.exp(-2 * (np.pi * s) ** 2 * (f[:, None] ** 2 + f[None] ** 2)); return np.fft.ifft2(np.fft.fft2(h) * g).real


def warp(a, dx, dy):
    y, x = np.mgrid[0:N, 0:N]; return a[(y + dy).round().astype(int) % N, (x + dx).round().astype(int) % N]


def courses(hs, ws, gap, rnd, wob=0.0, shift=True):
    """Masonry: returns per texel the stone number and the depth inside the stone in metres (0 at its edge)."""
    hs = np.array(hs, float); hs *= 4.0 / hs.sum(); ident = np.zeros((N, N), int); dist = np.full((N, N), -1.0); u = np.zeros((N, N)); v = np.zeros((N, N)); y = 0; k = 0
    for h in hs:
        n = max(2, int(round(4.0 / np.mean(ws)))); w = Q.uniform(ws[0], ws[1], n); w *= 4.0 / w.sum(); x = Q.uniform(0, .5) if shift else 0.0
        for q in w:
            k += 1; iy = np.arange(int(np.floor(y / PX)), int(np.ceil((y + h) / PX)) + 1); ix = np.arange(int(np.floor(x / PX)), int(np.ceil((x + q) / PX)) + 1)
            cy, cx = (iy + .5) * PX - y - h / 2, (ix + .5) * PX - x - q / 2; r = rnd * Q.uniform(.6, 1.5); ax = np.abs(cx)[None] - (q / 2 - gap - r); ay = np.abs(cy)[:, None] - (h / 2 - gap - r)
            d = r - (np.hypot(np.maximum(ax, 0), np.maximum(ay, 0)) + np.minimum(np.maximum(ax, ay), 0)); Y, X = np.meshgrid(iy % N, ix % N, indexing="ij"); old = dist[Y, X]; m = d > old
            dist[Y, X] = np.where(m, d, old); ident[Y, X] = np.where(m, k, ident[Y, X]); u[Y, X] = np.where(m, np.broadcast_to((cx / q)[None], m.shape), u[Y, X]); v[Y, X] = np.where(m, np.broadcast_to((cy / h)[:, None], m.shape), v[Y, X]); x += q
        y += h
    if wob:
        dx, dy = noise(6, 60, 1.0) * wob / PX, noise(6, 60, 1.0) * wob / PX; ident, dist, u, v = (warp(a, dx, dy) for a in (ident, dist, u, v))
    return ident, dist, u, v


def cells(n, jit=1.0, aspect=1.0):
    """Tiling Voronoi stones: number, distance to the border (metres), offset from the middle."""
    m = int(n * aspect); py, px = np.mgrid[0:m, 0:n]; P = np.stack([(px + .5 + jit * (Q.random((m, n)) - .5)) / n, (py + .5 + jit * (Q.random((m, n)) - .5)) / m], -1); y, x = (np.mgrid[0:N, 0:N] + .5) / N; gx, gy = np.floor(x * n).astype(int), np.floor(y * m).astype(int)
    d1 = np.full((N, N), 9.0); d2 = d1.copy(); ident = np.zeros((N, N), int); A = [np.zeros((N, N, 2)), np.zeros((N, N, 2))]
    for oy in range(-2, 3):
        for ox in range(-2, 3):
            cx, cy = gx + ox, gy + oy; q = P[cy % m, cx % n]; o = np.stack([q[..., 0] + np.floor(cx / n) - x, q[..., 1] + np.floor(cy / m) - y], -1); d = np.hypot(o[..., 0], o[..., 1]); i = (cy % m) * n + cx % n; c1 = d < d1; c2 = (~c1) & (d < d2)
            d2 = np.where(c1, d1, np.where(c2, d, d2)); A[1] = np.where(c1[..., None], A[0], np.where(c2[..., None], o, A[1])); d1 = np.where(c1, d, d1); A[0] = np.where(c1[..., None], o, A[0]); ident = np.where(c1, i, ident)
    e = A[1] - A[0]; l = np.maximum(np.hypot(e[..., 0], e[..., 1]), 1e-6); return ident, ((A[0] + A[1]) / 2 * e).sum(-1) / l * 4.0, A[0] * 4


def per(ident, lo, hi, seed=0): t = np.random.default_rng(seed + 7).uniform(lo, hi, ident.max() + 1); return t[ident]


def cracks(n=9, width=1.0):
    """Thin wandering lines, 0..1."""
    a = np.abs(noise(2, 40, 1.35)); b = sm(.2, 1.0, noise(1.5, 6)); return sm(.045 * width, .0, a) * b


def tint(base, ident, spread=.12, hue=.03, seed=0, palette=None):
    r = np.random.default_rng(seed + 11); n = ident.max() + 1; warm = 1 + r.normal(0, hue, (n, 1)) * np.array([1.0, .1, -1.1]); c = np.asarray(base, float)[None] * r.uniform(1 - spread, 1 + spread, (n, 1)) * warm
    if palette is not None:
        p = np.array([rgb(q) for q, _ in palette]); w = np.array([k for _, k in palette], float); i = r.choice(len(p), n, p=w / w.sum()); c = p[i] * r.uniform(1 - spread, 1 + spread, (n, 1)) * warm
    return c[ident]


def finish(col, h, rough, sheen, relief=1.0, cavity=1.0):
    """h in metres. The cavity picture darkens joints; edges that stand out are worn pale."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * PX) * relief; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * PX) * relief; l = np.sqrt(1 + gx * gx + gy * gy)
    low = np.clip((blur(h, 3) - h) / .006, 0, 1) * .5 + np.clip((blur(h, 9) - h) / .012, 0, 1) * .6; ao = np.clip(1 - low * .66 * cavity, .16, 1); worn = np.clip((h - blur(h, 5)) / .006, 0, 1)
    col = col * (1 + .30 * worn[..., None]) * (.55 + .45 * ao[..., None]); f = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype("u1")
    a = np.dstack([f(col), f(np.broadcast_to(sheen, h.shape))]); b = np.dstack([f(-gx / l * .5 + .5), f(-gy / l * .5 + .5), f(ao), f(np.broadcast_to(rough, h.shape))]); return a, b


def grit(col, amt=.10): return col * (1 + amt * noise(60, 420, .4)[..., None] * .5 + amt * noise(4, 50, 1.0)[..., None] * .6)


def stone(hs, ws, gap, rnd, wob, pal, deep, bump, chisel=0.0, spread=.13, mortar="#5c5753", crack=.6, pit=.5, shift=True):
    i, d, u, v = courses(hs, ws, gap, rnd, wob, shift); inside = sm(-.002, .014, d); face = sm(.0, .035, d)
    h = deep * inside * per(i, .75, 1.15, 1) + bump * face * (noise(5, 60, 1.2) * .55 + noise(40, 220, .8) * .28) + face * (u * per(i, -.006, .006, 2) + v * per(i, -.006, .006, 3))
    if chisel: h += chisel * face * np.sin((np.mgrid[0:N, 0:N][1] * np.cos(per(i, -.5, .5, 4)) + np.mgrid[0:N, 0:N][0] * np.sin(per(i, -.5, .5, 4))) * .55 + noise(4, 30) * 1.2) * .5
    c = cracks() * crack * (per(i, 0, 1, 5) > .55) * face; p = sm(1.5, 2.6, noise(30, 160, .5)) * pit * face; h -= .008 * c + .005 * p
    col = tint(None or [.5, .5, .5], i, spread, .022, 3, pal); col = col * (1 + .10 * noise(3, 24, 1.1) + .05 * noise(60, 400, .3))[..., None] * (1 - .55 * c - .30 * p)[..., None]
    stain = sm(.3, 1.8, noise(2, 9, 1.2, 2.6, .8)); col = col * (1 - .22 * stain[..., None]) ; m = rgb(mortar) * (1 + .12 * noise(40, 300, .4))[..., None]; k = inside[..., None]; return m * (1 - k) + col * k, h, i, d, inside


def plaster():
    """Lime wash over mud brick; where it has fallen the bricks look out."""
    i, d, u, v = courses([.125] * 32, (.25, .33), .007, .012, .002); k = sm(-.001, .010, d); soft = noise(2, 14, 1.2); fine = noise(20, 220, .7); gone = sm(1.55, 1.75, noise(3, 34, 1.15) + .25 * noise(30, 200, .5)); c = cracks(9, .7) * .8
    h = .012 * (1 - gone) + .0035 * soft + .0007 * fine + gone * .006 * k - .003 * c * (1 - gone); w = rgb("#e6d9bf") * (1 + .035 * soft + .03 * fine)[..., None]; dirty = sm(.4, 2.0, noise(2, 20, 1.1, 2.2, .8))[..., None]; w = w * (1 - dirty) + rgb("#d3b98f") * dirty; w *= (1 - .38 * c)[..., None]
    m = tint([1, 1, 1], i, .10, .03, 3, [("#b98d60", 4), ("#a97e54", 3), ("#c59c6d", 2)]) * (.72 + .28 * k)[..., None]; g = gone[..., None]; return finish(w * (1 - g) + grit(m, .1) * g, h, .90, .04, 1.0, .8)
def mudwall():
    """Hand-smoothed mud plaster with chopped straw."""
    soft = noise(2, 16, 1.2); st = sm(1.7, 2.5, noise(60, 420, .2, 4.5, 1.0)); st2 = sm(1.8, 2.6, noise(60, 420, .2, 1.0, 4.5)); c = cracks(9, .9); h = .005 * soft + .0010 * noise(20, 260, .7) + .0014 * (st + st2) - .004 * c
    col = rgb("#c59a69") * (1 + .07 * soft + .05 * noise(30, 300, .5))[..., None]; b = sm(-.2, 1.7, noise(1.5, 9))[..., None]; col = col * (1 - .5 * b) + rgb("#b08256") * .5 * b; q = np.clip(st + st2, 0, 1)[..., None]; col = col * (1 - .55 * q) + rgb("#dfc38c") * .55 * q; return finish(col * (1 - .45 * c)[..., None], h, .92, .03, 1.0, .9)
def adobe():
    c, h, i, d, k = stone([.118] * 34, (.24, .33), .006, .015, .003, [("#b98c5e", 5), ("#ab7f54", 4), ("#c79c6c", 3), ("#a2764f", 2)], .009, .0030, 0, .10, "#ad8a62", .5, .6); return finish(c, h, .92, .03)
def trim():
    c, h, i, d, k = stone([.5] * 8, (.7, 1.25), .003, .010, .0012, [("#d8c69f", 4), ("#cbb78f", 3), ("#e2d3b2", 2)], .007, .0016, .0008, .06, "#a48d68", .35, .7); return finish(c, h, .80, .10)
def pave():
    """Flagstones: every metre line is a joint, so the board can be read; inside, each metre is cut differently."""
    pats = [[(0, 0, 1, 1)], [(0, 0, .5, 1), (.5, 0, 1, 1)], [(0, 0, 1, .5), (0, .5, 1, 1)], [(0, 0, .6, .5), (.6, 0, 1, .5), (0, .5, .36, 1), (.36, .5, 1, 1)], [(0, 0, .5, .64), (.5, 0, 1, .36), (0, .64, .5, 1), (.5, .36, 1, 1)], [(0, 0, 1, .34), (0, .34, .55, 1), (.55, .34, 1, 1)], [(0, 0, .33, .5), (.33, 0, .67, .5), (.67, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)], [(0, 0, 1, .33), (0, .33, 1, .67), (0, .67, 1, 1)]]
    ident = np.zeros((N, N), int); dist = np.zeros((N, N)); n = 0; order = np.concatenate([Q.permutation(np.arange(1, 8)), Q.permutation(np.arange(1, 8)), [3, 4]])
    for a in range(16):
        for x0, z0, x1, z1 in pats[order[a]]:
            n += 1; X0, Z0 = a % 4 + x0, a // 4 + z0; w, d = x1 - x0, z1 - z0; iy = np.arange(int(Z0 / PX), int(round((Z0 + d) / PX))); ix = np.arange(int(X0 / PX), int(round((X0 + w) / PX))); cx, cy = (ix + .5) * PX - X0 - w / 2, (iy + .5) * PX - Z0 - d / 2
            gl, gr, gt, gb = (.011 if v in (0, 1) else .006 for v in (x0, x1, z0, z1)); r = .018 * Q.uniform(.6, 1.6); dx = np.minimum(cx + w / 2 - gl, w / 2 - gr - cx)[None] - r; dy = np.minimum(cy + d / 2 - gt, d / 2 - gb - cy)[:, None] - r; q = r - (np.hypot(np.maximum(-dx, 0), np.maximum(-dy, 0)) + np.minimum(np.maximum(-dx, -dy), 0)); ident[np.ix_(iy, ix)] = n; dist[np.ix_(iy, ix)] = q
    wx, wy = noise(8, 70) * .7, noise(8, 70) * .7; i, d = warp(ident, wx, wy), warp(dist, wx, wy); k = sm(-.002, .012, d); f = sm(0, .05, d); y, x = np.mgrid[0:N, 0:N] * PX
    h = .014 * k * per(i, .5, 1.2, 1) + f * (.0036 * noise(4, 40, 1.2) + .0011 * noise(40, 260, .7)) + f * (np.sin(x * 2) * per(i, -.003, .003, 2) + np.cos(y * 2) * per(i, -.003, .003, 3)); c = cracks(9, 1.2) * f * (per(i, 0, 1, 5) > .45); h -= .007 * c; pit = sm(1.6, 2.6, noise(20, 140, .6)) * f; h -= .003 * pit
    col = tint([1, 1, 1], i, .10, .02, 3, [("#cdb082", 5), ("#c3a478", 4), ("#d8be94", 3), ("#b99b70", 3), ("#c79e76", 1.6)]); col = grit(col, .11) * (1 - .5 * c - .2 * pit)[..., None]; col *= (1 - .20 * sm(.2, 1.8, noise(1.5, 7)))[..., None]; m = rgb("#a98a60") * (1 + .14 * noise(30, 260, .5))[..., None]; k = k[..., None]; return finish(m * (1 - k) + col * k, h, .72 - .12 * k[..., 0], .20)
def canal():
    """Rounded river stones set in clay: the lining of the channels and the bed of the fords."""
    i, d, o = cells(22, .8, 1.0); wx, wy = noise(6, 60) * 1.6, noise(6, 60) * 1.6; i, d = warp(i, wx, wy), warp(d, wx, wy); k = sm(.003, .018, d); dome = np.sqrt(np.clip(d / .08, 0, 1)); h = .026 * k * dome * per(i, .6, 1.2, 1) + .0014 * k * noise(20, 200, .8)
    c = grit(tint([1, 1, 1], i, .13, .03, 3, [("#b5a283", 5), ("#a39274", 4), ("#c4b394", 3), ("#94866f", 2), ("#b08f6c", 1.4)]), .09); m = rgb("#8a7250") * (1 + .13 * noise(10, 260, .7))[..., None]; k = k[..., None]; return finish(m * (1 - k) + c * k, h, .84, .08)
def pebbles(n, amount, seed, pal): i, d, o = cells(n, 1.0); k = sm(.002, .012, d) * (per(i, 0, 1, seed) < amount); return k, np.sqrt(np.clip(d * n / 1.9, 0, 1)), tint([1, 1, 1], i, .16, .03, seed, pal)
GRIT = [("#b79a72", 3), ("#a48a68", 3), ("#cbb48e", 2), ("#94785a", 1.4)]
def sand():
    """Wind-laid sand: ripples that fork and fade, a few pebbles."""
    y, x = np.mgrid[0:N, 0:N]; ph = (y * 22 + x * 5) * 2 * np.pi / N + 1.9 * noise(2, 9, 1.3); fade = sm(-.9, .7, noise(1.5, 7, 1.2)); w = np.sin(ph) * .5 + .5; w = w ** 1.6; b = noise(1.5, 30, 1.25); k, dome, s = pebbles(70, .035, 9, GRIT); h = .0085 * w * fade + .007 * b + .0009 * noise(120, 480, .1) + .009 * k * dome
    c = rgb("#d2ac74") * (1 + .05 * b + .05 * (w - .4) * fade + .055 * noise(90, 480, .1))[..., None]; q = sm(-.3, 1.7, noise(1.5, 10))[..., None]; c = c * (1 - .5 * q) + rgb("#dfbf8b") * .5 * q; k = k[..., None]; return finish(c * (1 - k) + s * k, h, .95, .05, 1.0, .5)
def loam():
    """Moist dark soil under short grass and clover, the ground along the water."""
    b = noise(1.5, 40, 1.25); k, dome, s = pebbles(60, .06, 9, GRIT); h = .010 * b + .003 * noise(30, 300, .7) + .008 * k * dome; c = rgb("#574029") * (1 + .13 * b + .14 * noise(30, 420, .4))[..., None]; k = k[..., None]; c = c * (1 - k * .7) + s * k * .55
    g = sm(-.35, .75, noise(1.5, 14, 1.1) + .35 * noise(20, 120, .6)); bl = np.zeros((N, N))
    for a in range(5): bl = np.maximum(bl, sm(.4, 2.2, warp(noise(30, 380, .2, 5.0, 1.0), (np.arange(N)[:, None] * (a - 2) * .22 % N) + a * 211, np.zeros((N, N)) + a * 97)))
    gc = rgb("#61702f") * (.55 + .85 * bl[..., None]) * (1 + .18 * noise(2, 20)[..., None]); gc = gc * (1 + sm(.3, 1.5, noise(2, 12))[..., None] * np.array([.30, .16, -.05])); i, d, o = cells(90, 1.0); cl = (per(i, 0, 1, 4) < .16) * sm(.004, .012, d); gc = gc * (1 - cl[..., None]) + rgb("#6f8c40") * per(i, .75, 1.2, 5)[..., None] * cl[..., None]
    h = h + (.016 * bl + .010 * cl) * g; g = (g * sm(.02, .5, bl + cl + g * .6))[..., None]; return finish(c * (1 - g) + gc * g, h, .90, .05)
def field():
    """Tilled rows along u, one every quarter metre, dark where the water stood last."""
    y, x = np.mgrid[0:N, 0:N]; w = np.cos(((y + 5 * noise(2, 14)) * 16) * 2 * np.pi / N) * .5 + .5; i, d, o = cells(80, 1.0); cl = sm(.0, .02, d) * per(i, 0, 1, 2); h = .034 * w + .009 * cl * per(i, .3, 1.2, 1) + .004 * noise(20, 200, .7)
    c = rgb("#6b4c30") * (.74 + .34 * w)[..., None] * (1 + .10 * noise(3, 30) + .09 * noise(60, 400, .4))[..., None] * per(i, .86, 1.12, 3)[..., None]; return finish(c, h, .93, .04, .8, .7)
def bed():
    """Bed that has fallen dry: pale silt in cracked plates, washed stones."""
    i, d, o = cells(15, 1.0); wx, wy = noise(6, 60) * 2.6, noise(6, 60) * 2.6; i, d = warp(i, wx, wy), warp(d, wx, wy); k = sm(.003, .016, d); curl = np.exp(-(d / .03) ** 2); i2, d2, o2 = cells(44, 1.0); k2 = sm(.001, .007, d2); k3, dome, s = pebbles(38, .13, 8, [("#b5a283", 4), ("#9c8b70", 3), ("#cdbd9d", 2), ("#a98663", 1.6)])
    h = .013 * k + .005 * curl * k + .002 * k2 + .004 * noise(3, 40, 1.2) + .020 * k3 * dome; c = rgb("#d3b88a") * per(i, .90, 1.07, 3)[..., None] * (1 + .05 * noise(3, 30) + .05 * noise(50, 400, .4))[..., None]; c = c * (.44 + .56 * k)[..., None] * (.86 + .14 * k2)[..., None]; k3 = k3[..., None]; return finish(c * (1 - k3) + s * k3, h, .92, .05, 1.0, .9)
def rock():
    r = np.zeros((N, N))
    for s, a in ((5, .55), (11, .28), (23, .14)): i, d, o = cells(s, 1.0, .62); wx, wy = noise(3, 30) * 9 / s * 3, noise(3, 30) * 9 / s * 3; i, o0, o1, d = warp(i, wx, wy), warp(o[..., 0], wx, wy), warp(o[..., 1], wx, wy), warp(d, wx, wy); r += a * (o0 * per(i, -.55, .55, s) + o1 * per(i, -.7, .3, s + 1) + per(i, -.12, .12, s + 2) - .07 * sm(.03, 0, d))
    st = noise(3, 90, 1.1, 1.0, 1.7); h = r * .30 + .007 * st + .005 * noise(20, 260, .8); h -= .02 * cracks(9, 1.6); c = rgb("#b98f61") * (1 + .12 * noise(2, 30, 1.1))[..., None]; b = sm(-.5, 1.4, noise(1.5, 10))[..., None]; c = c * (1 - b * .5) + rgb("#d0ab78") * b * .5; y = np.mgrid[0:N, 0:N][0]; c = c * (1 + .10 * np.sin((y + 16 * noise(2, 10)) * 2 * np.pi * 9 / N))[..., None]; c = grit(c, .12) * (1 + .5 * np.clip((h - blur(h, 12)) / .05, -.6, .6))[..., None]; return finish(c, h, .85, .07, 1.0, .5)
def timber():
    """Planks run along u, 0.14 to 0.2 m wide."""
    i, d, u, v = courses(Q.uniform(.13, .20, 24), (1.7, 3.2), .0035, .004, .0008); k = sm(-.001, .007, d); g = np.zeros((N, N)); off = per(i, 0, N, 6).astype(int); y, x = np.mgrid[0:N, 0:N]; a, b = noise(14, 420, .5, 16, 1.0), noise(5, 90, 1.0, 11, 1.0); a = a[(y + off) % N, (x + off * 3) % N]; b = b[(y + off) % N, (x + off * 3) % N]
    h = .011 * k * per(i, .7, 1.2, 1) + k * (.0016 * a + .0022 * b); split = sm(1.5, 2.3, a + .5 * b) * k; h -= .005 * split; nail = np.zeros((N, N)); un = np.abs(u); nail = sm(.4865, .489, un) * sm(.494, .4915, un) * sm(.18, .22, np.abs(v)) * sm(.32, .28, np.abs(v)); h += .002 * nail
    c = tint([1, 1, 1], i, .17, .03, 3, [("#a18766", 4), ("#92775a", 4), ("#b39b7a", 3), ("#7f664c", 2), ("#bda98a", 2)]); c = c * (1 + .13 * a + .10 * b)[..., None] * (1 - .55 * split)[..., None]; c = c * (1 - nail[..., None]) + .13 * nail[..., None]; return finish(c * (.25 + .75 * k[..., None]), h, .76, .10)
def iron():
    h = .0022 * noise(8, 60, 1.0) + .0007 * noise(60, 400, .5); rust = sm(.3, 1.9, noise(2, 60, .9)); c = rgb("#4c4e55") * (1 + .13 * noise(3, 80, .8))[..., None]; r = (rust * .5)[..., None]; c = c * (1 - r) + rgb("#74482f") * (1 + .2 * noise(10, 300, .6))[..., None] * r; return finish(c, h, .44 + .35 * rust, .80 * (1 - .7 * rust))
def cloth():
    y, x = np.mgrid[0:N, 0:N]; w = np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2); h = .0004 * w + .0018 * noise(3, 24, 1.2, 1.0, 4.0); c = np.ones((N, N, 3)) * .80 * (1 + .05 * w + .05 * noise(40, 400, .3) + .06 * noise(2, 14))[..., None]; return finish(c, h, .88, .04, 1.0, .2)

def paint(name):
    global Q; Q = np.random.default_rng(zlib.crc32(name.encode())); return globals()[name]()


def job(a):
    out, n = a; x, y = paint(n); Image.fromarray(x, "RGBA").save(f"{out}/{n}_a.png"); Image.fromarray(y, "RGBA").save(f"{out}/{n}_b.png"); return n


if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); want = sys.argv[2:] or NAMES
    with Pool(5) as p:
        for n in p.imap_unordered(job, [(out, n) for n in want]): print(n, flush=True)
