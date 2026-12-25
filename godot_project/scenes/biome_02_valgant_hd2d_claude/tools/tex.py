"""Paints the building materials of the stage: 1024 x 1024 texels for 4 x 4 metres, all of them tile.
Two pictures per material:  a = colour + sheen,  b = normal x, normal y, cavity, roughness.
python tex.py <out_dir> [name ...]"""
import os, sys, zlib
import numpy as np
from PIL import Image

N = 1024; PX = 4.0 / N
NAMES = ["ashlar", "block", "rubble", "trim", "pave", "cobble", "dirt", "moor", "rock", "timber", "plate", "iron", "slate", "brick", "cloth", "slag"]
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


def ashlar():
    c, h, i, d, k = stone(Q.uniform(.15, .235, 21), (.26, .52), .0045, .016, .0028, [("#7c7a82", 5), ("#6e7079", 4), ("#8b867f", 3), ("#83766b", 2), ("#64656f", 3), ("#958f88", 1.4)], .015, .0034, .0006)
    return finish(c, h, .82 - .10 * k, .10)
def block():
    c, h, i, d, k = stone(Q.uniform(.30, .42, 11), (.48, .92), .006, .024, .003, [("#74737c", 5), ("#686b76", 4), ("#857f79", 3), ("#7a6e65", 2)], .026, .0062, .0009); return finish(c, h, .84, .08)
def rubble():
    """Field stones brought to rough courses."""
    i, d, u, v = courses(Q.uniform(.12, .30, 19), (.16, .46), .006, .040, .011); k = sm(.0, .018, d); f = sm(.0, .06, d); h = .022 * k * per(i, .5, 1.2, 1) + .014 * f * per(i, .2, 1.1, 2) + .0038 * f * (noise(5, 70, 1.1) + .5 * noise(60, 240, .6)) + f * (u * per(i, -.014, .014, 3) + v * per(i, -.014, .014, 4))
    c = grit(tint([1, 1, 1], i, .15, .02, 3, [("#7a777a", 4), ("#6b6d76", 3), ("#877f73", 3), ("#7b6b5e", 2), ("#939088", 1)]), .13); m = rgb("#625a53") * (1 + .16 * noise(30, 300, .4))[..., None]; k = k[..., None]; return finish(m * (1 - k) + c * k, h, .86, .06)
def trim():
    c, h, i, d, k = stone([.5] * 8, (.7, 1.25), .003, .010, .0012, [("#a29c93", 4), ("#969390", 3), ("#aaa195", 2)], .007, .0016, .0011, .07, "#6c6660", .35, .7); return finish(c, h, .74, .14)
def pave():
    """Flagstones: every metre line is a joint, so the board can be read; inside, each metre is cut differently."""
    pats = [[(0, 0, 1, 1)], [(0, 0, .5, 1), (.5, 0, 1, 1)], [(0, 0, 1, .5), (0, .5, 1, 1)], [(0, 0, .6, .5), (.6, 0, 1, .5), (0, .5, .36, 1), (.36, .5, 1, 1)], [(0, 0, .5, .64), (.5, 0, 1, .36), (0, .64, .5, 1), (.5, .36, 1, 1)], [(0, 0, 1, .34), (0, .34, .55, 1), (.55, .34, 1, 1)], [(0, 0, .33, .5), (.33, 0, .67, .5), (.67, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)], [(0, 0, 1, .33), (0, .33, 1, .67), (0, .67, 1, 1)]]
    ident = np.zeros((N, N), int); dist = np.zeros((N, N)); n = 0; order = np.concatenate([Q.permutation(np.arange(1, 8)), Q.permutation(np.arange(1, 8)), [3, 4]])
    for a in range(16):
        for x0, z0, x1, z1 in pats[order[a]]:
            n += 1; X0, Z0 = a % 4 + x0, a // 4 + z0; w, d = x1 - x0, z1 - z0; iy = np.arange(int(Z0 / PX), int(round((Z0 + d) / PX))); ix = np.arange(int(X0 / PX), int(round((X0 + w) / PX))); cx, cy = (ix + .5) * PX - X0 - w / 2, (iy + .5) * PX - Z0 - d / 2
            gl, gr, gt, gb = (.011 if v in (0, 1) else .006 for v in (x0, x1, z0, z1)); r = .018 * Q.uniform(.6, 1.6); dx = np.minimum(cx + w / 2 - gl, w / 2 - gr - cx)[None] - r; dy = np.minimum(cy + d / 2 - gt, d / 2 - gb - cy)[:, None] - r; q = r - (np.hypot(np.maximum(-dx, 0), np.maximum(-dy, 0)) + np.minimum(np.maximum(-dx, -dy), 0)); ident[np.ix_(iy, ix)] = n; dist[np.ix_(iy, ix)] = q
    wx, wy = noise(8, 70) * .7, noise(8, 70) * .7; i, d = warp(ident, wx, wy), warp(dist, wx, wy); k = sm(-.002, .012, d); f = sm(0, .05, d); y, x = np.mgrid[0:N, 0:N] * PX
    h = .014 * k * per(i, .7, 1.2, 1) + f * (.0030 * noise(4, 40, 1.2) + .0011 * noise(40, 260, .7)) + f * (np.sin(x * 2) * per(i, -.003, .003, 2) + np.cos(y * 2) * per(i, -.003, .003, 3)); c = cracks(9, 1.2) * f * (per(i, 0, 1, 5) > .45); h -= .007 * c; pit = sm(1.6, 2.6, noise(20, 140, .6)) * f; h -= .003 * pit
    col = tint([1, 1, 1], i, .10, .02, 3, [("#8f877d", 5), ("#857f7a", 4), ("#99907f", 3), ("#7d7873", 3), ("#8a7a6c", 1.6)]); col = grit(col, .11) * (1 - .5 * c - .2 * pit)[..., None]; col *= (1 - .20 * sm(.2, 1.8, noise(1.5, 7)))[..., None]; m = rgb("#5e564b") * (1 + .2 * noise(30, 260, .5))[..., None]; k = k[..., None]; return finish(m * (1 - k) + col * k, h, .72 - .12 * k[..., 0], .20)
def cobble():
    i, d, o = cells(26, .62, 1.0); wx, wy = noise(6, 60) * 1.6, noise(6, 60) * 1.6; i, d = warp(i, wx, wy), warp(d, wx, wy); k = sm(.003, .016, d); dome = np.sqrt(np.clip(d / .07, 0, 1)); h = .022 * k * dome * per(i, .7, 1.2, 1) + .0016 * k * noise(20, 200, .8)
    mud = sm(-.2, 1.3, noise(1.5, 8, 1.2)); h = np.maximum(h, .010 * mud + .003 * noise(20, 120, .8) * mud); cov = sm(.0, .004, h - (.010 * mud + .003 * noise(20, 120, .8) * mud) + .002)[..., None] * k[..., None]
    c = grit(tint([1, 1, 1], i, .14, .03, 3, [("#827a72", 5), ("#75737a", 3), ("#8d8272", 3), ("#6d6259", 2)]), .10); m = rgb("#6a5847") * (1 + .13 * noise(10, 260, .7))[..., None]; return finish(m * (1 - cov) + c * cov, h, .82, .10)
def gravel(base, tone2, peb, grass=0.0):
    i, d, o = cells(64, 1.0); k = sm(.002, .012, d) * (per(i, 0, 1, 9) < peb); i2, d2, o2 = cells(30, 1.0); k2 = sm(.004, .02, d2) * (per(i2, 0, 1, 8) < peb * .35); b = noise(1.5, 40, 1.25); h = .012 * b + .004 * noise(30, 300, .7) + .010 * k * np.sqrt(np.clip(d / .03, 0, 1)) + .020 * k2 * np.sqrt(np.clip(d2 / .06, 0, 1))
    c = rgb(base)[None, None] * (1 - sm(-1, 1.2, b))[..., None] + rgb(tone2)[None, None] * sm(-1, 1.2, b)[..., None]; c = c * (1 + .16 * noise(20, 400, .5))[..., None]; s = tint([1, 1, 1], i, .2, .04, 3, [("#8f867a", 3), ("#7a7476", 3), ("#6b5f55", 3)]); s2 = tint([1, 1, 1], i2, .16, .03, 4, [("#8a8278", 3), ("#76727a", 3)])
    c = c * (1 - k[..., None] * .8) + s * k[..., None] * .8; c = c * (1 - k2[..., None]) + s2 * k2[..., None]
    if grass:
        g = sm(.0, .9, noise(1.5, 14, 1.1) + .35 * noise(20, 120, .6)) * grass; bl = np.zeros((N, N)); hu = np.zeros((N, N))
        for a in range(5): bl = np.maximum(bl, sm(.4, 2.2, warp(noise(30, 380, .2, 5.0, 1.0), (np.arange(N)[:, None] * (a - 2) * .22 % N) + a * 211, np.zeros((N, N)) + a * 97)))
        gc = rgb("#5f5a38") * (.45 + .95 * bl[..., None]) * (1 + .20 * noise(2, 20)[..., None]); gc = gc * (1 + sm(.3, 1.5, noise(2, 12))[..., None] * np.array([.45, .22, -.05])); h = h + .018 * bl * g; g = (g * sm(.02, .5, bl + g * .6))[..., None]; c = c * (1 - g) + gc * g
    return finish(c, h, .92, .03)
def dirt(): return gravel("#5f5045", "#877663", .42)
def moor(): return gravel("#5b4e42", "#776651", .22, 1.0)
def rock():
    r = np.zeros((N, N))
    for s, a in ((5, .55), (11, .28), (23, .14)): i, d, o = cells(s, 1.0, .62); wx, wy = noise(3, 30) * 9 / s * 3, noise(3, 30) * 9 / s * 3; i, o0, o1, d = warp(i, wx, wy), warp(o[..., 0], wx, wy), warp(o[..., 1], wx, wy), warp(d, wx, wy); r += a * (o0 * per(i, -.55, .55, s) + o1 * per(i, -.7, .3, s + 1) + per(i, -.12, .12, s + 2) - .07 * sm(.03, 0, d))
    st = noise(3, 90, 1.1, 1.0, 1.7); h = r * .30 + .007 * st + .005 * noise(20, 260, .8); h -= .02 * cracks(9, 1.6); c = rgb("#6e6866") * (1 + .16 * noise(2, 30, 1.1))[..., None]; b = sm(-.5, 1.4, noise(1.5, 10))[..., None]; c = c * (1 - b * .5) + rgb("#7c6a59") * b * .5; c = grit(c, .14) * (1 + .5 * np.clip((h - blur(h, 12)) / .05, -.6, .6))[..., None]; return finish(c, h, .85, .07, 1.0, .5)
def timber():
    """Planks run along u, 0.14 to 0.2 m wide."""
    i, d, u, v = courses(Q.uniform(.13, .20, 24), (1.7, 3.2), .0035, .004, .0008); k = sm(-.001, .007, d); g = np.zeros((N, N)); off = per(i, 0, N, 6).astype(int); y, x = np.mgrid[0:N, 0:N]; a, b = noise(14, 420, .5, 16, 1.0), noise(5, 90, 1.0, 11, 1.0); a = a[(y + off) % N, (x + off * 3) % N]; b = b[(y + off) % N, (x + off * 3) % N]
    h = .011 * k * per(i, .7, 1.2, 1) + k * (.0016 * a + .0022 * b); split = sm(1.5, 2.3, a + .5 * b) * k; h -= .005 * split; nail = np.zeros((N, N)); un = np.abs(u); nail = sm(.4865, .489, un) * sm(.494, .4915, un) * sm(.18, .22, np.abs(v)) * sm(.32, .28, np.abs(v)); h += .002 * nail
    c = tint([1, 1, 1], i, .17, .03, 3, [("#7d5f45", 4), ("#6b5040", 4), ("#8a6b4e", 2), ("#5b463a", 3), ("#84725f", 2)]); c = c * (1 + .13 * a + .10 * b)[..., None] * (1 - .55 * split)[..., None]; c = c * (1 - nail[..., None]) + .13 * nail[..., None]; return finish(c * (.25 + .75 * k[..., None]), h, .76, .10)
def plate():
    """Riveted iron sheets, 1.0 x 0.8 m."""
    i, d, u, v = courses([.8] * 5, (.98, 1.02), .0025, .006, 0, True); k = sm(0, .006, d); h = .005 * k + .0011 * noise(2, 20, 1.2) + .0005 * noise(30, 300, .6); e = np.abs(d - .045); y, x = np.mgrid[0:N, 0:N] * PX; best = np.zeros((N, N))
    px = np.abs(((u * 1.0 + .5) * 8) % 1 - .5) / 8; pz = np.abs(((v * .8 + .4) * 10) % 1 - .5) / 10; along = np.where(np.abs(v) * .8 + .1 > np.abs(u) * 1.0, np.hypot(px, np.abs(v * .8) - .355), np.hypot(pz, np.abs(u) - .455)); riv = np.sqrt(np.clip(1 - (along / .017) ** 2, 0, 1)); h = h + .010 * riv
    rust = sm(.1, 1.7, noise(2, 40, 1.0) + .5 * sm(.05, 0, d)); c = tint(rgb("#565960"), i, .12, .015, 2); c = c * (1 + .10 * noise(3, 60, .9) + .06 * noise(60, 400, .3))[..., None]; rc = rgb("#7a4a30") * (1 + .25 * noise(10, 300, .6))[..., None]; r = (rust * .62)[..., None]; scr = sm(1.9, 2.6, noise(20, 300, .4, 9, 1.0)); c = c * (1 - r) + rc * r + .10 * scr[..., None]; return finish(c * (.3 + .7 * k[..., None]), h, .46 + .36 * rust, .75 * (1 - rust * .8))
def iron():
    h = .0022 * noise(8, 60, 1.0) + .0007 * noise(60, 400, .5); rust = sm(.3, 1.9, noise(2, 60, .9)); c = rgb("#4c4e55") * (1 + .13 * noise(3, 80, .8))[..., None]; r = (rust * .5)[..., None]; c = c * (1 - r) + rgb("#74482f") * (1 + .2 * noise(10, 300, .6))[..., None] * r; return finish(c, h, .44 + .35 * rust, .80 * (1 - .7 * rust))
def slate():
    """Roof slates: v runs down the slope; each course overlaps the next."""
    i, d, u, v = courses([.16] * 25, (.14, .23), .003, .004, .0008); k = sm(0, .005, d); h = .010 * k + .016 * (v + .5) * k * per(i, .8, 1.2, 4) + .0012 * noise(20, 220, .7) * k; c = tint([1, 1, 1], i, .16, .025, 3, [("#565b69", 5), ("#4b505e", 4), ("#656572", 3), ("#6a5a58", 1.4), ("#5b6560", 1)]); c = grit(c, .10); l = sm(.9, 2.0, noise(4, 50, .9))[..., None]; c = c * (1 - .35 * l) + rgb("#7b7a5c") * .35 * l; return finish(c * (.35 + .65 * k[..., None]), h, .60, .26)
def brick():
    c, h, i, d, k = stone([.0909] * 44, (.19, .23), .0032, .005, .0012, [("#8a4b39", 5), ("#77402f", 4), ("#965a42", 3), ("#5f3a34", 3), ("#4a3535", 1.6)], .009, .0016, 0, .14, "#5d5049", .25, .4); s = sm(-.2, 1.6, noise(1.5, 9))[..., None]; return finish(c * (1 - .35 * s), h, .84, .07)
def cloth():
    y, x = np.mgrid[0:N, 0:N]; w = np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2); h = .0004 * w + .0018 * noise(3, 24, 1.2, 1.0, 4.0); c = np.ones((N, N, 3)) * .80 * (1 + .05 * w + .05 * noise(40, 400, .3) + .06 * noise(2, 14))[..., None]; return finish(c, h, .88, .04, 1.0, .2)
def slag():
    i, d, o = cells(30, 1.0); k = np.sqrt(np.clip(d / .05, 0, 1)); h = .045 * k * per(i, .4, 1.2, 1) + .02 * (o[..., 0] * per(i, -1, 1, 2) + o[..., 1] * per(i, -1, 1, 3)) + .003 * noise(20, 260, .7); c = grit(tint([1, 1, 1], i, .2, .03, 3, [("#3c3a3e", 5), ("#4b4648", 3), ("#58483f", 2)]), .14); return finish(c, h, .60, .30, .8)


def paint(name):
    global Q; Q = np.random.default_rng(zlib.crc32(name.encode())); return globals()[name]()


def job(a):
    out, n = a; x, y = paint(n); Image.fromarray(x, "RGBA").save(f"{out}/{n}_a.png"); Image.fromarray(y, "RGBA").save(f"{out}/{n}_b.png"); return n


if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); want = sys.argv[2:] or NAMES
    with Pool(5) as p:
        for n in p.imap_unordered(job, [(out, n) for n in want]): print(n, flush=True)
