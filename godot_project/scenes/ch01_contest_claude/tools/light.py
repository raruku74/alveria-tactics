"""Shared light set-up of the cathedral (sun, sky, flames) and the stained glass that colours it."""
import numpy as np
from forge import unit, fbm
import world

ELEV = np.radians(37.0)
_h = unit(np.array([0.40, 0.917]))
SUN_DIR = np.array([_h[0] * np.cos(ELEV), -np.sin(ELEV), _h[1] * np.cos(ELEV)])     # direction the light travels
SUN = np.array([1.0, 0.80, 0.55]) * 2.7
FIRE = np.array([1.0, 0.50, 0.20])
LAMP = np.array([1.0, 0.70, 0.38])
H1, H2 = world.H1, world.H2

# kind, position of the flame, colour, energy, reach
FLAMES = [
    ("brazier", (6.88, H1 + 1.24, 4.60), FIRE, 2.6, 5.2), ("brazier", (10.12, H1 + 1.24, 4.60), FIRE, 2.6, 5.2),
    ("brazier", (4.55, H2, .95), FIRE, 2.0, 4.4), ("brazier", (12.55, H2, .75), FIRE, 2.0, 4.4),
    ("post", (5.98, .50, 12.05), LAMP, 1.7, 4.0), ("post", (11.02, .50, 13.95), LAMP, 1.7, 4.0),
    ("torch", (1.04, H2 + .62, 4.90), FIRE, 1.7, 3.8), ("brazier", (15.55, H2, 2.55), FIRE, 1.8, 4.2),
    ("brazier", (16.42, H2 + .03, 9.55), FIRE, 2.8, 5.4),
]
FLAME_LIFT = {"brazier": .72, "post": .62, "torch": .22}

# glass atlas: x 0..17, y 0..11 metres on the plane z = FACADE_Z
GW, GH, GP = 17.0, 11.0, 48


def _hash(*k):
    s = 0.0
    for i, a in enumerate(k): s = s + np.sin(np.asarray(a, float) * (12.9898 + 37.7 * i) + 4.1 * i) * 43758.5453
    return s - np.floor(s)


def srgb(*c): return np.array(c, float)


def paint_glass():
    W, H = int(GW * GP), int(GH * GP)
    x = (np.arange(W) + .5) / GP; y = GH - (np.arange(H) + .5) / GP
    X, Y = np.meshgrid(x, y)
    rgb = np.zeros((H, W, 3)); a = np.zeros((H, W))
    cx, cy, R = world.ROSE
    qx, qy = X - cx, Y - cy
    r, th = np.hypot(qx, qy), np.arctan2(qx, qy)
    ruby, gold, azure, sky, violet, green, pearl = (srgb(.98, .16, .20), srgb(1., .70, .16), srgb(.10, .30, .98), srgb(.24, .74, 1.), srgb(.62, .22, .92), srgb(.12, .84, .52), srgb(1., .93, .78))
    def cells(n, off=0.0): return np.floor(th / (2 * np.pi / n) + off)
    def loc(n, off, rad):
        s = 2 * np.pi / n; b = (th / s + off) % 1 - .5
        return np.hypot(r * np.sin(b * s), r * np.cos(b * s) - rad)
    k12, k24 = cells(12, .5), cells(24, .5)
    c = np.where((r < .52)[..., None], pearl, azure)
    c = np.where(((r < .52) & (loc(6, .5, .27) > .15))[..., None], ruby, c)
    pet = (r >= .52) & (r < 1.70)
    pc = np.where((k12 % 2 == 0)[..., None], gold, ruby); c = np.where(pet[..., None], pc, c)
    inner = pet & (np.abs(((th / (2 * np.pi / 12) + .5) % 1) - .5) * r < .30 * .62 * np.clip((r - .52) / .8, .1, 1)) & (r < 1.45)
    c = np.where(inner[..., None], np.where((k12 % 2 == 0)[..., None], pearl, srgb(1., .45, .30)), c)
    c = np.where((pet & (loc(12, .5, 1.36) < .20))[..., None], np.where((k12 % 2 == 0)[..., None], sky, gold), c)
    ring = r >= 1.70
    c = np.where((ring & (k24 % 2 == 0))[..., None], srgb(.16, .22, .95), c); c = np.where((ring & (k24 % 2 == 1))[..., None], srgb(.10, .48, .92), c)
    disc = ring & (loc(24, .5, 1.98) < .185)
    c = np.where(disc[..., None], np.where((k24 % 4 == 0)[..., None], gold, np.where((k24 % 4 == 2)[..., None], ruby, np.where((k24 % 4 == 1)[..., None], violet, green))), c)
    c = np.where((ring & (loc(24, .5, 1.98) < .075))[..., None], pearl, c)
    d = world.rose_2d(np.stack([qx, qy], -1))
    m = r < R
    rgb[m] = c[m]; a[m] = 1
    lead = np.minimum(np.abs((r * 7.0) % 1 - .5) / 7.0 * 2, 9)
    dark = np.where(m, np.clip((d - .004) / .02, 0, 1), 1)
    from world import LANCETS, SILL, SPRING, pointed
    for i, (lx, w) in enumerate(LANCETS):
        _, inside, top = pointed(lx, w, SPRING, 1.7)
        m2 = inside(X, Y) & (Y > SILL)
        u, v = (X - lx) / (w / 2), Y
        dia = (np.floor((X * 3.4 + Y * 2.6)) + 3 * np.floor((X * 3.4 - Y * 2.6)))
        h = _hash(dia, i)
        base = np.where((h < .40)[..., None], srgb(1., .82, .48), np.where((h < .68)[..., None], srgb(.70, .93, .88), np.where((h < .86)[..., None], srgb(1., .64, .34), srgb(.40, .70, 1.))))
        border = np.abs(u) > .80
        base = np.where(border[..., None], np.where((np.floor(Y * 5) % 2 == 0)[..., None], ruby, srgb(.14, .34, .96)), base)
        for my in (3.8, 4.5):
            q = np.hypot((X - lx) / (w * .34), (Y - my) / .30)
            base = np.where((q < 1)[..., None], np.where((q < .55)[..., None], (gold, sky, ruby, gold)[i], (azure, ruby, azure, violet)[i]), base)
        l = np.minimum(np.abs((X * 3.4 + Y * 2.6) % 1 - .5), np.abs((X * 3.4 - Y * 2.6) % 1 - .5))
        rgb[m2] = base[m2]; a[m2] = 1
        dark = np.where(m2, np.where(l > .455, .25, 1), dark)
    n = fbm(np.stack([X * 5, Y * 5, 0 * X], -1), 2)
    rgb = rgb * (.72 + .56 * n)[..., None]
    broken = (_hash(np.floor(X * 6), np.floor(Y * 6)) > .955) & (fbm(np.stack([X * .9, Y * .9, 0 * X + 3], -1), 2) > .5)
    rgb = np.where(broken[..., None], srgb(1., .97, .90), rgb)      # missing panes let the plain sun through
    rgb = rgb * dark[..., None]
    return np.clip(rgb, 0, 1), a


GOX, GOW, GOH, GOP = -6.0, 28.0, 14.0, 40       # sun mask on the facade plane: x0, width, height, px per metre
_G = None
GLASS_GAIN = 3.4        # coloured light must read as strongly as the open sun


def gobo():
    """What the north wall lets through: coloured panes, dark masonry, open sky above the ruined top. Linear light."""
    global _G
    if _G is not None: return _G
    W, H = int(GOW * GOP), int(GOH * GOP)
    x = GOX + (np.arange(W) + .5) / GOP; y = GOH - (np.arange(H) + .5) / GOP
    X, Y = np.meshgrid(x, y)
    glass, a = paint_glass()
    gi = np.clip(((GH - Y) * GP).astype(int), 0, glass.shape[0] - 1); gj = np.clip((X * GP).astype(int), 0, glass.shape[1] - 1)
    ok = (X >= 0) & (X < GW) & (Y < GH)
    A = np.where(ok, a[gi, gj], 0)
    sky_ = np.broadcast_to(world.skyline(x)[None], X.shape); sky_ = sky_ + .22 * (_hash(np.floor(X * 1.7), np.floor(Y * 2.8)) - .5)
    out = np.where((Y > sky_)[..., None], 1.0, 0.0) * np.ones(3)
    out = np.where((A > .5)[..., None], np.minimum(glass[gi, gj] ** 1.7 * 1.55, 1.0), out)
    # stone tracery
    cx, cy, R = world.ROSE
    d = world.rose_2d(np.stack([X - cx, Y - cy], -1)); out[(np.hypot(X - cx, Y - cy) < R) & (d < .0)] = 0
    for lx, w in world.LANCETS:
        k = .5 * w; bar = (np.abs(X - lx) < .035) & (Y < world.SPRING - .15) | (np.abs(np.abs(X - lx) - k) < .03)
        for s in (-1, 1): bar |= (np.abs(np.hypot(X - lx - s * k * .5, Y - world.SPRING + .15) - k * .48) < .035) & (Y > world.SPRING - .15)
        out[(np.abs(X - lx) < k) & (Y > world.SILL) & (Y < world.SPRING + 1.2) & bar] = 0
    _G = np.concatenate([out, (A > .5)[..., None] * 1.0], -1)
    return _G


def through_glass(p):
    """Colour the sun has at world points p after the north wall (shadowing by everything else is separate)."""
    t = (world.FACADE_Z - .15 - p[:, 2]) / SUN_DIR[2]
    q = p + SUN_DIR * t[:, None]
    g = gobo()
    i = ((GOH - q[:, 1]) * GOP).astype(int); j = ((q[:, 0] - GOX) * GOP).astype(int)
    ok = (i >= 0) & (i < g.shape[0]) & (j >= 0) & (j < g.shape[1]) & (t < 0)
    out = np.ones((len(p), 3)); s = g[i[ok], j[ok]]; out[ok] = s[:, :3] * (1 + (GLASS_GAIN - 1) * s[:, 3:])
    return out


def sky(d):
    up = np.clip(d[:, 1], 0, 1)[:, None]
    to_sun = np.clip(-(d @ SUN_DIR), 0, 1)[:, None]
    hz = d.copy(); hz[:, 1] = 0; hz = unit(hz); s = np.clip(-(hz @ unit(np.array([SUN_DIR[0], 0, SUN_DIR[2]]))) * .5 + .5, 0, 1)[:, None]
    zen = np.array([.36, .60, .92]); east = np.array([.42, .50, .84]); west = np.array([1.05, .74, .55])
    hor = east + (west - east) * s ** 2.2
    return hor + (zen - hor) * up ** .55 + np.array([1.0, .68, .36]) * to_sun ** 12
