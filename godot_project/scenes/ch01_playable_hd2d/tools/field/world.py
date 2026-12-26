"""The drowned cathedral: every wall, stair, pier, window and ruin of the contest chapter, in world metres."""
import numpy as np
from forge import *
import statue
from make_map import ROWS, STEP

H1, H2 = STEP, STEP * 2          # causeway / chancel height; the water surface is y = 0
FACADE_Z = -1.6
ROSE = (8.5, 7.75, 2.35)         # centre x, centre y, radius
LANCETS = [(3.05, 1.15), (5.0, 1.15), (12.0, 1.15), (13.95, 1.15)]
SILL, SPRING = 2.75, 5.35

LIME = np.array([0.80, 0.755, 0.67])
PAVE = np.array([0.70, 0.67, 0.60])
WARM = np.array([0.76, 0.66, 0.53])
SLATE = np.array([0.50, 0.53, 0.54])
WOOD = np.array([0.56, 0.42, 0.29])
OLDWOOD = np.array([0.60, 0.54, 0.47])


def sym(x, y):
    return ROWS[y][x] if 0 <= y < len(ROWS) and 0 <= x < len(ROWS[0]) else "~"


def tone(base, spread=0.09, hue=0.03):
    return np.clip(base * rng.uniform(1 - spread, 1 + spread) * (1 + rng.uniform(-hue, hue, 3)), 0.02, 1)


# --- floors ------------------------------------------------------------------------------------------------------------

def slabs(F, x, z, top, base, thick=0.22, sink=0.0, extra=0.0, gap=0.018, seed=None):
    """One walkable tile, cut into flagstones along the tile grid so the board reads without an overlay."""
    r = np.random.default_rng(seed if seed is not None else int(x * 131 + z * 7919) & 0xffff)
    cuts = [[(0, 0, 1, 1)], [(0, 0, .5, 1), (.5, 0, 1, 1)], [(0, 0, 1, .5), (0, .5, 1, 1)],
            [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, 1, 1)], [(0, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)],
            [(0, 0, .5, 1), (.5, 0, 1, .5), (.5, .5, 1, 1)], [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)]]
    for (a, b, c, d) in cuts[r.choice(len(cuts), p=[.10, .13, .13, .18, .18, .16, .12])]:
        w, l = c - a - gap * 2, d - b - gap * 2
        y = top - thick / 2 + r.uniform(-.014, .010) - sink * r.random()
        tilt = euler(r.uniform(-.9, .9) + sink * r.uniform(-30, 30), 0, r.uniform(-.9, .9) + sink * r.uniform(-30, 30))
        t = np.clip(base * r.uniform(.88, 1.10) * (1 + r.uniform(-.035, .035, 3)), .02, 1)
        F.block("stone", (x + (a + c) / 2, y, z + (b + d) / 2), (w, thick, l), t, tilt, bevel=.032, jitter=.007, drop=("y-",), extra=extra)


def masonry_z(F, x0, x1, y0, y1, z, base, keep=None, depth=.34, course=.33, face=1, extra=0.0, chunk=None, rough=.018, long=(.42, .78), back=False):
    """Ashlar wall in the XY plane whose face looks to +z (face=1). keep(x, y) -> bool cuts openings and ruined tops."""
    y = y0; k = 0
    while y < y1 - .05:
        h = min(course * rng.uniform(.88, 1.10), y1 - y)
        if y1 - (y + h) < .12: h = y1 - y
        x = x0 - (rng.uniform(.1, .4) if k % 2 else 0)
        while x < x1 - .02:
            w = rng.uniform(*long)
            a, b = max(x, x0), min(x + w, x1)
            if x1 - b < .14: b = x1
            x = b if b == x1 else x + w
            if b - a < .06: continue
            if keep is not None and not keep((a + b) / 2, y + h / 2, (b - a) / 2, h / 2): continue
            g = .010
            F.block("stone", ((a + b) / 2, y + h / 2, z - face * (depth / 2 - rng.uniform(-rough, rough))), (b - a - g * 2, h - g * 2, depth),
                    tone(base), bevel=.030, jitter=.006, extra=extra, chunk=chunk)
            if back:       # nothing may shine through the joints
                F.block("stone", ((a + b) / 2, y + h / 2, z - face * depth * .62), (b - a + .05, h + .05, depth * .5), SLATE * .4, bevel=.01, chunk=chunk)
        y += h; k += 1


def masonry_x(F, z0, z1, y0, y1, x, base, keep=None, depth=.34, course=.33, face=-1, extra=0.0, chunk=None, rough=.018, long=(.42, .78)):
    """The same in the ZY plane; face=-1 looks west."""
    sub = Forge()
    masonry_z(sub, z0, z1, y0, y1, 0.0, base, keep, depth, course, 1, extra, None, rough, long)
    m = np.array([[0, 0, float(face)], [0, 1, 0], [1, 0, 0]])
    for lst in sub.parts.values():
        for v, n, f, t, e in lst:
            F.add("stone", v @ m.T + np.array([x, 0, 0]), n @ m.T, f, t, e, chunk)


def moulding(F, a, b, prof, base, chunk=None, mat="stone", out=None):
    """Extrudes a (offset, height) profile along a -> b; blocks of ~0.9 m so the joints show."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d); d = d / L
    out = unit(np.cross(d, [0, 1, 0])) if out is None else np.asarray(out, float)
    n = max(1, round(L / .9)); prof = np.asarray(prof, float)
    for i in range(n):
        t0, t1 = i / n + .006 / L, (i + 1) / n - .006 / L
        p = np.stack([a + d * L * t + out * prof[:, :1] + np.array([0, 1.0, 0]) * prof[:, 1:] for t in (t0, t1)])
        c = tone(base, .07)
        nn = np.gradient(prof, axis=0); nr = out * nn[:, 1:] * 1 - np.array([0, 1.0, 0]) * nn[:, :1]
        sgn = np.sign((nr * (out * (prof[:, :1] - prof[:, 0].min() + .1) + np.array([0, 1.0, 0]) * (prof[:, 1:] - prof[:, 1].mean()))).sum() + 1e-9)
        m = len(prof); v = p.reshape(-1, 3); f = np.array([[j, j + 1, m + j + 1] for j in range(m - 1)] + [[j, m + j + 1, m + j] for j in range(m - 1)])
        F.add(mat, v, np.tile(nr * sgn, (2, 1)), f, c, 0.0, chunk)
        for q, s in ((p[0], -1), (p[1], 1)):
            c0 = q.mean(0); vv = np.concatenate([q, c0[None]]); ff = np.array([[j, j + 1, m] for j in range(m - 1)] + [[m - 1, 0, m]])
            F.add(mat, vv, np.repeat((d * s)[None], m + 1, 0), ff, c, 0.0, chunk)


CORNICE = [(0, 0), (.05, .01), (.09, .07), (.15, .09), (.17, .16), (.14, .20), (0, .21)]
BASE = [(0, .30), (.05, .29), (.07, .22), (.13, .18), (.14, .02), (0, 0)][::-1]


def pointed(cx, w, spring, k=1.35):
    """Pointed arch: list of points along the intrados from left to right, and an inside test."""
    r = w * k * .5 * 1.0 + w * .5 * (k - 1); r = w * .5 * k
    c = w * .5 * (k - 1)
    top = np.sqrt(r * r - c * c)
    def inside(x, y):
        dx = np.abs(x - cx)
        return np.where(y <= spring, dx < w / 2, (dx + c) ** 2 + (y - spring) ** 2 < r * r)
    a = np.linspace(0, np.arctan2(top, c), 9)
    right = np.stack([cx - c + r * np.cos(a), spring + r * np.sin(a)], -1)
    left = np.stack([2 * cx - right[:, 0], right[:, 1]], -1)
    return np.concatenate([left, right[::-1][1:]]), inside, spring + top


def voussoirs(F, pts, z, base, band=.24, depth=.42, chunk=None, xy=lambda p, z: np.array([p[0], p[1], z]), rot=None, dead=None):
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)])
    n = max(3, round(s[-1] / .30))
    for i in range(n):
        t = (i + .5) / n * s[-1]
        p = np.array([np.interp(t, s, pts[:, k]) for k in (0, 1)]); q = np.array([np.interp(t + .02, s, pts[:, k]) for k in (0, 1)])
        d = unit(q - p); o = np.array([-d[1], d[0]])
        if dead is not None and dead(p): continue
        c = p + o * band * .5
        a = np.degrees(np.arctan2(d[1], d[0]))
        R = euler(0, 0, a)
        if rot is not None: R = rot @ R
        F.block("stone", xy(c, z), (s[-1] / n - .015, band, depth), tone(base, .08), R, bevel=.03, jitter=.004, chunk=chunk)


# --- the great north wall --------------------------------------------------------------------------------------------

def skyline(x):
    """Ruined top of the north wall: the west side has fallen, which is where the open sunlight comes in."""
    y = np.interp(x, [-6, -3, -1, .8, 2.2, 3.4, 4.6, 6.0, 7.0, 8.5, 10, 11.5, 13, 15, 17, 19, 22],
                  [1.0, 1.8, 2.6, 2.2, 3.2, 4.6, 6.6, 9.6, 11.3, 12.4, 11.3, 9.9, 9.5, 8.7, 9.2, 6.0, 4.0])
    x = np.asarray(x, float)
    return y + .55 * (noise3(np.stack([x * 1.9, 0 * x, 0 * x + 3.3], -1)) - .5) + .35 * (noise3(np.stack([x * 5.1, 0 * x, 0 * x + 7.7], -1)) - .5)


def north_wall(F):
    holes = [pointed(cx, w, SPRING, 1.7) for cx, w in LANCETS]
    rx, ry, rr = ROSE

    def keep(x, y, hw, hh):
        if y > skyline(x): return False
        if np.hypot(x - rx, y - ry) < rr + .16: return False
        for (pts, inside, top), (cx, w) in zip(holes, LANCETS):
            if y > SILL - .05 and abs(x - cx) < w / 2 + .20 and (y < SPRING or inside(cx + (x - cx) * .80, y - .12)): return False
        return True
    masonry_z(F, -6.0, 22.0, -.5, 12.8, FACADE_Z, LIME * .97, keep, depth=.52, course=.36, back=True)
    for (pts, inside, top), (cx, w) in zip(holes, LANCETS):
        dead = lambda p: p[1] > skyline(p[0]) - .1
        jamb = np.array([[cx - w / 2, y] for y in np.linspace(SILL, SPRING, 6)])
        voussoirs(F, np.concatenate([jamb[:-1], pts, np.array([[cx + w / 2, y] for y in np.linspace(SPRING, SILL, 6)])[1:]]), FACADE_Z - .10, LIME * 1.05, .22, .56, dead=dead)
        F.block("stone", (cx, SILL - .08, FACADE_Z + .02), (w + .5, .16, .46), tone(LIME * 1.04), bevel=.04)
        lancet_tracery(F, cx, w, top)
    rose(F)
    # string courses and shafts between the bays
    for y in (2.35,):
        moulding(F, (22, y, FACADE_Z), (1.8, y, FACADE_Z), CORNICE, LIME, out=(0, 0, 1))
    for x in (1.9, 4.02, 6.05, 10.95, 12.98, 15.1, 17.6):
        top = min(skyline(x) - .3, 9.0)
        if top < 2.6: continue
        F.lathe("stone", (x, 0, FACADE_Z + .05), [(H2 - .1, .24), (H2 + .15, .24), (H2 + .22, .19), (H2 + .3, .15), (top - .5, .14), (top - .45, .19), (top - .35, .16), (top - .1, .25), (top, .26)],
                tone(LIME * 1.03, .05), 14, 8, .22)
    # corbel frieze under the rose
    for i in range(11):
        F.block("stone", (rx - 1.75 + i * .35, 4.62, FACADE_Z + .06), (.17, .22, .20), tone(LIME), bevel=.05)
    moulding(F, (rx + 1.95, 4.75, FACADE_Z), (rx - 1.95, 4.75, FACADE_Z), CORNICE, LIME * 1.03, out=(0, 0, 1))


def ring2(p, c, r, w):
    return np.abs(np.hypot(p[..., 0] - c[0], p[..., 1] - c[1]) - r) - w


def bar2(p, a, b, w):
    a, b = np.asarray(a), np.asarray(b); pa, ba = p[..., :2] - a, b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - w


def rose_2d(q):
    """Tracery of the rose in its own plane (unit = metres from the centre)."""
    R = ROSE[2]
    r = np.hypot(q[..., 0], q[..., 1]); a = np.arctan2(q[..., 0], q[..., 1])
    d = np.minimum(np.abs(r - (R - .02)) - .15, np.abs(r - .52) - .055)
    for n, off, r0, r1, w in ((12, 0.5, .52, 1.42, .040), (24, 0.5, 1.62, 2.3, .034)):
        s = 2 * np.pi / n; b = (a / s + off) % 1.0 - .5
        bx = r * np.sin(b * s); by = r * np.cos(b * s)
        d = np.minimum(d, np.maximum(np.abs(bx) - w, np.maximum(r0 - by, by - r1)))
    n = 12; s = 2 * np.pi / n; b = (a / s) % 1.0 - .5            # petal heads
    bx, by = r * np.sin(b * s), r * np.cos(b * s)
    d = np.minimum(d, np.maximum(np.abs(np.hypot(bx, by - 1.36) - .33) - .040, 1.28 - by))
    d = np.minimum(d, np.abs(r - 1.72) - .035)
    b = (a / s + .5) % 1.0 - .5
    bx, by = r * np.sin(b * s), r * np.cos(b * s)
    d = np.minimum(d, np.abs(np.hypot(bx, by - 1.98) - .185) - .030)
    b = (a / s) % 1.0 - .5
    bx, by = r * np.sin(b * s), r * np.cos(b * s)
    d = np.minimum(d, np.abs(np.hypot(bx, by - 1.98) - .185) - .030)
    b = (a / (2 * np.pi / 6)) % 1.0 - .5
    bx, by = r * np.sin(b * 2 * np.pi / 6), r * np.cos(b * 2 * np.pi / 6)
    d = np.minimum(d, np.abs(np.hypot(bx, by - .27) - .16) - .028)
    return d


def rose(F):
    cx, cy, R = ROSE

    def sdf(p):
        q = np.stack([p[..., 0] - cx, p[..., 1] - cy], -1)
        d = rose_2d(q)
        z = np.abs(p[..., 2] - (FACADE_Z - .12)) - .11
        return smax(d, z, .03)
    F.sculpt("stone", sdf, (cx - R - .3, cy - R - .3, FACADE_Z - .30), (cx + R + .3, cy + R + .3, FACADE_Z + .06), .045, tone(LIME * 1.06, 0), chunk="rose")
    a = np.linspace(0, 2 * np.pi, 97)
    circ = np.stack([cx - np.sin(a) * (R + .10), cy + np.cos(a) * (R + .10)], -1)[::-1]
    voussoirs(F, circ, FACADE_Z - .06, LIME * 1.08, .30, .62)
    circ = np.stack([cx - np.sin(a) * (R + .42), cy + np.cos(a) * (R + .42)], -1)[::-1]
    voussoirs(F, circ, FACADE_Z + .03, LIME * .98, .14, .40)
    glass_disc(F, cx, cy, R)


def glass_disc(F, cx, cy, R):
    g = np.linspace(-R, R, 13); X, Y = np.meshgrid(g, g, indexing="ij")
    P = np.stack([cx + X, cy + Y, np.full_like(X, FACADE_Z - .15)], -1)
    F.grid("glass", P, (1, 1, 1), chunk="glass")


def lancet_tracery(F, cx, w, top):
    k = .5 * w

    def sdf(p):
        q = p[..., :2] - np.array([cx, 0.0])
        d = np.abs(q[..., 0]) - .035
        d = np.where(q[..., 1] > SPRING - .15, 9, d)
        for s in (-1, 1):
            r = np.hypot(q[..., 0] - s * k * .5, q[..., 1] - (SPRING - .15))
            d = np.minimum(d, np.maximum(np.abs(r - k * .48) - .035, SPRING - .15 - q[..., 1]))
        d = np.minimum(d, np.abs(np.hypot(q[..., 0], q[..., 1] - SPRING - .62) - .27) - .035)
        for y in (3.45, 4.15, 4.85):
            d = np.minimum(d, np.maximum(np.abs(q[..., 1] - y) - .018, np.abs(q[..., 0]) - k))
        d = np.maximum(d, np.abs(q[..., 0]) - k)
        sky = np.interp(cx, [3, 5], [4.35, 99])
        d = np.maximum(d, q[..., 1] - sky)
        return smax(d, np.abs(p[..., 2] - (FACADE_Z - .12)) - .07, .02)
    F.sculpt("stone", sdf, (cx - k, SILL - .02, FACADE_Z - .24), (cx + k, top + .1, FACADE_Z + .0), .045, tone(LIME * 1.05, 0), chunk="rose")
    x = np.linspace(cx - k, cx + k, 4); y = np.linspace(SILL, top, 9)
    X, Y = np.meshgrid(x, y, indexing="ij")
    F.grid("glass", np.stack([X, Y, np.full_like(X, FACADE_Z - .15)], -1), (1, 1, 1), chunk="glass")


# --- the stepped floor ------------------------------------------------------------------------------------------------

def floors(F):
    H, W = len(ROWS), len(ROWS[0])
    for y in range(H):
        for x in range(W):
            s = sym(x, y)
            if s in "2QFKB": slabs(F, x, y, H2, PAVE * 1.06)
            elif s == "g": slabs(F, x, y, H2, WARM * 1.02)
            elif (x, y) == (3, 3): slabs(F, x, y, H2, PAVE); rubble(F, x + .5, y + .5, H2, 11, .36, .36, seed=23); drum(F, (x + .46, H2 + .20, y + .42), .25, .55, (84, 35, 0))
            elif s in "1p": slabs(F, x, y, H1, PAVE * (1.03 if 7 <= x <= 9 else .95))
            elif s == "i": slabs(F, x, y, .075, SLATE * 1.12, .34, .02, .25)
            elif s in "wco": slabs(F, x, y, -.13, SLATE * .92, .20, .10, .5)
            elif s == "~" and 1 <= y: pass
            if s == "d": planks_tile(F, x, y)
    for x in range(3, 15):   # apse floor behind the altar
        for z in (-1.6, -.8, 0.0):
            slabs(F, x, z if z < 0 else 0, H2, PAVE * .98, seed=x * 77 + int(z * 10) + 500) if z != -1.6 else slabs(F, x, -1.6, H2 - .003, PAVE * .95, seed=x * 91 + 7)
    # cores that keep light and sight from leaking between the stones
    core = SLATE * .45
    F.block("stone", (9.0, H2 / 2 - .28, 1.18), (12.0, H2 + .30, 5.5), core, bevel=.01)                 # chancel
    F.block("stone", (8.5, H1 / 2 - .30, 6.0), (9.0, H1 + .24, 2.0), core, bevel=.01)                   # terrace
    F.block("stone", (8.5, H1 / 2 - .30, 8.0), (2.96, H1 + .24, 2.0), core, bevel=.01)                  # causeway
    F.block("stone", (15.02, H2 / 2 - .28, 5.0), (1.92, H2 + .30, 6.0), core, bevel=.01)                # gallery


SPOUTS = [(6.5, .62, 7.99), (10.5, .62, 7.99)]        # lion heads in the terrace wall: the spring still runs


def lion(p):
    x = np.abs(p[..., 0]); q = np.stack([x, p[..., 1], p[..., 2]], -1)
    d = ellipsoid(q, (0, 0, .02), (.185, .19, .13))
    a = np.arctan2(p[..., 0], p[..., 1]); r = np.hypot(p[..., 0], p[..., 1])
    mane = np.maximum(r - .235 - .022 * np.cos(a * 13), np.abs(p[..., 2] + .01) - .055)
    d = smin(d, mane, .03)
    d = smin(d, ellipsoid(q, (0, -.045, .13), (.085, .070, .085)), .03)
    d = smin(d, ellipsoid(q, (.055, .075, .115), (.05, .025, .035)), .02)
    d = smax(d, -ellipsoid(q, (.062, .035, .150), (.030, .020, .040)), .01)
    return smax(d, -ellipsoid(q, (0, -.105, .19), (.058, .045, .12)), .015)


def springs(F):
    for x, y, z in SPOUTS:
        F.lathe("stone", (x, y, z - .05), [(0, .30), (.05, .30), (.07, .26)], LIME * 1.05, 18, rot=euler(90, 0, 0), extra=.1)
        s = Forge(); s.sculpt("stone", lion, (-.29, -.29, -.09), (.29, .29, .25), .026, LIME * 1.12, .05)
        for v, n, f, t, e in s.parts[("stone", None)]: F.add("stone", v * 1.12 + np.array([x, y, z + .03]), n, f, t, e, None)


def steps(F, x0, x1, z_top, z_bot, y_top, y_bot, n, base, kerb=True):
    """Broad steps climbing towards -z; the first tread is flush with the upper floor's edge."""
    run, rise = (z_bot - z_top) / n, (y_top - y_bot) / n
    for i in range(n):
        y = y_top - rise * (i + .5) if n > 1 else y_top
        z = z_top + run * i
        x = x0
        while x < x1 - .01:
            w = min(rng.uniform(.62, 1.15), x1 - x)
            if x1 - (x + w) < .3: w = x1 - x
            F.block("stone", (x + w / 2, y - .14, z + run / 2 + .012), (w - .016, .28, run + .05), tone(base, .08), euler(0, 0, rng.uniform(-.5, .5)), bevel=.036, jitter=.006, drop=("y-",), extra=.10)
            x += w
        F.block("stone", ((x0 + x1) / 2, (y + y_bot) / 2 - .34, z + run / 2 + .06), (x1 - x0 - .02, max(.05, y - y_bot + .1), run), SLATE * .45, bevel=.01, drop=("y-",))


def retaining(F):
    # chancel front, both sides of the great stair: blind arcade + frieze + balustrade
    for a, b in ((3.0, 7.0), (10.0, 14.0)):
        masonry_z(F, a, b, -.2, H2 - .10, 5.0, LIME * .92, depth=.30, course=.30, extra=.06)
        masonry_z(F, a, b, H2 - .12, H2 + .02, 5.0, LIME * .9, depth=1.0, course=.3)
        moulding(F, (b, H2 - .16, 5.0), (a, H2 - .16, 5.0), CORNICE, LIME * 1.04, out=(0, 0, 1))
        moulding(F, (b, H1 - .02, 5.0), (a, H1 - .02, 5.0), BASE, LIME * .95, out=(0, 0, 1))
        for x in range(int(a), int(b)):
            for z in (4.0,): slabs(F, x, z, H2 + .01, PAVE)
        balustrade(F, (a + .15, H2 + .04, 4.80), (b - .15, H2 + .04, 4.80), broken=.30 if a < 5 else .15)
    # terrace front (z = 7) beside the causeway and its flanks
    for a, b in ((6.0, 7.0), (10.0, 11.0)):
        masonry_z(F, a, b, -.5, H1, 7.36, LIME * .90, depth=.40, course=.28, extra=.35)
        slabs(F, a, 6.40, H1 + .02, PAVE * .97)
        F.block("stone", ((a + b) / 2, H1 + .19, 7.14), (.86, .36, .34), tone(LIME), bevel=.05)
    masonry_x(F, 5.0, 7.0, -.5, H1 - .02, 4.0, LIME * .90, face=-1, depth=.3, course=.28, extra=.40)
    masonry_x(F, 7.0, 9.0, -.5, H1 - .02, 7.0, LIME * .92, face=-1, depth=.3, course=.28, extra=.40)
    masonry_x(F, 7.0, 9.0, -.5, H1 - .02, 10.0, LIME * .92, face=1, depth=.3, course=.28, extra=.40)
    moulding(F, (7.0, H1 - .17, 9.0), (7.0, H1 - .17, 7.0), [(o * .6, h * .8) for o, h in CORNICE], LIME, out=(-1, 0, 0))
    # chancel west flank above the scaffold water, east flank hidden by the gallery
    masonry_x(F, -1.6, 5.0, -.5, H2 - .05, 3.0, LIME * .86, face=-1, depth=.3, course=.32, extra=.30)
    # parapet blocks "#"
    for (x, z) in ((3, 5), (3, 6), (13, 5), (13, 6)):
        masonry_z(F, x + .04, x + .96, -.4, H1 + .18, z + .98, LIME * .88, depth=.94, course=.32, extra=.25)
        F.block("stone", (x + .5, H1 + .24, z + .5), (1.0, .14, 1.02), tone(LIME * 1.02), bevel=.05)
    for z in (8, 9):
        masonry_x(F, z, z + 1, -.6, .32 + .3 * rng.random(), 0.25, LIME * .82, face=-1, depth=.5, course=.3, extra=.5)
    # gallery: blind arcade on its west face
    holes = [pointed(z, .86, .62, 1.35) for z in (5.72, 7.02)]
    masonry_x(F, 5.0, 8.0, -.5, H2 - .08, 14.02, WARM * .95, keep=lambda z, y, a, b: not any(h[1](z, y) and y > -.2 for h in holes), face=-1, depth=.22, course=.29, extra=.15)
    F.block("stone", (14.40, .6, 6.5), (.3, 2.0, 3.0), SLATE * .55, bevel=.01)
    moulding(F, (14.02, H2 - .20, 8.0), (14.02, H2 - .20, 5.0), CORNICE, WARM * 1.05, out=(-1, 0, 0))
    balustrade(F, (14.10, H2 + .02, 5.15), (14.10, H2 + .02, 7.05), broken=.35)


def balustrade(F, a, b, broken=.2):
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d); d /= L
    n = round(L / .27); gone = np.zeros(n, bool); i = 0
    while i < n:
        if rng.random() < broken * .4:
            gone[i:i + rng.integers(2, 5)] = True; i += 5
        i += 1
    for i in range(n):
        p = a + d * L * (i + .5) / n
        if gone[i]:
            if rng.random() < .5: F.lathe("stone", p, [(0, .075), (.10 + .1 * rng.random(), .06)], tone(LIME * .9), 8)
            continue
        F.lathe("stone", p, [(0, .085), (.05, .085), (.07, .05), (.17, .078), (.25, .045), (.32, .065), (.36, .075)], tone(LIME * 1.02), 8)
        F.block("stone", p + np.array([0, .41, 0]), (.275 if abs(d[0]) > .5 else .20, .10, .20 if abs(d[0]) > .5 else .275), tone(LIME * 1.05), bevel=.025)
    for t in (0, 1):
        p = a + d * L * t
        F.block("stone", p + np.array([0, .29, 0]), (.28, .60, .28), tone(LIME), bevel=.035)
        F.lathe("stone", p + np.array([0, .59, 0]), [(0, .13), (.04, .13), (.08, .07), (.14, .11), (.22, .10), (.28, .02)], tone(LIME * 1.05), 10)


def stairs(F):
    steps(F, 7.0, 10.0, 4.0, 5.0, H2, H1, 5, LIME * 1.03)
    for x in (4.0, 11.0): steps(F, x, x + 2, 7.0, 8.0, H1, 0.02, 5, PAVE * .97)
    steps(F, 14.0, 16.0, 8.0, 10.0, H2, .02, 9, WARM * .98)
    for x in (6.88, 10.12):      # stair cheeks with a plinth for the braziers
        F.block("stone", (x, H1 + .56, 4.58), (.24, 1.16, .92), tone(LIME), bevel=.04)
        F.block("stone", (x, H1 + 1.18, 4.60), (.34, .12, 1.0), tone(LIME * 1.05), bevel=.04)
    # the fallen causeway: a slope of drowned slabs
    r = np.random.default_rng(5)
    for i in range(46):
        x, t = r.uniform(7.05, 9.95), r.random() ** .8
        z = 8.95 + 1.15 * t; y = H1 * (1 - t) + r.uniform(-.10, .02)
        s = r.uniform(.28, .62)
        F.block("stone", (x, y - .06, z), (s, r.uniform(.14, .24), s * r.uniform(.6, 1.0)), tone(PAVE * .96, .1), euler(38 + r.uniform(-16, 14), r.uniform(-40, 40), r.uniform(-16, 16)), bevel=.035, jitter=.015, extra=.25)
    F.block("stone", (8.5, -.02, 9.35), (2.9, .75, .95), SLATE * .42, euler(40, 0, 0), bevel=.02)


# --- columns, arcade, ruins -------------------------------------------------------------------------------------------

def column(F, x, z, y0, height, r=.36, base=LIME, broken=True, chunk=None, lean=(0, 0)):
    chunk = chunk or "col_%d_%d" % (round(x * 2), round(z * 2))
    R = euler(lean[0], 0, lean[1]); at = np.array([x, y0, z])
    F.block("stone", at + np.array([0, .10, 0]), (r * 2.75, .30, r * 2.75), tone(base * .95), R, bevel=.05, extra=.3, chunk=chunk)
    F.lathe("stone", at, [(.24, r * 1.32), (.32, r * 1.36), (.38, r * 1.12), (.44, r * 1.22), (.50, r * 1.02)], tone(base * 1.02), 22, 8, .10, rot=R, extra=.15, chunk=chunk)
    y, n = .50, 0
    seg = 22
    while y < height - .02:
        h = min(rng.uniform(.48, .72), height - y)
        last = y + h >= height - .02
        a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        k = r * (1 + .17 * (np.abs(np.cos(a * 4)) - .5))
        ys = [y + .006, y + .035, y + h - .035, y + h - .006]
        rr = [.965, 1, 1, .965]
        if last and broken:
            cut = np.stack([.30 * noise3(np.stack([np.cos(a) * 1.6 + x, np.sin(a) * 1.6 + z, 0 * a + 5], -1)) + .16 * np.cos(a - 2.2)], 0)[0]
            rows = [np.stack([k * q * np.cos(a), np.full(seg, yy), k * q * np.sin(a)], -1) for yy, q in zip(ys[:2], rr[:2])]
            top = y + h - cut * 1.2
            for q, dy in ((1.0, 0), (.80, .03), (.45, -.04), (.02, .02)):
                rows.append(np.stack([k * q * np.cos(a), top * 1.0 * (q > .4) + (top.mean()) * (q <= .4) + dy + .05 * np.sin(a * 3 + q * 9), k * q * np.sin(a)], -1))
            p = np.stack(rows)
        else:
            p = np.stack([np.stack([k * q * np.cos(a), np.full(seg, yy), k * q * np.sin(a)], -1) for yy, q in zip(ys, rr)])
        F.grid("stone", p @ R.T + at, tone(base * 1.02, .07), .25 if y < 1 else .05, True, chunk, flip=True)
        y += h
    if not broken:
        F.lathe("stone", at + R @ np.array([0, height, 0]), [(0, r * .98), (.05, r * 1.12), (.10, r * 1.0), (.34, r * 1.30), (.44, r * 1.62), (.52, r * 1.66), (.60, r * 1.6)], tone(base * 1.05), 22, 8, .16, rot=R, chunk=chunk)


def drum(F, at, r, L, rot, base=LIME, extra=.3):
    F.lathe("stone", at, [(-L / 2, r * .94), (-L / 2 + .03, r), (L / 2 - .03, r), (L / 2, r * .94)], tone(base), 20, 8, .17, rot=euler(*rot), extra=extra)


def arcade_x(F, x, z0, z1, bays, y0, spring, top, base, ruined, chunk="arcade"):
    """Pointed arcade running along z, seen from the west."""
    W = (z1 - z0) / bays
    cs = [z0 + W * (i + .5) for i in range(bays)]
    arch = [pointed(c, W * .70, spring, 1.45) for c in cs]
    line = lambda z: top + ruined(z)
    keep = lambda z, y, a, b: y < line(z) and not any(h[1](c + (z - c) * .86, y - .10) for h, c in zip(arch, cs)) and y > spring - .1
    masonry_x(F, z0 - W * .15, z1 + W * .15, spring - .1, top + 2.0, x, base, keep, depth=.55, course=.34, face=-1, chunk=chunk)
    m = np.array([[0, 0, -1.0], [0, 1, 0], [1, 0, 0]])
    for h, c in zip(arch, cs):
        voussoirs(F, h[0], 0, base * 1.06, .24, .62, chunk=chunk, xy=lambda p, z: np.array([x + .27, p[1], p[0]]), rot=m, dead=lambda p: p[1] > line(p[0]))
    for i in range(bays + 1):
        z = z0 + W * i
        F.block("stone", (x + .27, y0 + .16, z), (.86, .32, .86), tone(base * .96), bevel=.05, chunk=chunk)
        F.lathe("stone", (x + .27, y0, z), [(.32, .38), (.40, .40), (.46, .31), (.52, .28), (spring - y0 - .55, .27), (spring - y0 - .50, .32), (spring - y0 - .42, .28), (spring - y0 - .14, .42), (spring - y0 - .06, .46), (spring - y0 + .02, .46)],
                tone(base * 1.03, .05), 18, 8, .20, chunk=chunk)


def tomb(F, x, z, rot, seed):
    r = np.random.default_rng(seed); R = euler(0, rot, 0); at = np.array([x, 0, z])
    P = lambda *q: at + R @ np.array(q, float)
    F.block("stone", P(0, .10, 0), (.96, .22, .44), tone(LIME * .82), R, bevel=.04, extra=.45)
    F.block("stone", P(0, .30, 0), (.86, .26, .36), tone(LIME * .90), R, bevel=.03, extra=.25)
    for i in range(4): F.block("stone", P(-.32 + i * .213, .30, .185), (.12, .17, .03), tone(LIME * .99), R, bevel=.012)
    F.block("stone", P(.05, .47, .02), (.92, .09, .42), tone(LIME * 1.02), R @ euler(5, 7, 3), bevel=.03, extra=.12)
    F.sculpt("stone", lambda p: effigy((p - P(.05, .52, .02)) @ (R @ euler(5, 7, 3))), P(0, .60, 0) - .52, P(0, .60, 0) + .52, .04, tone(LIME * 1.06, .03), .05)


def effigy(p):
    d = capsule(p, (-.10, .03, 0), (.36, .02, 0), .10, .07)
    d = smin(d, ellipsoid(p, (-.24, .06, 0), (.075, .065, .06)), .04)
    d = smin(d, capsule(p, (-.12, .10, .05), (0, .12, 0), .03), .03)
    d = np.minimum(d, box(p, (-.26, .0, 0), (.10, .035, .10), .02))
    return np.maximum(d, -p[..., 1] - .02)


def rubble(F, x, z, y, n, spread, size, base=LIME, seed=0, extra=.25):
    r = np.random.default_rng(abs(seed + int(x * 97 + z * 31)))
    for i in range(n):
        a, d = r.uniform(0, 6.28), spread * r.random() ** .6
        s = size * r.uniform(.35, 1.0) * (1.15 - .5 * d / spread)
        F.block("stone", (x + np.cos(a) * d, y + s * .28 * (1.5 - d / spread), z + np.sin(a) * d), (s, s * r.uniform(.5, .8), s * r.uniform(.6, 1)), tone(base * .95, .12),
                euler(r.uniform(-28, 28), r.uniform(0, 180), r.uniform(-28, 28)), bevel=s * .14, jitter=s * .06, extra=extra)


def ruins(F):
    column(F, 3.5, 8.5, -.15, 1.75); column(F, 3.5, 10.5, -.15, .95); column(F, 3.5, 12.5, -.15, 1.35)
    column(F, 13.5, 8.5, -.15, 3.3); column(F, 13.5, 10.5, -.15, 2.3); column(F, 13.5, 12.5, -.15, 1.15)
    for i, (x, z) in enumerate(((5, 1), (11, 1), (5, 3), (11, 3))):     # chancel piers: stumps behind the standing room
        column(F, x + .5, z + .20, H2 - .02, [2.3, 3.1, .95, 1.5][i], .27, LIME * 1.03)
    for x in (5, 11):
        column(F, x + .5, 6.22, H1 - .02, .85 if x == 5 else 1.25, .27, LIME)
        rubble(F, x + .72, 6.55, H1, 5, .3, .20, seed=x)
    for i, (x, z, r) in enumerate(((2.5, 9.22, 8), (5.5, 10.24, -14), (11.5, 10.22, 12))): tomb(F, x, z, r, i)
    # the goddess's fallen wing lies in the west aisle
    M = euler(-82, 24, 0) @ np.diag([1, 1, 1.0])
    statue.wing(F, "stone", -1, 1.0, "fallen_wing", M, .92, (3.0, .36, 15.4))
    drum(F, (1.35, .18, 12.0), .40, .9, (90, 34, 8)); drum(F, (5.0, .10, 14.8), .36, .8, (90, -20, 0)); drum(F, (12.6, .16, 14.0), .38, 1.1, (86, 62, 0))
    drum(F, (1.0, .2, 10.3), .36, .7, (70, 10, 0))
    for (x, z, n, s, k) in ((6.45, 9.3, 7, .5, .34), (10.6, 9.2, 8, .5, .36), (13.0, 7.45, 6, .4, .30), (3.7, 7.5, 6, .4, .28), (.7, 7.4, 8, .6, .4), (12.9, 11.6, 7, .6, .3), (4.2, 13.3, 6, .6, .34)):
        rubble(F, x, z, -.12, n, s, k, seed=int(x * 9))
    rubble(F, 2.3, .4, H2 - .2, 26, 1.5, .62, seed=3, extra=.15); rubble(F, .9, 1.2, .4, 22, 1.5, .75, seed=8); rubble(F, 13.6, .1, H2, 7, .45, .25, seed=4)
    rubble(F, 3.35, 1.35, H2, 5, .3, .22, seed=14)
    # stub of the west transept wall (low, so that it never hides the board)
    masonry_x(F, 1.6, 8.0, -.6, 1.7, .72, LIME * .86, keep=lambda z, y, a, b: y < .55 + .9 * np.clip((3.6 - z) / 2, 0, 1) + .4 * noise3(np.array([z * 1.7, 1, 1])), face=-1, depth=.6, course=.32, extra=.35)
    arcade_x(F, 16.25, 1.2, 13.2, 5, -.4, 3.7, 5.6, WARM * 1.02, lambda z: 1.3 * noise3(np.array([z * .8, 4, 4])) - np.clip((z - 8.5) * .85, 0, 9))
    for z in np.arange(1.7, 8, 1.0):       # wall under the arcade, behind the gallery
        slabs(F, 16.0, z - .7, H2 + .03, WARM * .9)
    masonry_x(F, -1.6, 10.4, -.5, H2 + .03, 16.1, WARM * .9, face=-1, depth=.7, course=.33, extra=.12)
    # outer ruins that carry the eye away from the board
    far = Forge()
    r = np.random.default_rng(12)
    for (x, z, h) in ((20.5, 3, 5.6), (20.5, 7, 4.2), (20.8, 11, 2.2), (24.5, 1, 6.5), (24.8, 5.5, 3.4), (28, -2, 7.4), (28.5, 4, 5.0), (-3.2, 6.0, 1.6), (-3.4, 10.2, 1.1), (-6.5, 3.5, 2.6),
                      (-6.8, 8.5, 1.3), (-2.8, 15.5, .9), (18.6, 14.8, 1.4), (15.5, 17.3, .9), (22, 15.5, 2.6), (4.3, 18.6, .55), (-5, 13.0, 1.0), (9.8, 19.8, .5), (19.8, 19.5, 1.1)):
        column(F, x, z, -.4, h, .42, LIME * .92, chunk="far_%d" % (x // 9), lean=(r.uniform(-5, 5), r.uniform(-5, 5)))
        rubble(F, x + r.uniform(-.8, .8), z + r.uniform(.3, .9), -.15, 6, .8, .5, seed=int(x * 3 + 50))
    for (x, z) in ((20.77, 3), ):
        pts, _, _ = pointed(5, 2.8, 5.4, 1.45)
        voussoirs(F, pts, 0, LIME, .34, .5, chunk="far_2", xy=lambda p, q: np.array([20.5, p[1], p[0]]), rot=np.array([[0, 0, -1.0], [0, 1, 0], [1, 0, 0]]), dead=lambda p: p[0] > 5.6)


# --- timber ------------------------------------------------------------------------------------------------------------

def planks_tile(F, x, z):
    n = 4; r = np.random.default_rng(x * 57 + z * 131)
    along_x = z <= 13 and not (z == 14)
    for i in range(n):
        c = (i + .5) / n; t = np.clip(OLDWOOD * r.uniform(.78, 1.16) * (1 + r.uniform(-.04, .04, 3)), 0, 1)
        o = r.uniform(-.05, .05)
        p = (x + .5 + o, .105 + r.uniform(-.012, .012), z + c)
        F.block("wood", p, (1.02 + r.uniform(0, .10), .055, 1 / n - .025), t, euler(r.uniform(-1, 1), r.uniform(-1.4, 1.4), r.uniform(-1, 1)), bevel=.014, jitter=.006, drop=("y-",))


def post(F, x, z, y0, y1, r=.075, tint=OLDWOOD, cap=True, chunk=None):
    F.tube("wood", [(x + rng.uniform(-.02, .02), y, z + rng.uniform(-.02, .02)) for y in np.linspace(y0, y1, 4)], [r * 1.05, r, r * .97, r * .94], tone(tint, .1), 7, chunk=chunk)
    if cap: F.block("wood", (x, y1 + .02, z), (r * 2.3, .05, r * 2.3), tone(tint * .9), euler(0, rng.uniform(0, 40), 0), bevel=.012, chunk=chunk)


def rope(F, a, b, sag=.12, r=.018, chunk=None):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 9)[:, None]
    F.tube("wood", a + (b - a) * t - np.array([0, 1, 0]) * (sag * 4 * t * (1 - t)), r, np.array([.72, .62, .45]), 5, chunk=chunk)


def beam(F, a, b, w, h, tint, chunk=None):
    a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); L = np.linalg.norm(b - a)
    s = unit(np.cross(d, [0, 1, 0])) if abs(d[1]) < .95 else np.array([1.0, 0, 0]); u = np.cross(s, d)
    F.block("wood", (a + b) / 2, (L, h, w), tint, np.stack([d, u, s], 1), bevel=.012, chunk=chunk)


def pier(F):
    edge = {(6, 12): "nw", (6, 13): "sw", (10, 12): "ne", (10, 13): "se"}
    P = [(5.98, 12.05), (5.98, 13.0), (5.98, 13.95), (7.02, 14.05), (7.02, 15.0), (9.98, 14.05), (9.98, 15.0), (11.02, 12.05), (11.02, 13.0), (11.02, 13.95)]
    for x, z in P: post(F, x, z, -.9, .50 if (x, z) != (9.98, 15.0) else .62)
    for a, b in ((0, 1), (1, 2), (3, 4), (7, 8), (8, 9), (5, 6)): rope(F, (P[a][0], .46, P[a][1]), (P[b][0], .46, P[b][1]))
    for z in (12.1, 13.0, 13.9, 14.9):
        w = (6, 11) if z < 14 else (7, 10)
        beam(F, (w[0] - .06, .04, z), (w[1] + .06, .04, z), .11, .10, tone(WOOD * .72))
    for (x0, x1, z) in ((6, 11, 14.0), (7, 10, 15.0)):
        beam(F, (x0, .04, z), (x1, .04, z), .09, .12, tone(WOOD * .7))
    boat(F, (4.75, -.06, 14.15), 14, 2.3); boat(F, (12.0, -.06, 13.35), -32, 2.0)
    # imperial scaffold in the west aisle
    c = "scaffold"
    for x in (1.0, 2.0, 3.0):
        for z in (2.05, 3.5, 4.95):
            if x == 3.0 and z < 3: continue
            post(F, x + (.06 if x == 1 else -.06), z, -.5, H2 - .06, .07, WOOD, False, c)
    for z in range(2, 5):
        for i in range(8):
            if z == 2 and i > 3: break
            F.block("wood", (1.0 + (i + .5) * .25, H2 - .035 + rng.uniform(-.01, .01), z + .5), (.225, .06, 1.0 + rng.uniform(0, .12)), tone(WOOD * 1.12, .16), euler(0, rng.uniform(-1.5, 1.5), 0), bevel=.014, jitter=.006, chunk=c)
    for (a, b) in (((1.03, .05, 4.97), (2.95, 1.45, 4.97)), ((2.95, .05, 4.97), (1.03, 1.45, 4.97)), ((1.02, .1, 2.1), (1.02, 1.4, 4.9)), ((1.02, 1.4, 2.1), (1.02, .1, 4.9))):
        beam(F, a, b, .055, .09, tone(WOOD * .92), c)
    for z in (2.0, 3.5, 4.97): beam(F, (.85, H2 - .12, z), (3.02, H2 - .12, z), .09, .11, tone(WOOD * .8), c)
    for x, z in ((1.04, 2.1), (1.04, 3.5), (1.04, 4.9)): post(F, x, z, H2 - .05, H2 + .62, .05, WOOD, True, c)
    rope(F, (1.04, H2 + .55, 2.1), (1.04, H2 + .55, 3.5), .08, .018, c); rope(F, (1.04, H2 + .55, 3.5), (1.04, H2 + .55, 4.9), .08, .018, c)
    # ladder (tile 1,5)
    for x in (1.27, 1.73): beam(F, (x, -.15, 5.46), (x, H2 + .34, 5.02), .055, .075, tone(WOOD * 1.1), c)
    for i in range(9):
        t = (i + .6) / 9.4; y = -.15 + (H2 + .49) * t; z = 5.46 - .44 * t
        beam(F, (1.22, y, z + .02), (1.78, y, z + .02), .045, .045, tone(WOOD * 1.25), c)


def boat(F, at, rot, L):
    R = euler(2, rot, -3); at = np.asarray(at, float)
    t = np.linspace(-1, 1, 13); a = np.linspace(-1, 1, 9)
    w = .40 * (1 - np.abs(t) ** 2.6) + .015; sheer = .16 * t ** 2
    T, A = np.meshgrid(t, a, indexing="ij")
    Wd = w[:, None]; S = sheer[:, None]
    P = np.stack([Wd * np.sin(A * 1.45), .30 - .36 * np.cos(A * 1.45) * (1 - .35 * T ** 4) + S, T * L / 2], -1)
    band = (np.floor((A + 1) * 4.5) % 2)[..., None]
    col = WOOD * (.95 - .18 * band)
    F.grid("wood", P @ R.T + at, col, chunk="boats"); F.grid("wood", (P * np.array([.93, 1, .97]) + np.array([0, .02, 0])) @ R.T + at, col * .8, chunk="boats", flip=True)
    for s in (0, -1): F.tube("wood", P[:, s] @ R.T + at, .032, WOOD * 1.25, 6, chunk="boats")
    for z in (-.42, .1, .58): F.block("wood", at + R @ np.array([0, .20, z]), (.62, .035, .17), tone(WOOD * 1.15), R, bevel=.01, chunk="boats")
    F.tube("wood", np.array([(-.2, .26, -.7), (.30, .36, .75)]) @ R.T + at, .02, WOOD * 1.3, 5, chunk="boats")
    F.block("wood", at + R @ np.array([.33, .37, .88]), (.13, .02, .34), WOOD * 1.3, R @ euler(-8, 18, 0), bevel=.008, chunk="boats")


def altar(F):
    # stepped plinth of the goddess, altar table and candles behind the enemy commander
    cx, cz = 8.5, -.15
    for w, h, y in ((3.3, .22, H2), (2.75, .22, H2 + .22), (2.35, .50, H2 + .44)):
        F.block("stone", (cx, y + h / 2, cz), (w, h, w * .72), tone(LIME * 1.02, .03), bevel=.05, chunk="goddess")
    for i in range(6): F.block("gold", (cx - 1.0 + i * .4, H2 + .70, cz + .855), (.20, .24, .03), (.80, .60, .27), bevel=.03, chunk="goddess")
    statue.goddess(F, (cx, H2 + .94, cz), 1.02)
    for s in (-1, 1):
        for i, h in enumerate((.42, .60, .34, .50)):
            x, z = cx + s * (1.75 + .17 * i), .42 - .20 * (i % 2)
            F.lathe("wax", (x, H2, z), [(0, .05), (h, .045), (h + .01, .02)], (.93, .86, .70), 8)
            CANDLES.append((x, H2 + h + .06, z))


CANDLES = []
CARDS = []       # (kind, x, y, z, nx, nz, size, cell): 0 billboard, 1 on a wall, 2 floating flat


def card(kind, x, y, z, size, cell, n=(0, 1)):
    CARDS.append((kind, x, y, z, n[0], n[1], size, cell))


def sunken(F):
    """The drowned floor beyond the board: a dark bed with tilted slabs catching the light at different depths."""
    g = np.linspace(-14, 34, 25); h = np.linspace(-9, 30, 21); X, Z = np.meshgrid(g, h)
    F.grid("stone", np.stack([X, np.full_like(X, -1.35) + .18 * noise3(np.stack([X * .4, 0 * X, Z * .4], -1)), Z], -1), SLATE * .75, .6, chunk="bed", flip=True)
    r = np.random.default_rng(31)
    for i in range(230):
        x, z = r.uniform(-7, 27), r.uniform(-4, 20)
        if 0.6 < x < 16 and -1 < z < 11.0: continue
        d = max(0, max(-x, x - 17, z - 15)); s = r.uniform(.5, 1.25)
        y = -r.uniform(.14, .5) - min(.8, d * .10 * r.uniform(.5, 1.6))
        if sym(int(np.floor(x)), int(np.floor(z))) in "d": continue
        F.block("stone", (x, y - .1, z), (s, .2, s * r.uniform(.6, 1)), tone(SLATE * 1.05, .12), euler(r.uniform(-9, 9), r.uniform(-14, 14), r.uniform(-9, 9)), bevel=.04, jitter=.02, extra=.7, chunk="bed")


def tree(F, at, seed=5):
    """An old white-blossom tree has taken root where the wall fell; its petals drift over the whole field."""
    r = np.random.default_rng(seed); at = np.asarray(at, float); tips = []
    def limb(p, d, L, rad, lv):
        n = 6; pts = [p]
        for i in range(n):
            d = unit(d + r.normal(0, .16, 3) + np.array([0, .05 if lv < 2 else -.03, 0])); pts.append(pts[-1] + d * L / n)
        F.tube("wood", pts, np.linspace(rad, rad * .55, n + 1), tone(np.array([.40, .33, .31]), .08), max(4, 8 - lv), .3, "tree")
        if lv >= 2: tips.extend(pts[2:])
        if lv < 3:
            for k in range((3, 3, 3)[lv]):
                b = pts[-1 - (k % 2)]; a = r.uniform(0, 6.28); s = unit(d + np.array([np.cos(a), r.uniform(-.1, .35), np.sin(a)]) * r.uniform(.6, 1.05))
                limb(b, s, L * r.uniform(.58, .80), rad * .55, lv + 1)
    limb(at, np.array([.10, 1, .10]), 1.75, .20, 0)
    for k in range(5):
        a = r.uniform(0, 6.28); d = np.array([np.cos(a), -.25, np.sin(a)])
        F.tube("wood", [at + np.array([0, .25, 0]), at + d * .35, at + d * .8], [.13, .09, .03], np.array([.38, .32, .29]), 6, .4, "tree")
    for p in tips:
        for _ in range(2):
            q = p + r.normal(0, .20, 3); card(0, q[0], q[1], q[2], r.uniform(.62, 1.05), 2)


def greenery():
    r = np.random.default_rng(77)
    # ivy on the great wall, thick at the ruined edge, and on the arcade
    for i in range(210):
        x = r.uniform(-5, 21); top = skyline(x)
        y = top - abs(r.normal(0, .5)) - .1 if r.random() < .62 else r.uniform(2.6, max(2.8, top))
        if np.hypot(x - ROSE[0], y - ROSE[1]) < ROSE[2] + .55 or any(abs(x - l) < w * .75 and SILL - .6 < y < SPRING + 1.6 for l, w in LANCETS): continue
        card(1, x, y, FACADE_Z + r.uniform(.03, .10), r.uniform(.8, 1.35), 3, (0, 1))
    for i in range(70):
        z = r.uniform(1, 11); y = 5.6 + 1.3 * noise3(np.array([z * .8, 4, 4])) - np.clip((z - 8.5) * .85, 0, 9) - abs(r.normal(0, .25))
        card(1, 15.94, y, z, r.uniform(.7, 1.2), 3, (-1, 0))
    for x0, x1, z, y in ((3.1, 6.9, 5.04, H2 - .14), (10.1, 13.9, 5.04, H2 - .14)):
        for x in np.arange(x0, x1, .30):
            if r.random() < .42: card(1, x, y, z + r.uniform(.02, .05), r.uniform(.45, .85), 3, (0, 1))
    for z in np.arange(5.1, 7.9, .34):
        if r.random() < .55: card(1, 13.98, H2 - .16, z, r.uniform(.5, .9), 3, (-1, 0))
        if z < 6.9 and r.random() < .5: card(1, 3.96, H1 - .02, z, r.uniform(.35, .6), 3, (-1, 0))
    for (x, z, y, k) in ((3.5, 8.5, 1.72, 4), (3.5, 10.5, .95, 3), (3.5, 12.5, 1.3, 4), (13.5, 8.5, 3.2, 5), (13.5, 10.5, 2.2, 4), (13.5, 12.5, 1.1, 3), (5.5, 1.2, 4.0, 3), (11.5, 1.2, 4.75, 4), (11.5, 3.2, 3.15, 2)):
        for _ in range(k):
            a = r.uniform(1.6, 4.4); card(0, x + np.cos(a) * .36, y - .32 + r.uniform(-.2, .05), z + np.sin(a) * -.36, r.uniform(.55, .85), 3)
        card(0, x + r.uniform(-.1, .1), y + .1, z, r.uniform(.45, .7), int(r.integers(0, 2)))
    # bushes and ferns on rubble
    for (x, z, y, n, s) in ((2.3, .5, H2 + .2, 7, .8), (.9, 1.3, .8, 9, 1.0), (13.7, .15, H2, 3, .6), (6.5, 9.3, .0, 3, .5), (10.7, 9.3, .0, 3, .5), (.75, 6.4, .9, 6, .7), (.8, 3.6, 1.2, 5, .8), (16.6, 9.5, 1.6, 6, .8), (15.6, .4, H2, 4, .7),
                            (20.5, 3.6, .1, 5, 1.), (20.4, 7.6, .1, 5, 1.), (-3.1, 6.6, .1, 5, .9), (-3.3, 10.8, .1, 4, .9), (18.5, 15.4, .1, 4, .8), (22, 16, .1, 4, 1.), (-6.6, 4.1, .1, 5, 1.1), (24.5, 1.7, .1, 5, 1.1)):
        for _ in range(n): card(0, x + r.normal(0, .5) * s, y + .22 * s + r.uniform(-.05, .1), z + r.normal(0, .35) * s, s * r.uniform(.55, 1.05), int(r.choice([0, 1, 5, 5])))
    # reeds along the shallows, lilies on the deep water
    for (x, z, n) in ((.6, 10.0, 9), (1.4, 12.9, 8), (4.0, 13.6, 7), (14.6, 12.6, 9), (12.8, 14.1, 6), (15.7, 11.0, 8), (.5, 7.8, 6), (17.6, 12.2, 8), (-1.8, 12.4, 9), (5.2, 16.4, 7), (13.2, 17.0, 7), (19.5, 10.2, 8), (-2.4, 8.2, 7)):
        for _ in range(n): card(0, x + r.normal(0, .42), .36 + r.uniform(-.1, .12), z + r.normal(0, .3), r.uniform(.8, 1.15), 4)
    for (x, z, n) in ((1.0, 13.7, 5), (3.2, 14.4, 5), (13.9, 13.8, 6), (15.6, 13.1, 5), (5.4, 11.4, 2), (11.9, 11.6, 2), (.4, 11.2, 4), (8.7, 16.6, 6), (-1.5, 14.2, 6), (17.8, 9.6, 5), (18.8, 13.0, 6), (12.0, 16.0, 5), (4.6, 8.7, 2)):
        for _ in range(n):
            a, b = x + r.normal(0, .55), z + r.normal(0, .45)
            card(2, a, .018 + r.uniform(0, .01), b, r.uniform(.6, 1.05), 6, (np.cos(a * 9), np.sin(a * 9)))
            if r.random() < .38: card(0, a + .08, .13, b, .42, 7)
    for i in range(40):     # petals gathered in corners read as white drifts
        pass


# GLB stem, position (feet), yaw, uniform scale
PROPS = [
    ("prop_enemy_war_banner_01", (3.50, H1 + .19, 6.55), 20, 1.75), ("prop_enemy_war_banner_01", (13.52, H1 + .19, 5.60), -12, 1.75),
    ("prop_enemy_war_banner_01", (3.55, H2, .35), 8, 2.1), ("prop_enemy_war_banner_01", (13.35, H2, .62), -14, 2.1),
    ("prop_iron_brazier_01", (6.88, H1 + 1.24, 4.60), 20, .56), ("prop_iron_brazier_01", (10.12, H1 + 1.24, 4.60), 65, .56),
    ("prop_iron_brazier_01", (4.55, H2, .95), 0, .74), ("prop_iron_brazier_01", (12.55, H2, .75), 30, .74), ("prop_iron_brazier_01", (15.55, H2, 2.55), 10, .62), ("prop_iron_brazier_01", (16.42, H2 + .03, 9.55), 40, .72),
    ("prop_treasure_chest_01_hd", (14.5, H2, .72), -20, .72),
    ("prop_wooden_barricade_01", (2.5, H2, 2.42), 4, 1.0),
    ("prop_crate_sack_stack_01", (15.42, H2, 3.45), 14, .74), ("prop_weapon_rack_01", (15.60, H2, 4.62), -78, .85), ("prop_barrel_cluster_01", (15.45, H2, 7.35), 40, .66),
    ("prop_crate_sack_stack_01", (10.84, .11, 13.14), 30, .40), ("prop_barrel_cluster_01", (6.16, .11, 13.10), -20, .40),
    ("prop_wooden_hoist_01", (1.0, H2 - .02, 2.45), 62, 1.15),
    ("prop_battle_debris_shields_01", (5.35, H1, 5.42), 25, .6), ("prop_battle_debris_shields_01", (12.4, .04, 9.05), -40, .62), ("prop_battle_debris_shields_01", (3.55, H2, 3.35), 100, .5),
    ("prop_mossy_boulder_01", (.3, -.25, 9.2), 0, 1.3), ("prop_mossy_boulder_01", (16.3, -.3, 13.9), 130, 1.5), ("prop_mossy_boulder_01", (-.6, -.2, 5.5), 60, 1.7),
    ("prop_frame_dead_branch_01", (14.9, -.1, 14.6), 25, 1.5),
]


def build():
    CANDLES.clear(); CARDS.clear()
    F = Forge()
    north_wall(F); floors(F); retaining(F); stairs(F); ruins(F); pier(F); altar(F); springs(F); sunken(F); tree(F, (.55, .55, .55)); greenery()
    return F


if __name__ == "__main__":
    import time
    t = time.time(); F = build(); m = F.merged()
    print("built in %.1fs, triangles %d, cards %d" % (time.time() - t, sum(len(p[2]) for p in m.values()), len(CARDS)))
