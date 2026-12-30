"""鐘橋と鐘楼・麦畑の町: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Only the sides the fixed camera can see are worked out (it looks north-north-east): south, west and top. Everything on the board stands on
tiles nobody can enter, on the borders between tiles, or above the heads."""
import numpy as np
from goods import *
from board import *
import land
from land import ST, WATER

L1, L2 = 1 * E, 2 * E
FIRES, LAMPS, STANDS = [], [], {}
# what stands in the river, for foam and wakes: discs (x, z, radius) and walls (x, z, x, z)
POSTS = [(x, z, x, 10.17) for x in (8.15, 8.75, 11.40, 12.60, 15.25, 15.85) for z in (7.83,)] + [(8.45, 10.4, .26), (12.0, 10.65, .42), (15.55, 10.4, .26), (15.0, -6.6, 15.0, 7.83), (14.05, 3.55, .09), (14.05, 5.45, .09), (19.0, 10.0, 19.0, 21.0), (-3.0, 10.0, 5.0, 10.0), (9.42, 12.42, .40), (13.2, -3.2, .40)]
ZS, ZN = 10.17, 7.83                          # the faces of the bridge
# FIRES  position, energy, reach, size: baked into the warm channel       LAMPS  position, strength, size: the glow one sees
# STANDS tile -> where the feet go inside it, when something shares the tile


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True, room=""):
    """room: name of the locked room it burns in; its glow stays dark until the door opens."""
    FIRES.append((np.asarray(p, float), e, reach, size))
    if halo: LAMPS.append((np.asarray(p, float), e, size, room))


def posts(x, z):
    """Metres to the nearest thing that stands in the river."""
    d = np.full(np.shape(x), 9.0)
    for p in POSTS: d = np.minimum(d, np.hypot(x - p[0], z - p[1]) - p[2]) if len(p) == 3 else np.minimum(d, land.near([p[:2], p[2:]], x, z))
    return np.maximum(d, 0)


def lamps(ps, *a, **k): [lamp(p, *a, **k) for p in ps]
def gy(x, z): return float(land.surface(x, z))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))
def on_ground(p): return gy(p[0], p[2])


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
def soil_sheet(M, xs, zs, f, g, skip=None, sink=None, e=None):
    """A piece of the height field. COLOR = tint of the grass, mask = how much a field lies there; the shader does the rest."""
    X, Z = np.meshgrid(xs, zs); Y = f(X, Z) - (0 if sink is None else sink(X, Z)); N = land.normal(f, X, Z, e or max(.09, (xs[1] - xs[0]) * .6)); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2
    if skip is not None: a = a[~skip(mx, mz)]
    turn = np.abs(Y.ravel()[a] - Y.ravel()[a + c + 1]) > np.abs(Y.ravel()[a + 1] - Y.ravel()[a + c]); p, q = a[~turn], a[turn]; F = np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)]); used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]; x, z = P[:, 0], P[:, 2]
    v = fbm(flat(x, z, .10), 3, 32)[:, None]; T = land.TURF * (.86 + .28 * v) * (1 + (fbm(flat(x, z, .045), 2, 35)[:, None] - .5) * [.40, .05, -.30]); C = land.crop(x, z); s = land.shore(x, z); wood_ = fbm(flat(x, z, .021), 3, 88)[:, None]; T = T * (1 - .25 * ST(wood_, .56, .66))
    for i, (kind, poly, deg) in enumerate(land.FIELDS):
        on = C == i + 1
        if on.any(): k = np.clip(land.rim(poly, x[on], z[on]) / .8, 0, 1)[:, None]; col = dict(wheat=rgb("#cda24a"), stubble=rgb("#cbb173"), green=rgb("#6f9444"))[kind] * (.93 + .14 * fbm(flat(x[on], z[on], .3), 2, i)[:, None]); T[on] = T[on] * (1 - k) + col * k
    way_ = land.way(x, z)[:, None]; T = T * (1 - way_ * .85) + rgb("#b39c74") * way_ * .85; T = np.where((s < .15)[:, None], rgb("#8d8468"), T); M.add("soil", P, N.reshape(-1, 3)[used], P[:, [0, 2]] * 0, inv.reshape(-1, 3), np.clip(T, 0, 1), np.where(C > 0, 1.0, 0.0), g, raw=True, shadow=False)


def ground(M):
    """Everything that is grass, earth, gravel or river bed."""
    built = lambda x, z: (x > 15) & (x < 24) & (z > -1.2) & (z < 10) & ~((x < 19) & (z < 3)) | (x > 5) & (x < 19) & (z > ZN) & (z < ZS) & ((x < 6.2) | (x > 17.8)) | (x > 19) & (x < 24) & (z > 10) & (z < 11.98) | (x > 2.08) & (x < 4.92) & (z > 1.08) & (z < 3.92) | (x > 1) & (x < 5) & (z > 4) & (z < 6) & ~((x > 4) & (z > 5)) & ~((x > 1) & (x < 2) & (z > 5)) | (x > 3) & (x < 5) & (z > 6) & (z < 7)
    xs = grid((-7, -1, .3), (-1, 25, .16), (25, 32, .3), (5, 5, 1), (7, 7, 1), (15, 15, 1), (15.04, 15.04, 1), (19, 19, 1), (19.04, 19.04, 1), (3, 5, 1), (24, 24, 1), (6.96, 7.04, .08)); zs = grid((-8, -1, .3), (-1, 19.2, .16), (19.2, 23.2, .3), (7, 7, 1), (6.96, 6.96, 1), (10, 10, 1), (9.96, 9.96, 1), (7.83, 7.83, 1), (10.17, 10.17, 1), (4, 6, 1)); soil_sheet(M, xs, zs, land.wild, "field", built)
    inner = lambda x, z: (x > -6.4) & (x < 31.4) & (z > -7.4) & (z < 22.6); soil_sheet(M, grid((-48, -16, 1.0), (-16, 42, .55), (42, 82, 1.0)), grid((-64, -16, 1.0), (-16, 34, .55), (34, 48, 1.0)), land.wild, "field", inner, lambda x, z: .05 * ((x > -7) & (x < 32) & (z > -8) & (z < 23.2)))
    soil_sheet(M, np.arange(-190, 230, 3.0), np.arange(-260, 80, 3.0), land.wild, "fieldfar", lambda x, z: (x > -45) & (x < 79) & (z > -61) & (z < 45), lambda x, z: .10 + 0 * x); soil_sheet(M, np.arange(-620, 760, 15.0), np.arange(-820, 90, 15.0), land.wild, "fieldfar", lambda x, z: (x > -180) & (x < 220) & (z > -250), lambda x, z: .6 + 0 * x)


def crops(M):
    """Fields beyond the reach of the single stalks: blocks as high as the wheat, a nap of ears on top."""
    for i, (kind, poly, deg) in enumerate(land.FIELDS):
        if kind != "wheat" or i < 2: continue
        P = np.asarray(poly, float); lo, hi = P.min(0), P.max(0); d = np.hypot(*(P.mean(0) - [12, 8])); s = .5 if d < 30 else 1.0 if d < 60 else 2.4; g = "town" if d < 60 else "far"; x, z = np.arange(lo[0] - s, hi[0] + 2 * s, s), np.arange(lo[1] - s, hi[1] + 2 * s, s); X, Z = np.meshgrid(x, z); r = np.random.default_rng(i); jx, jz = X + r.uniform(-.2, .2, X.shape) * s, Z + r.uniform(-.2, .2, X.shape) * s; a_ = np.radians(deg); u = jx * np.cos(a_) + jz * np.sin(a_); H_ = (.74 if i == 2 else .92) + .10 * (fbm(flat(jx, jz, .9), 2, i) - .5) + .05 * np.sin(u * 2 * np.pi / 3.1) + r.normal(0, .03, X.shape); Y0 = land.wild(jx, jz); Y = Y0 + H_; on = (land.rim(poly, jx, jz) > .1) & (land.shore(jx, jz) > 1.4) & (land.way(jx, jz) < .4); cell_ = on[:-1, :-1] & on[1:, 1:] & on[1:, :-1] & on[:-1, 1:]; c = len(x); j = np.argwhere(cell_)
        if not len(j): continue
        q = j[:, 0] * c + j[:, 1]; V = np.stack([jx, Y, jz], -1).reshape(-1, 3); gx_, gz_ = np.gradient(Y, axis=1) / s, np.gradient(Y, axis=0) / s; N = unit(np.stack([-gx_, 1 + 0 * gx_, -gz_], -1)).reshape(-1, 3); T = rgb("#d9b24c") * (.84 + .30 * fbm(flat(V[:, 0], V[:, 2], .22), 2, i + 9))[:, None]; uv = np.stack([V[:, 0] * np.cos(a_) + V[:, 2] * np.sin(a_), -V[:, 0] * np.sin(a_) + V[:, 2] * np.cos(a_)], 1); block_(M, "ears", V, N, uv, np.concatenate([np.stack([q, q + 1, q + c + 1], 1), np.stack([q, q + c + 1, q + c], 1)]), np.clip(T, 0, 1), g)
        A, B = [], []
        for (dz, dx), (p0, p1) in (((1, 0), ((1, 0), (1, 1))), ((0, -1), ((0, 0), (1, 0)))):                  # sides: south and west
            nb = np.zeros_like(cell_); nb[tuple(slice(None, -1) if k > 0 else slice(1, None) if k < 0 else slice(None) for k in (dz, dx))] = cell_[tuple(slice(1, None) if k > 0 else slice(None, -1) if k < 0 else slice(None) for k in (dz, dx))]; e = np.argwhere(cell_ & ~nb); A.append((e[:, 0] + p0[0]) * c + e[:, 1] + p0[1]); B.append((e[:, 0] + p1[0]) * c + e[:, 1] + p1[1])
        A, B = np.concatenate(A), np.concatenate(B); G = np.stack([jx, Y0 - .1, jz], -1).reshape(-1, 3); quads(M, "stalk", np.stack([G[A], G[B], V[B] + UP * .02, V[A] + UP * .02], 1), np.repeat(unit(np.cross(V[B] - V[A], UP))[:, None], 4, 1), np.stack([np.stack([0 * A, 0 * A], 1), np.stack([0 * A + s, 0 * A], 1), np.stack([0 * A + s, 0 * A + .95], 1), np.stack([0 * A, 0 * A + .95], 1)], 1), rgb("#c79c44"), 0.0, g, exact=True, shadow=False)


def block_(M, kind, V, N, uv, F, T, g): used, inv = np.unique(F, return_inverse=True); q = uv[used]; q = q - q.min(0); M.add(kind, V[used], N[used], np.stack([q[:, 0] % 59, q[:, 1]], 1) if np.ptp(q[:, 0]) > 59 else q, inv.reshape(-1, 3), T[used], 0.0, g, shadow=False)


# --- walls of the terraces, stairs, paving ------------------------------------------------------------------------------------------------------------
def slab_top(M, x0, x1, z0, z1, y, out=.05, seed=0, h=.10, base=PALE):
    """Cap stones on a wall, along its longer side."""
    r = np.random.default_rng(seed + 60); along = x1 - x0 > z1 - z0; L = max(x1 - x0, z1 - z0); n = max(1, int(round(L / .62))); e = np.linspace(0, L, n + 1); e[1:-1] += r.uniform(-.08, .08, n - 1)
    for a, b in zip(e[:-1], e[1:]): c, s = ((x0 + (a + b) / 2, (z0 + z1) / 2), (b - a - .008, z1 - z0 + 2 * out)) if along else (((x0 + x1) / 2, z0 + (a + b) / 2), (x1 - x0 + 2 * out, b - a - .008)); M.box("trim", (c[0], y - h / 2, c[1]), (s[0], h, s[1]), tone(base, .06, .012), bevel=.018, jit=.004, chip=.15)


def terraces(M):
    up = south(0, L1, 7.0); [wall(M, up, a, b, 0, L1 - .08, course=.235, brick=.42, seed=s, spread=.16, bulge=.04) or coping(M, up, a, b, L1 + .025, s) for a, b, s in ((-2.6, 3.0, 1), (5.0, 7.02, 2))]; M.solid(-2.6, L1, 6.5, 3, L2, 6.98); M.solid(5, L1, 6.5, 7, L2, 6.98)
    stairs(M, 3, 5, 6, 7, L1, L2, seed=1)
    for x in (2.89, 5.11): M.box("trim", (x, L1 + .53, 6.52), (.22, 1.10, 1.02), tone(PALE, .04), bevel=.022, jit=.005); M.box("trim", (x, L1 + .60, 7.05), (.30, 1.24, .28), tone(PALE, .04), bevel=.03); M.lathe("trim", (x, L1 + 1.22, 7.05), [(0, .10), (.04, .15), (.14, .165), (.24, .13), (.30, .04)], tone(PALE, .04), 11)
    lo = south(0, 0, 10.0); [wall(M, lo, a, b, -.14, L1 - .08, course=.235, brick=.44, seed=s, spread=.16, bulge=.04) or coping(M, lo, a, b, L1 + .025, s, back=.24) for a, b, s in ((-3.0, 2.0, 4), (4.0, 5.02, 5))]; M.solid(-3, -.2, 9.4, 2, L1, 9.98); M.solid(4, -.2, 9.4, 5, L1, 9.98)
    stairs(M, 2, 4, 10, 11, 0, L1, seed=2)
    for x in (1.89, 4.11): M.box("trim", (x, .50, 10.46), (.22, 1.06, .96), tone(PALE, .04), bevel=.022, jit=.005); M.box("trim", (x, .28, 10.98), (.26, .62, .26), tone(PALE, .04), bevel=.03)
    # the quay of the town, green with weed where the river rises
    q = west(15.0, 0, -6.6); wall(M, q, 0, 14.52, -1.35, L1 - .10, course=.27, brick=.52, seed=12, spread=.13, bulge=.03, base=STONE * [.96, .97, .95]); [ledge(M, q, a, b, L1 - .10, .05, .12, PALE, .7, back=.36, seed=s, shadow=False) for a, b, s in ((0, 9.5, 3), (12.7, 14.4, 4))]; M.solid(15.02, -1.4, -6.6, 15.4, L1, ZN); wall(M, south(14.9, 0, 7.90), 0, 4.2, -1.35, L1 - .05, course=.27, brick=.52, seed=13, spread=.13, base=STONE * [.80, .81, .79])
    # the wall between the meadow and the road through the fields
    w = west(19.0, 0, 10.0); [wall(M, w, a, b, -.14, L1 - .08, course=.235, brick=.42, seed=s, spread=.16, bulge=.04) or coping(M, w, a, b, L1 + .025, s, back=.24) for a, b, s in ((.12, 2.0, 21), (3.0, 10.6, 22))]; M.solid(19.02, -.2, 10, 19.4, L1, 12); M.solid(19.02, -.2, 13, 19.4, L1, 20.6)
    with Put(M, (18.5, 0, 12.5), -90): stairs(M, -.5, .5, -.5, .5, 0, L1, seed=5, n=5); [M.box("trim", (x, .52, -.02), (.18, 1.06, 1.02), tone(PALE, .04), bevel=.022, jit=.005) for x in (-.56, .56)]
    # paving: court of the tower, town, threshold of the gate
    paving(M, 1, 5, 4, 6, L2 + land.PAVED, skip=lambda x, z: sym(x, z) != "p"); paving(M, 15, 24, 0, 11, L1 + land.PAVED, skip=lambda x, z: sym(x, z) not in "=D" and not (x in (19, 23) and z < 5 or z == 4 and x > 18 or z == 0 and x > 18)); paving(M, 20, 21, 11, 12, L1 + land.PAVED, skip=lambda x, z: False); [M.box("stone", ((a + b) / 2, y + land.PAVED - .05, (c + d) / 2), (b - a, .02, d - c), MORTAR * .72, bevel=0, g="flat", shadow=False) for a, b, c, d, y in ((1, 5, 4, 5, L2), (2, 4, 5, 6, L2), (15, 24, -1.2, 10, L1), (19, 24, 10, 12, L1))]
    # round the houses beyond the edge the paving runs on, in larger pieces
    for x in range(24, 33):
        for z in range(-7, 12):
            if (z in (8, 9) or z in (2, 3) and x < 28 or x == 24 and 2 < z < 4) and x < 32: M.flags(x, z, max(gy(x + .5, z + .5), L1 - .02) + land.PAVED, tone(PAVE, .05), g="flat")


# --- the bell bridge --------------------------------------------------------------------------------------------------------------------------------------
class Below:
    """The part of a wall above a line is open sky: line(s) gives its height."""
    def __init__(self, line, s0, s1): self.s = np.linspace(s0, s1, 400); self.y = line(self.s); self.y0 = -9; self.y1 = 99
    def gaps(self, a, b):
        ok = self.y >= b - .02
        if ok.all(): return []
        if not ok.any(): return [(self.s[0] - 9, self.s[-1] + 9)]
        i = np.nonzero(ok)[0]; return [(self.s[0] - 9, self.s[i[0]]), (self.s[i[-1]], self.s[-1] + 9)]


BIG, SMALL = dict(w=1.36, spring=.04, apex=1.40), dict(w=.92, spring=-.20, apex=.72)
ARCHES = [(7.25, SMALL), (10.10, BIG), (13.90, BIG), (16.75, SMALL)]


def bridge(M, x0=5.0, x1=19.0, zs=ZS, zn=ZN, arches=ARCHES, deck_=land.deck, foot=-1.40, piers=((8.45, .34), (12.0, .60), (15.55, .34)), pave=True, gate=True):
    """多連アーチの石橋: round arches on piers with pointed cutwaters, a back that climbs to the middle, low parapets, stone benches of moss."""
    fr = south(0, 0, zs); top = lambda s: deck_(s) - .16; H_ = [Arch(c, a["w"], a["spring"], a["apex"], foot - 1) for c, a in arches]; wall(M, fr, x0, x1, foot, 2.0, course=.24, brick=.44, holes=H_ + [Below(top, x0, x1)], seed=7, spread=.14, bulge=.028)
    for (c, a), A in zip(arches, H_): B = Arch(c, a["w"], a["spring"], a["apex"], a["spring"] - .02); ring(M, fr, B, .30 if a["w"] > 1 else .24, d0=-.02, d1=.045, step=.26, foot=False, seed=int(c)); soffit(M, fr, A, 0, zn - zs, tint=STONE * .92, n=15)
    # spandrels end in a band that follows the back of the bridge, the parapet stands on it
    n = int(round((x1 - x0) / .62)); e = np.linspace(x0, x1, n + 1)
    for a, b in zip(e[:-1], e[1:]):
        ya, yb = float(deck_(a)), float(deck_(b)); g_ = .005
        M.plate("trim", fr, [(a + g_, ya - .26), (b - g_, yb - .26), (b - g_, yb - .09), (a + g_, ya - .09)], .10, tone(PALE, .05), -.02, bevel=.014, shadow=False)
        m = (a + b) / 2; ang = np.degrees(np.arctan2(yb - ya, b - a)); L = np.hypot(b - a, yb - ya) - .008
        for z, h, tk in ((zs - .085, .24, .19), (zn + .10, .50, .20)):
            if gate and abs(m - 12) < .62: continue
            M.box("trim", (m, (ya + yb) / 2 - .07 + h / 2, z), (L, h + .10, tk), tone(STONE * 1.03, .07), rz(ang), bevel=.022, jit=.004, chip=.12); M.box("trim", (m, (ya + yb) / 2 - .02 + h + .035, z), (L + .004, .07, tk + .07), tone(PALE, .06), rz(ang), bevel=.022, jit=.004, chip=.2)
    M.cast(*prism([(x, float(deck_(x)) + .20) for x in np.linspace(x0, x1, 25)], [(x, float(deck_(x)) - .25) for x in np.linspace(x0, x1, 25)], zn, zs))
    for c, w in piers:
        p = [(c - w, zs - .02), (c, zs + w * 1.15 + .10), (c + w, zs - .02)]; hi = -.05 if w < .5 else .55; q = int(round((hi - foot) / .27))
        for k in range(q):                                                       # cutwater: courses of two wedges
            y = foot + (hi - foot) * (k + .5) / q; h = (hi - foot) / q - .008; r_ = 1.0 + .010 * ((k * 7) % 3); wedge(M, [(c + (x - c) * r_, z) for x, z in p], y - h / 2, y + h / 2, blocktint(1, STONE * (.80 if y < WATER + .1 else 1), .14, np.random.default_rng(abs(k + int(c * 10))))[0])
        wedge(M, [(c + (x - c) * 1.08, zs + (z - zs) * 1.06) for x, z in p], hi, hi + .10, tone(PALE, .04)); cap_ = np.array([(p[0][0], hi + .10, p[0][1]), (p[1][0], hi + .10, p[1][1]), (p[2][0], hi + .10, p[2][1]), (c, hi + .10 + w * .9, zs - .02)]); [M.add("trim", cap_[f], np.repeat(unit(np.cross(cap_[f[1]] - cap_[f[0]], cap_[f[2]] - cap_[f[0]]) * np.sign(np.cross(cap_[f[1]] - cap_[f[0]], cap_[f[2]] - cap_[f[0]])[1]))[None], 3, 0), cap_[f][:, [0, 1]], [[0, 1, 2]], PALE * .97, shadow=False) for f in ([0, 1, 3], [1, 2, 3])]; M.cast(np.array([(x, y, z) for y in (foot, hi + .1) for x, z in p]), [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [3, 4, 5]])
    for x in (x0 + .12, x1 - .12) if gate else (): M.box("trim", (x, float(deck_(x)) + .24, zs - .07), (.34, .62, .34), tone(PALE, .04), bevel=.03); M.lathe("trim", (x, float(deck_(x)) + .55, zs - .07), [(0, .12), (.05, .17), (.15, .185), (.26, .14), (.32, .04)], tone(PALE, .04), 11)
    for x in (x0 - .02, x1 + .02): M.box("stone", (x, float(deck_(x)) - .85, zs - .20), (.26, 1.30, .22), STONE * .62, bevel=0, shadow=False)      # behind the seam where bank wall and bridge meet
    if pave:
        r = np.random.default_rng(8)                                             # the back: rows of setts across, a gutter of longer stones on either side
        for i in range(int(round((x1 - x0) / .25))):
            a, b = x0 + i * .25, x0 + (i + 1) * .25; ya, yb = float(deck_(a)), float(deck_(b)); ang = np.degrees(np.arctan2(yb - ya, b - a)); m = 8; cut_ = np.linspace(*((8.0, 10.0) if pave is True else pave), m + 1); cut_[1:-1] += r.uniform(-.045, .045, m - 1); cut_[4] = cut_[[0, -1]].mean()
            for z0_, z1_ in zip(cut_[:-1], cut_[1:]): M.box("pave", ((a + b) / 2, (ya + yb) / 2 - .06 + r.uniform(-.006, .004), (z0_ + z1_) / 2), (float(np.hypot(.25, yb - ya)) + .3 * abs(yb - ya) - (.012 if (i + 1) % 4 and i % 4 else .018), .12, z1_ - z0_ - .012), tone(PAVE * 1.02, .11, .02), rz(ang), bevel=.016, jit=.003, drop="D", g="flat", shadow=False)
        q = np.linspace(x0, x1, 40); P = np.array([[(x, float(deck_(x)) - .055, z) for x in q] for z in (zn + .1, zs - .1)]); M.sheet("stone", P, MORTAR * .66, g="flat", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, shadow=False)


def prism(upper, lower, z0, z1):
    """A closed strip between two lines (x, y), from z0 to z1."""
    n = len(upper); V = np.array([(x, y, z) for z in (z0, z1) for L in (upper, lower) for x, y in L]); F = []; U0, D0, U1, D1 = 0, n, 2 * n, 3 * n
    for i in range(n - 1): F += [[U0 + i, U0 + i + 1, U1 + i + 1], [U0 + i, U1 + i + 1, U1 + i], [D0 + i, D1 + i + 1, D0 + i + 1], [D0 + i, D1 + i, D1 + i + 1], [U1 + i, U1 + i + 1, D1 + i + 1], [U1 + i, D1 + i + 1, D1 + i], [U0 + i, D0 + i + 1, U0 + i + 1], [U0 + i, D0 + i, D0 + i + 1]]
    return V, F


def wedge(M, tri, y0, y1, tint):
    P = np.array(tri, float); c = P.mean(0)
    for a, b in ((0, 1), (1, 2)): e = P[b] - P[a]; L = np.hypot(*e); n = np.array([e[1], 0, -e[0]]) / L; n = n * np.sign(n @ np.array([(P[a] + P[b])[0] / 2 - c[0], 0, (P[a] + P[b])[1] / 2 - c[1]])); V = np.array([(P[a][0], y0, P[a][1]), (P[b][0], y0, P[b][1]), (P[b][0], y1, P[b][1]), (P[a][0], y1, P[a][1])]); M.add("stone", V, np.repeat(n[None], 4, 0), [(0, y0), (L, y0), (L, y1), (0, y1)], [[0, 1, 2], [0, 2, 3]], tint, shadow=False)
    M.add("stone", np.array([(x, y1, z) for x, z in P]), np.repeat(UP[None], 3, 0), P, [[0, 1, 2]], tint * 1.05, shadow=False)


def big_bell(M, c, r=.40, tint=BRASS, yoke=True, g="world"):
    """A bell of bronze with its bands, hung from an oak yoke. c = its crown."""
    c = np.asarray(c, float); M.lathe("gold", c, np.array([(-2.05, 1.0), (-1.96, 1.02), (-1.86, .93), (-1.55, .76), (-1.1, .62), (-.6, .55), (-.28, .50), (-.08, .30), (0, .05)]) * r, tint * .92, 18, g=g, cap=(False, True)); M.lathe("gold", c, np.array([(-1.95, .93), (-1.5, .70), (-.6, .50)]) * r, tint * .42, 14, g=g, cap=(False, True), shadow=False); [M.lathe("gold", c, np.array([(y - .035, q), (y, q + .045), (y + .035, q)]) * r, tint * 1.12, 18, g=g, cap=(False, False), shadow=False) for y, q in ((-1.72, .85), (-1.02, .605), (-.50, .54))]; M.lathe("iron", c, np.array([(-2.18, .02), (-2.12, .13), (-1.98, .13), (-1.9, .04), (-.9, .03)]) * r, IRON, 8, g=g, shadow=False)
    if yoke: M.box("wood", c + UP * .10, (r * 2.4, .20, .17), tone(OAK, .05), bevel=.02, g=g); [M.box("iron", c + [x, .06, 0], (.035, .34, .20), IRON, bevel=.005, g=g, shadow=False) for x in (-r * .5, r * .5)]


def bell_gate(M, x=12.0, y=2.0 * E + .02, z=9.0, tag="bell.", pier=True):
    """鐘橋の門: over the middle pier an arch, above it an open belfry with the bell that is rung for high water."""
    M.tag = tag
    with Put(M, (x, y, z)):
        hw, zo, zi = .56, 1.72, 1.10; sp, ap = 1.10, 2.02; fl, op, ev = 2.42, 3.62, 3.86; W_ = west(-hw, 0, -zo); S_ = south(-hw, 0, zo); A = Arch(zo, zi, sp, ap + .18, 0); D_ = [Arch(zo + q * .82, .56, fl + .78, fl + 1.26, fl + .30) for q in (-1, 1)]; Sg = Arch(hw, .34, fl + .74, fl + 1.12, fl + .30)
        wall(M, W_, 0, 2 * zo, -.1, ev, course=.22, brick=.36, holes=[A] + D_, seed=31, spread=.14, bulge=.022); wall(M, S_, 0, 2 * hw, -.1 if not pier else -1.6, ev, course=.22, brick=.36, holes=[Sg], seed=32, spread=.14, bulge=.022); ring(M, W_, A, .24, step=.22, seed=3); [ring(M, W_, d, .13, step=.17, seed=4) for d in D_]; ring(M, S_, Sg, .13, step=.17, seed=5); soffit(M, W_, A, 0, -2 * hw, n=13); [soffit(M, W_, d, 0, -.22, n=9) for d in D_]; soffit(M, S_, Sg, 0, -.22, n=9)
        quoin(M, -hw, zo, -1, 1, -.1, ev, h=.22, long=.36, short=.22); quoin(M, hw, zo, 1, 1, -.1, ev, h=.22, long=.36, short=.22)
        [ledge(M, f, 0, L, fl - .02, .07, .11, PALE, .5, seed=2) for f, L in ((W_, 2 * zo), (S_, 2 * hw))]; [ledge(M, f, 0, L, ev, .10, .12, PALE, .5, seed=3) for f, L in ((W_, 2 * zo), (S_, 2 * hw))]
        # inside of the belfry: far walls with their openings, a floor, the bell between two posts
        E_ = west(hw - .20, 0, -zo); N_ = south(-hw, 0, -zo + .22); wall(M, E_, 0, 2 * zo, fl, ev, course=.24, brick=.42, holes=[Arch(zo + q * .82, .56, fl + .78, fl + 1.26, fl + .30) for q in (-1, 1)], seed=33, base=STONE * .80); wall(M, N_, 0, 2 * hw, fl, ev, course=.24, brick=.42, seed=34, base=STONE * .80); M.box("board", (0, fl + .04, 0), (2 * hw - .1, .08, 2 * zo - .1), OLDWOOD * .8, bevel=0, shadow=False)
        big_bell(M, (0, ev - .16, 0), .37); M.beam("wood", (0, ev - .05, -zo + .1), (0, ev - .05, zo - .1), .16, .16, tone(OAK, .05)); rope(M, (0, fl + .4, .14), (0, sp + .30, .14), 0, .012)
        # roof
        rh = .74; hf = hw + .24; dp = rh * hf / hw; ry_ = ev + .29 + rh; roof(M, (0, ry_, zo + .26), (0, ry_, -zo - .26), hf, dp, seed=12, sides=(True, False), sag=.02); roof_body(M, (0, ry_, zo + .26), (0, ry_, -zo - .26), hf, dp); g_ = south(-hw, 0, zo); plaster(M, g_, 0, 2 * hw, ev + .10, 0, top=lambda s: ry_ - .08 - abs(s - hw) * rh / hw, tint=PLASTER, d=-.02); stick(M, g_, (0, ev + .27), (2 * hw, ev + .27), .10); stick(M, g_, (hw, ev + .12), (hw, ry_ - .14), .09); M.cast([(-hw, ev, zo), (hw, ev, zo), (0, ry_, zo)], [[0, 1, 2]]); M.plate("gold", south(0, 0, zo + .30), linden_leaf() * .34 + [0, ry_ + .24], .02, GOLD, -.01, back=True, shadow=False); M.lathe("gold", (0, ry_ + .02, zo + .30), [(0, .03), (.05, .05), (.09, .02)], BRASS, 8, shadow=False)
        # plain bodies: two legs and what they carry
        M.solid(-hw + .02, -1.6 if pier else 0, zi, hw - .02, ap, zo - .02); M.solid(-hw + .02, -.1, -zo + .02, hw - .02, ap, -zi); M.solid(-hw + .02, ap - .1, -zo + .02, hw - .02, fl + .30, zo - .02); M.solid(-hw + .02, op, -zo + .02, hw - .02, ev, zo - .02); [M.solid(-hw + .02, fl, a, hw - .02, op, b) for a, b in ((-zo + .02, -zo + .30), (-.24, .24), (zo - .30, zo - .02))]
        banner(M, S_, hw, fl - .12, .50, 1.42, d=.09); [lamp(p, 1.5, 4.8, .075) for p in (sconce(M, W_, zo - zi - .32, 1.38), sconce(M, W_, zo + zi + .32, 1.38))]
    M.tag = ""


# --- the bell tower ----------------------------------------------------------------------------------------------------------------------------------------------
def clock(M, fr, s, y, r=.42): a = np.linspace(0, 2 * np.pi, 25)[:-1]; c = np.stack([np.sin(a), np.cos(a)], 1); M.plate("paint", fr, c * r + [s, y], .03, IVORY, .02, shadow=False); k = np.linspace(0, 2 * np.pi, 25); M.tube("gold", fr(s + np.sin(k) * r, y + np.cos(k) * r, .05 + 0 * k), .030, BRASS, 6, shadow=False); [M.box("iron", fr(s + np.sin(q) * r * .80, y + np.cos(q) * r * .80, .056), (.030, .10 if i % 3 == 0 else .055, .01), IRON, fr.m @ rz(-np.degrees(q)), bevel=0, shadow=False) for i, q in enumerate(np.arange(12) * np.pi / 6)]; [M.box("iron", fr(s + np.sin(q) * l * .42, y + np.cos(q) * l * .42, .064), (.026, l, .012), IRON * .7, fr.m @ rz(-np.degrees(q)), bevel=0, shadow=False) for q, l in ((-.9, .22), (.5, .32))]


def tower(M, cx=3.5, z=2.5, y0=L2, tag="tower.", shaft=3.85, belf=1.95, tip=2.75, hw=1.40):
    """高台の鐘楼: a square shaft of limestone with buttressed feet, a clock, an open belfry with two bells and a steep tent of red tiles."""
    M.tag = tag
    with Put(M, (cx, y0, z)):
        S_, W_ = south(-hw, 0, hw), west(-hw, 0, -hw); y1 = shaft; b0, b1 = y1 + .14, y1 + belf; dr = Arch(hw, .50, 1.05, 1.52, 0); slit = [Slot(hw - .11, hw + .11, 2.02, 2.62)]; slw = [Slot(hw - .11 + q, hw + .11 + q, y, y + .55) for q, y in ((-.5, .95), (.45, 1.95))]
        wall(M, S_, 0, 2 * hw, 0, y1, course=.25, brick=.46, holes=[dr] + slit, seed=51, spread=.15, bulge=.028); wall(M, W_, 0, 2 * hw, 0, y1, course=.25, brick=.46, holes=slw, seed=52, spread=.15, bulge=.028); [quoin(M, x, hw, s, 1, 0, y1, h=.27, long=.50, short=.30) for x, s in ((-hw, -1), (hw, 1))]; quoin(M, -hw, -hw, -1, -1, 0, y1, h=.27, long=.50, short=.30)
        for f in (S_, W_): ledge(M, f, -.06, 2 * hw + .06, -.05, .12, .30, PALE * .97, .6, seed=4); ledge(M, f, -.05, 2 * hw + .05, 1.76 if f is S_ else 1.62, .055, .10, PALE, .6, seed=5); ledge(M, f, -.10, 2 * hw + .10, y1, .13, .16, PALE, .55, seed=6); [M.box("trim", f(np.array(s), np.array(y1 - .10), np.array(.05)), (.13, .20, .20), tone(PALE, .05), f.m, bevel=.02, shadow=False) for s in np.linspace(.12, 2 * hw - .12, 8)]
        ring(M, S_, dr, .20, step=.21, seed=2); soffit(M, S_, dr, 0, -.16); door(M, S_, hw, .98, 1.50, GREEN, d=-.15, frame=None, step=False); M.box("trim", S_(np.array(hw), np.array(.02), np.array(.22)), (1.4, .12, .46), tone(PALE, .05), bevel=.02)
        for f, H_ in ((S_, slit), (W_, slw)): [M.plate("lattice", f, [(h.a, h.y0), (h.b, h.y0), (h.b, h.y1), (h.a, h.y1)], 0, rgb("#d9d2bd"), -.08, mask=.9, exact=True, shadow=False) for h in H_]; [M.box("trim", f(np.array((h.a + h.b) / 2), np.array(y), np.array(.01)), (.40, .10, .10), tone(PALE, .05), f.m, bevel=.015, shadow=False) for h in H_ for y in (h.y0 - .05, h.y1 + .05)]
        clock(M, S_, hw, y1 - .60, .37); clock(M, W_, hw, y1 - .60, .37)
        # belfry: a twin opening on either side, the bells behind
        T = [Arch(hw + q * .56, .43, b0 + .95, b0 + 1.38, b0 + .30) for q in (-1, 1)]
        for f, sd in ((S_, 61), (W_, 62)): wall(M, f, 0, 2 * hw, b0, b1, course=.215, brick=.38, holes=T, seed=sd, spread=.13, bulge=.022); [ring(M, f, a, .13, step=.17, seed=7) for a in T]; [soffit(M, f, a, 0, -.26, n=9) for a in T]; ledge(M, f, -.12, 2 * hw + .12, b1, .15, .15, PALE, .5, seed=8); [ledge(M, f, hw + q * .56 - .46, hw + q * .56 + .46, b0 + .22, .06, .09, PALE, .46, seed=9) for q in (-1, 1)]
        [quoin(M, x, zz, s, t, b0, b1, h=.215, long=.32, short=.22) for x, zz, s, t in ((-hw, hw, -1, 1), (hw, hw, 1, 1), (-hw, -hw, -1, -1))]; [wall(M, f, 0, 2 * hw, b0, b1, course=.25, brick=.5, holes=T, seed=63 + i, base=STONE * .72) for i, f in enumerate((south(-hw, 0, -hw + .26), west(hw - .26, 0, -hw)))]; M.box("board", (0, b0 + .06, 0), (2 * hw - .1, .08, 2 * hw - .1), OLDWOOD * .7, bevel=0, shadow=False)
        big_bell(M, (-.18, b1 - .28, .30), .47); big_bell(M, (.62, b1 - .22, -.34), .30); [M.beam("wood", (-hw + .1, b1 - .12, q), (hw - .1, b1 - .12, q), .15, .16, tone(OAK, .05)) for q in (.30, -.34)]
        # tent roof with a flared foot, a small gable on each side that shows, the golden linden leaf at the top
        w = 2 * hw + .62; hip(M, (0, 0), w, w, b1 + .13, tip, seed=20, sides="sw", flare=.20); hip_body(M, (0, 0), w * .84, w * .84, b1 + .13 + tip * .10, tip * .9); M.solid(-w / 2, b1 + .02, -w / 2, w / 2, b1 + .20, w / 2)
        for f in (Frame((-.42, b1 + .52, hw * .70 + .20), (1, 0, 0)), Frame((-hw * .70 - .20, b1 + .52, -.42), (0, 0, 1))): M.plate("plaster", f, [(.08, 0), (.76, 0), (.76, .42), (.42, .80), (.08, .42)], .02, PLASTER, 0, shadow=False); pane(M, f, .42, .10, .28, .34, glow=1.0, sill=False); [stick(M, f, p, q, .07, .05) for p, q in (((.08, 0), (.08, .46)), ((.76, 0), (.76, .46)), ((.06, .03), (.78, .03)))]; a = f(np.array(.42), np.array(.86), np.array(.14)); b = a - f.out * 1.0; roof(M, a, b, .44, .46, seed=22, sag=0); 
        M.lathe("gold", (0, b1 + .13 + tip - .06, 0), [(0, .09), (.08, .13), (.18, .05), (.30, .035), (.34, .085), (.42, .10), (.50, .03), (.80, .018)], BRASS, 9, shadow=False); M.plate("gold", Frame((0, b1 + tip + 1.02, 0), RIGHT), linden_leaf() * .46, .025, GOLD, -.012, back=True, shadow=False)
        M.solid(-hw + .02, 0, -hw + .02, hw - .02, b0 + .30, hw - .02); M.solid(-hw + .02, b0 + 1.38, -hw + .02, hw - .02, b1, hw - .02); [M.solid(x - .14, b0, zz - .14, x + .14, b0 + 1.4, zz + .14) for x in (-hw + .16, 0, hw - .16) for zz in (-hw + .16, 0, hw - .16) if (x, zz) != (0, 0)]
        [banner(M, S_, s, y1 - 1.24, .52, 1.62, d=.10) for s in (hw - .92, hw + .92)]; [lamp(p, 1.5, 4.8, .075) for p in (sconce(M, S_, hw - .70, 1.18), sconce(M, S_, hw + .70, 1.18))]; lamp(here(M, (0, b0 + .75, .2)), 1.3, 3.6, .25, halo=False); lamp(here(M, S_(np.array(hw), np.array(2.3), np.array(.25))), .4, 2.2, .12, halo=False)
    M.tag = ""


# --- houses ----------------------------------------------------------------------------------------------------------------------------------------------------------
BRACES = ["/w\\", "Kw\\", "/wX", "Xw/", "Vw/", "/wA"]


def storey(M, f, L, y0, y1, seed, g, d=0.0, lime=PLASTER, wins=None, shut=None, box=None, glow=.9, door_=None, hw=(.44, .60)):
    """One floor of timber framing: bays of about a metre, a window in every other one. Returns the windows (s, y)."""
    r = np.random.default_rng(seed + 800); n = max(2, int(round(L / 1.02))); P = np.linspace(.07, L - .07, n + 1); out = []; br = ""; y = y0 + (y1 - y0) * .34
    for i in range(n):
        if door_ is not None and i == door_: br += "."
        elif (i + seed) % 2 == (0 if n > 2 else 1) or n == 1: br += "w"; out.append(((P[i] + P[i + 1]) / 2, y))
        else: br += "/\\XK=D"[int(r.integers(0, 6))]
    timber(M, f, 0, L, y0, y1, P, [(P[i], P[i + 1], y - .09) for i, b in enumerate(br) if b == "w"], br, g=g, d=d, seed=seed, lime=lime); w, h = hw
    for k, (s, yy) in enumerate(out): pane(M, f, s, yy, w, min(h, y1 - yy - .18), g=g, d=d + .015, glow=glow * r.uniform(.8, 1.1), shutters=shut if (P[1] - P[0]) > .92 else None, box=box if box is not None and (k + seed) % 2 == 0 else None, frame=OAK)
    return out


def house(M, x0, z0, x1, z1, y0, floors=2, seed=0, g="town", ridge_="x", pitch=1.0, front="s", base="stone", lime=PLASTER, tag="", chim=True, dormer=True, shut=None, sign=False, h0=1.72, h1=1.62, jut=.15, lit=.95, back=False):
    """木組みの民家: limestone or lime below, one or two storeys of oak framing that jut out over it, a steep roof of red tiles.
    ridge_ x: the slope faces the camera, z: the gable does. front: the side with the door (s or w)."""
    r = np.random.default_rng(seed + 400); M.tag = tag; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; L, D = x1 - x0, z1 - z0; far = g != "world"; sg = "shade" if not far else "shadefar"; box = seed % 3; H_ = h0 + (floors - 1) * h1; res = {}
    with Put(M, (cx, y0, cz)):
        sides = ((south(-L / 2, 0, D / 2), L, "s"), (west(-L / 2, 0, -D / 2), D, "w"))
        for f, l, k in sides:                                                   # ground floor
            n = max(1, int(round(l / 1.25))); xs = [(i + .5) * l / n for i in range(n)]; di = (seed + (k == "w")) % n if front == k else -1; w_, h_ = .46, .58; yw = .72
            if base == "timber": storey(M, f, l, .30, h0, seed + 3, g, lime=lime, shut=shut, box=box, glow=lit, door_=None if front != k else (lambda c: di if di < c else 0)(max(2, int(round(l / 1.02)))))
            HS = [Slot(q - w_ / 2, q + w_ / 2, yw, yw + h_) for i, q in enumerate(xs) if i != di]; dq = xs[di] if di >= 0 else None
            if base == "timber": wall(M, f, 0, l, -.3, .30, course=.2 if not far else .3, brick=.4 if not far else .6, g=g, seed=seed, holes=[] if dq is None else []); n2 = max(2, int(round(l / 1.02))); dq = None if di < 0 else (lambda P, i: (P[i] + P[i + 1]) / 2)(np.linspace(.07, l - .07, n2 + 1), di if di < n2 else 0)
            else:
                hol = ([] if far else HS) + ([] if dq is None else [Slot(dq - .47, dq + .47, -.4, 1.50)]); (wall(M, f, 0, l, -.3, h0, STONE if base == "stone" else HONEY, course=.23 if not far else .36, brick=.42 if not far else .72, holes=hol, g=g, seed=seed, spread=.16, bulge=.035) if base in ("stone", "honey") else (wall(M, f, 0, l, -.3, .42, course=.21 if not far else .4, brick=.4 if not far else .7, g=g, seed=seed, spread=.16, bulge=.035, holes=[] if dq is None else [Slot(dq - .47, dq + .47, -.4, 1.5)]), plaster(M, f, 0, l, .42, h0, hol, g, tint=lime, seed=seed)))
                [pane(M, f, q, yw, w_, h_, g=g, d=.01 if far or base == "lime" else -.03, glow=lit * r.uniform(.75, 1.1), shutters=shut, box=None if i % 2 else box) for i, q in enumerate(xs) if i != di]
            for i, q in enumerate(xs):
                if i != di: lamp(here(M, f(np.array(q), np.array(yw + .3), np.array(.32))), .36 * lit, 2.4, .16, halo=False)
            if dq is not None: door(M, f, dq, .84, 1.44, (GREEN, OCHRE, rgb("#7b4a34"), rgb("#4c6a70"))[seed % 4], g=g, arch=False, d=.0 if far or base == "lime" else -.03); res["door"] = here(M, f(np.array(dq), np.array(0.0), np.array(.5))); lamp(sconce(M, f, min(dq + .68, l - .12) if dq + .68 < l - .1 else dq - .68, 1.34, g, .25), .95, 4.0, .07)
            if dq is not None and sign: lamps(visit_sign(M, f, dq - .70 if dq > .9 else dq + 1.2, 1.62, g=g), .7, 3.0, .055)
            if base != "timber": quoin(M, -L / 2, D / 2, -1, 1, -.1, h0, h=.27 if not far else .36, long=.42, short=.26, g=g) if k == "s" else None; quoin(M, L / 2, D / 2, 1, 1, -.1, h0, h=.27 if not far else .36, long=.42, short=.26, g=g) if k == "s" else None
        # upper floors, each a hand further out
        out = 0.0
        for fl in range(1, floors):
            out += jut; ya = h0 + (fl - 1) * h1
            for f, l, k in ((south(-L / 2 - out, 0, D / 2), L + 2 * out, "s"), (west(-L / 2, 0, -D / 2 - out), D + 2 * out, "w")):
                [M.beam("wood", f(np.array(s), np.array(ya + .01), np.array(out - jut - .1)), f(np.array(s), np.array(ya + .01), np.array(out + .055)), .11, .13, tone(OAK, .06), step=9, g=g) for s in np.arange(.15, l, .52 if not far else .8)]; M.box("wood", f(np.array(l / 2), np.array(ya + .085), np.array(out - jut / 2)), (l, .03, jut + .04), OAK * .7, f.m, bevel=0, g=g, shadow=False); [lamp(here(M, f(np.array(s), np.array(y + .3), np.array(out + .30))), .36 * lit, 2.4, .16, halo=False) for s, y in storey(M, f, l, ya + .09, ya + h1, seed + fl * 7 + (k == "w"), g, d=out, lime=lime, shut=shut, box=box, glow=lit)]
        l2, d2 = L + 2 * out, D + 2 * out; k_ = .30; M.solid(-L / 2 + .03, -.3, -D / 2, L / 2 - .03, h0 + .02, D / 2 - .03, sg); (M.solid(-l2 / 2 + .02, h0, -d2 / 2, l2 / 2 - .02, H_, d2 / 2 - .02, sg) if floors > 1 else None)
        gab = lambda f, l, hh, d: gable(M, f, l, hh, pitch, seed, g, d, lime, lit)
        if ridge_ == "x": hf = d2 / 2 + k_; ry_ = H_ + .12 + d2 / 2 * pitch; a, b = (-l2 / 2 - .26, ry_, 0), (l2 / 2 + .26, ry_, 0); roof(M, a, b, hf, hf * pitch, seed=seed, g=g, sides=(False, True)); roof_body(M, a, b, hf, hf * pitch, sg); gab(west(-l2 / 2, 0, -d2 / 2), d2, H_ + .10, 0.0); M.cast([(-l2 / 2, H_, -d2 / 2), (-l2 / 2, H_, d2 / 2), (-l2 / 2, ry_, 0)], [[0, 1, 2]], sg)
        else: hf = l2 / 2 + k_; ry_ = H_ + .12 + l2 / 2 * pitch; a, b = (0, ry_, d2 / 2 + .26), (0, ry_, -d2 / 2 - .26); roof(M, a, b, hf, hf * pitch, seed=seed, g=g, sides=(True, False)); roof_body(M, a, b, hf, hf * pitch, sg); gab(south(-l2 / 2, 0, d2 / 2), l2, H_ + .10, 0.0); M.cast([(-l2 / 2, H_, d2 / 2), (l2 / 2, H_, d2 / 2), (0, ry_, d2 / 2)], [[0, 1, 2]], sg)
        if dormer:                                                               # a window that looks out of the slope that shows
            half = (d2 if ridge_ == "x" else l2) / 2; ln = l2 if ridge_ == "x" else d2; q = ln * .20 * (1 if seed % 2 else -1); e = half * .56; yd = H_ + (half - e) * pitch; f = south(q - .40, yd - .12, e + .10) if ridge_ == "x" else west(-e - .10, yd - .12, q - .40); M.plate("plaster", f, [(0, 0), (.80, 0), (.80, .62), (.40, 1.00), (0, .62)], 0, lime, 0, g=g, shadow=False); pane(M, f, .40, .14, .36, .42, g=g, glow=lit, sill=False); [stick(M, f, p, t, .085, .04, g) for p, t in (((0, 0), (0, .66)), ((.80, 0), (.80, .66)), ((-.04, .04), (.84, .04)), ((-.04, .64), (.84, .64)))]
            if ridge_ == "x": wd = west(q - .40, yd - .12, e - .75); M.plate("plaster", wd, [(0, 0), (.85, 0), (.85, .62), (0, .62)], 0, lime * .97, 0, g=g, shadow=False); a, b = (q, yd + .94, e + .26), (q, yd + .94, e - .95)
            else: wd = south(-e - .10, yd - .12, q + .40); M.plate("plaster", wd, [(0, 0), (.85, 0), (.85, .62), (0, .62)], 0, lime * .97, 0, g=g, shadow=False); a, b = (-e - .26, yd + .94, q), (-e + .95, yd + .94, q)
            roof(M, a, b, .54, .56 * .98, seed=seed + 9, g=g, sag=0); roof_body(M, a, b, .54, .55, sg, hides=False)
        if chim: chimney(M, (L * (.30 if seed % 2 == 0 else -.28), H_ + D / 2 * pitch * .35, -.24) if ridge_ == "x" else (L * .22, H_ + .3, -D * .24), ry_ + .50, .44, seed=seed, g=g, s=1.0)
    M.tag = ""; return res


def gable(M, f, l, y, pitch, seed, g, d, lime, lit, w=.115):
    """The triangle under a roof: collar beam, posts, braces and a window for the hay loft."""
    top = lambda s: y + (l / 2 - np.abs(np.asarray(s, float) - l / 2)) * pitch; plaster(M, f, 0, l, y - .13, 0, top=lambda s: top(s) - .02, g=g, tint=lime * .985, d=d, seed=seed); st = lambda p, q, ww=w, o=.034: stick(M, f, p, q, ww, o, g, OAK, d, seed); H_ = l / 2 * pitch; c = l / 2; st((0, y + .06), (l, y + .06), w * 1.15, .045); k = y + H_ * .54; e = (y + H_ - k) / pitch; st((c - e + .05, k), (c + e - .05, k)); st((c, k), (c, y + H_ - .12)); hw = .23
    for s in (-1, 1): st((c + s * (hw + .09), y + .1), (c + s * (hw + .09), k), w * .9); st((c + s * (hw + .2), y + .12), (c + s * min(l * .32, c - .3), y + H_ * .30), w * .8, .028) if l > 2.6 else None; st((c + s * l * .33, y + .1), (c + s * l * .33, float(top(c + s * l * .33)) - .12), w * .85) if l > 3 else None; st((c + s * .05, k + .05), (c + s * e * .5, k + (y + H_ - k) * .46), w * .75, .028)
    pane(M, f, c, y + H_ * .16, .40, max(min(H_ * .36, .56), .26), g=g, d=d + .012, glow=lit * .9, sill=False); lamp(here(M, f(np.array(c), np.array(y + H_ * .3), np.array(d + .3))), .32 * lit, 2.2, .16, halo=False)


def mill(M, x0=15.0, z0=3.0, x1=18.0, z1=6.0, y0=L1, tag="mill.", wheel_=True):
    """水車小屋: footed in the quay, stone up to the sill, oak and lime above, the gable to the square, the wheel in the river."""
    M.tag = tag; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; L, D = x1 - x0 - .06, z1 - z0 - .06
    with Put(M, (cx, y0, cz)):
        f, w = south(-L / 2, 0, D / 2), west(-L / 2, 0, -D / 2); h0, H_ = 1.02, 2.36; dq = 1.50; hd = Slot(dq - .50, dq + .50, -.4, 1.46)
        wall(M, f, 0, L, -.05, h0, HONEY * .98, course=.21, brick=.38, holes=[hd], seed=71, spread=.17, bulge=.04); wall(M, w, 0, D, -.05, h0, HONEY * .98, course=.21, brick=.38, seed=72, spread=.17, bulge=.04); quoin(M, -L / 2, D / 2, -1, 1, -.05, h0, h=.21, long=.38, short=.24); quoin(M, L / 2, D / 2, 1, 1, -.05, h0, h=.21, long=.38, short=.24)
        P = [.07, dq - .57, dq + .57, L - .07]; timber(M, f, 0, L, h0, H_, P, [], "/.\\", seed=73, d=.02, holes=[hd]); door(M, f, dq, .92, 1.42, GREEN, arch=False, d=.0); Q = np.linspace(.07, D - .07, 4); timber(M, w, 0, D, h0, H_, Q, [(Q[1], Q[2], h0 + .34)], "\\w/", seed=74, d=.02); pane(M, w, (Q[1] + Q[2]) / 2, h0 + .42, .46, .54, d=.03, glow=1.0); [pane(M, f, s, .34, .34, .40, d=-.02, glow=.9, box=0) for s in (.46, L - .46)]
        k_ = .34; hf = L / 2 + k_; pt = 1.02; ry_ = H_ + .12 + L / 2 * pt; a, b = (0, ry_, D / 2 + .36), (0, ry_, -D / 2 - .30); roof(M, a, b, hf, hf * pt, seed=8, sides=(True, False), sag=.07); roof_body(M, a, b, hf, hf * pt); gable(M, south(-L / 2, 0, D / 2 + .02), L, H_ + .10, pt, 8, "world", 0.0, PLASTER, 1.0); M.cast([(-L / 2, H_, D / 2), (L / 2, H_, D / 2), (0, ry_, D / 2)], [[0, 1, 2]]); M.solid(-L / 2 + .03, -.1, -D / 2, L / 2 - .03, H_, D / 2 - .03); chimney(M, (.62, H_ + .4, -.86), ry_ + .42, .42, seed=5)
        lamp(sconce(M, f, dq + .78, 1.30), 1.25, 4.4, .07); lamps(visit_sign(M, f, dq - .80, 1.66), .75, 3.2, .055); [lamp(here(M, f(np.array(s), np.array(.6), np.array(.3))), .4, 2.4, .14, halo=False) for s in (.46, L - .46)]; lamp(here(M, w(np.array(D / 2), np.array(h0 + .7), np.array(.3))), .45, 2.6, .16, halo=False)
    M.tag = ""
    if wheel_:
        hub = np.array([x0 - .47, .72, cz]); M.box("wood", (x0 - .02, .72, cz), (.10, .60, .60), tone(OAK, .05), bevel=.02); M.lathe("iron", (x0 - .10, .72, cz), [(-.06, .14), (.06, .14)], IRON, 10, rot=rz(90))
        for z in (cz - .95, cz + .95): M.beam("wood", (x0 - .95, -1.3, z), (x0 - .95, .98, z), .15, .15, tone(OAK, .05), up=(0, 0, 1)); M.beam("wood", (x0 - 1.02, .84, z), (x0 + .02, .84, z), .11, .13, tone(OAK, .05))
        with Put(M, hub, 90):                                                    # the axle runs into the house: along x
            with Loose(M, "wheel", (0, 0, 0), (0, 0, 1), "spin", speed=.55, water=True): water_wheel(M, (0, 0, 0), 1.33, .58)


def strongroom(M, x0=19.5, z0=.5, x1=23.5, z1=4.5, y0=L1, name="store", door_x=21.5, h=1.86, wall_t=.5):
    """石蔵: a strongroom without windows. Its shell (walls to the south and west, the roof) is a loose piece that vanishes from above once the door
    is open; what is inside is another one that nobody sees before."""
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; L, D = x1 - x0, z1 - z0; stub = .42
    with Put(M, (cx, y0, cz)):
        f, w = south(-L / 2, 0, D / 2), west(-L / 2, 0, -D / 2); dq = door_x - x0; hd = Slot(dq - .60, dq + .60, -.4, 1.66)
        with Loose(M, name + "_shell", (0, 0, 0), (0, 1, 0), "lid", stub=y0 + stub):
            wall(M, f, 0, L, 0, h, course=.255, brick=.50, holes=[hd], seed=81, spread=.13, bulge=.03); wall(M, w, 0, D, 0, h, course=.255, brick=.50, seed=82, spread=.13, bulge=.03); quoin(M, -L / 2, D / 2, -1, 1, 0, h, h=.255, long=.52, short=.32); quoin(M, L / 2, D / 2, 1, 1, 0, h, h=.255, long=.52, short=.32); [ledge(M, q, -.06, l + .06, h - .02, .09, .13, PALE, .6, seed=3) for q, l in ((f, L), (w, D))]; ledge(M, f, -.04, dq - .66, 0, .07, .16, PALE, .6, seed=4); ledge(M, f, dq + .66, L + .04, 0, .07, .16, PALE, .6, seed=5); ledge(M, w, -.04, D + .04, 0, .07, .16, PALE, .6, seed=6)
            for s in (.55, L - .55): M.box("trim", f(np.array(s), np.array(.62), np.array(.10)), (.34, 1.24, .26), tone(PALE, .05), bevel=.03); M.box("trim", f(np.array(s), np.array(1.32), np.array(.05)), (.34, .26, .18), tone(PALE, .05), f.m @ rx(24), bevel=.03)
            pt = .72; hf = D / 2 + .30; ry_ = h + .16 + D / 2 * pt; a, b = (-L / 2 - .24, ry_, 0), (L / 2 + .24, ry_, 0); roof(M, a, b, hf, hf * pt, seed=15, sides=(False, True), sag=.05); roof_body(M, a, b, hf, hf * pt); tri = lambda s: h + .16 + (D / 2 - np.abs(np.asarray(s, float) - D / 2)) * pt - .04; n = 5
            for k in range(n): ya, yb = h + .1 + (ry_ - h - .1) * k / n, h + .1 + (ry_ - h - .1) * (k + 1) / n; q0 = max((ry_ - yb) / pt, .05); wall(M, w, D / 2 - q0, D / 2 + q0, ya, yb, course=.3, brick=.5, seed=90 + k, spread=.13)
            M.plate("iron", w, linden_leaf() * .5 + [D / 2, h + .62], .02, IRON, .03, shadow=False); M.solid(-L / 2 + .02, 0, -D / 2, L / 2 - .02, h, D / 2 - .02); M.cast([(-L / 2, h, -D / 2), (-L / 2, h, D / 2), (-L / 2, ry_, 0)], [[0, 1, 2]])
        with Loose(M, name + "_room", (0, 0, 0), (0, 1, 0), "room"):
            xi, zi = L / 2 - wall_t, D / 2 - wall_t; n_, e_ = south(-xi, 0, -zi), west(xi, 0, -zi); hh = 1.52; wall(M, n_, 0, 2 * xi, 0, hh, course=.25, brick=.46, seed=84, spread=.13, base=STONE * .97); wall(M, e_, 0, 2 * zi, 0, hh, course=.25, brick=.46, seed=85, spread=.13, base=STONE * .97)
            slab_top(M, -L / 2, L / 2, -D / 2 + .02, -zi, hh + .09, 0.0, 5); slab_top(M, xi, L / 2 - .02, -zi, D / 2 - .02, hh + .09, 0.0, 6)
            for x0_, x1_, z0_, z1_ in ((-L / 2 + .02, -xi, -zi, D / 2 - .02), (-xi, dq - L / 2 - .60, zi, D / 2 - .02), (dq - L / 2 + .60, xi, zi, D / 2 - .02)): M.box("plaster", ((x0_ + x1_) / 2, stub - .02, (z0_ + z1_) / 2), (x1_ - x0_, .05, z1_ - z0_), PALE * 1.02, bevel=0, shadow=False); M.box("stone", ((x0_ + x1_) / 2, stub / 2 - .02, (z0_ + z1_) / 2), (x1_ - x0_ - .02, stub, z1_ - z0_ - .02), STONE * .8, bevel=0, shadow=False)
            for i in range(3):
                for j in range(3): M.flags(-xi + i, -zi + j, land.PAVED, tone(PAVE * .92, .04), g="flat")
            M.box("stone", (0, -.04, 0), (2 * xi, .02, 2 * zi), MORTAR * .6, bevel=0, g="flat", shadow=False); M.box("stone", (dq - L / 2, -.02, D / 2 - wall_t / 2), (1.2, .08, wall_t), tone(PAVE, .04), bevel=.01, g="flat", shadow=False)
            for y in (.62, 1.06): M.box("wood", n_(np.array(1.5), np.array(y), np.array(.13)), (.86, .035, .25), tone(OLDWOOD, .06), bevel=.006)
            [M.lathe("fabric", n_(np.array(1.18 + .16 * i), np.array(.64 + (i > 2) * 0), np.array(.13)), [(0, .05), (.06, .062), (.13, .03), (.17, .035)], tone((GREEN, OCHRE, rgb("#7d5a48"))[i % 3], .1), 8, shadow=False) for i in range(5)]; [M.box("paint", n_(np.array(1.22 + .10 * i), np.array(1.17), np.array(.13)), (.07, .19 - .02 * (i % 2), .16), tone((GREEN, rgb("#8c3f32"), OCHRE, IVORY)[i % 4], .08), bevel=.006, shadow=False) for i in range(5)]
            lamps([sconce(M, e_, 1.0, 1.12)], 1.9, 4.6, .07, room=name); lamps([sconce(M, n_, .40, 1.12)], 1.2, 3.6, .06, room=name)
            M.solid(-L / 2, 0, -D / 2, L / 2, hh, -zi - .02); M.solid(xi + .02, 0, -D / 2, L / 2, hh, D / 2)
    M.tag = ""


def stone_gate(M, x=20.0, z=11.0, y0=L1, tag="gate.", w=1.0):
    """石門: two piers, a round arch, a coat of arms and a little roof, where the road leaves the town for the fields."""
    M.tag = tag
    with Put(M, (x + w / 2, y0, z + .5)):
        p, t = .50, .34; hw = w / 2 + p; f = south(-hw, 0, t); A = Arch(hw, w / 2 + .02, 1.12, 1.64, 0); top = 2.16; wall(M, f, 0, 2 * hw, 0, top, course=.215, brick=.36, holes=[A], seed=41, spread=.15, bulge=.025); wall(M, west(-hw, 0, -t), 0, 2 * t, 0, top, course=.215, brick=.36, seed=42, spread=.15, bulge=.025); wall(M, west(w / 2 + .02, 0, -t), 0, 2 * t, 0, 1.2, course=.215, brick=.36, seed=43, spread=.15, bulge=.02, base=STONE * .9); ring(M, f, A, .22, step=.20, seed=3); soffit(M, f, A, 0, -2 * t, n=11)
        quoin(M, -hw, t, -1, 1, 0, top, h=.215, long=.34, short=.22); quoin(M, hw, t, 1, 1, 0, top, h=.215, long=.34, short=.22); ledge(M, f, -.05, 2 * hw + .05, top, .08, .11, PALE, .5); ledge(M, west(-hw, 0, -t), -.05, 2 * t + .05, top, .08, .11, PALE, .5); a, b = (-hw - .16, top + .60, 0), (hw + .16, top + .60, 0); roof(M, a, b, t + .20, .50, seed=17, sides=(False, True), sag=.015); roof_body(M, a, b, t + .20, .50); M.plate("plaster", west(-hw, 0, -t), [(0, top + .1), (2 * t, top + .1), (t, top + .56)], .01, PLASTER, 0, shadow=False)
        q = np.array([(-.20, .24), (.20, .24), (.20, -.02), (.12, -.17), (0, -.26), (-.12, -.17), (-.20, -.02)]); M.plate("paint", f, q * 1.12 + [hw, 1.98], .03, GOLD, .03, shadow=False); M.plate("paint", f, q + [hw, 1.98], .02, GREEN, .055, shadow=False); [M.plate("paint", f, P + [hw, 1.98], .008, c, .076, shadow=False) for P, c in arms(.42)]
        M.solid(-hw + .02, 0, -t, -w / 2, 1.2, t - .02); M.solid(w / 2, 0, -t, hw - .02, 1.2, t - .02); M.solid(-hw + .02, 1.55, -t, hw - .02, top + .1, t - .02); [lamp(q_, 1.3, 4.4, .07) for q_ in (sconce(M, f, .25, 1.20), sconce(M, f, 2 * hw - .25, 1.20))]
    M.tag = ""


def afloat(M, i, x, z, yaw, seed, tint):
    """A boat that rises and falls with the river and settles on the bed when the water leaves it."""
    c = np.array([x, WATER - .05, z]); bed = max(float(gy(x + a, z + b)) for a in (-.5, 0, .5) for b in (-.7, 0, .7))
    with Loose(M, "boat%d" % i, c, (0, 1, 0), "float", base=WATER, least=min(bed + .01 - c[1], 0.0)): rowboat(M, c, yaw, seed, tint=tint)


def low_wall(M, a, b, h=.80, t=.34, y0=0.0, seed=0, lie=False):
    """低石壁: field stones laid dry with a row of flat ones on top; runs along x or z."""
    (x0, z0), (x1, z1) = a, b
    if abs(x1 - x0) > abs(z1 - z0): f = south(x0, y0, z0 + t / 2); L = x1 - x0; wall(M, f, 0, L, -.1, h, course=.17, brick=.27, seed=seed, spread=.20, bulge=.05, bevel=.022); wall(M, west(x0, y0, z0 - t / 2), 0, t, -.1, h, course=.17, brick=.27, seed=seed + 1, spread=.2, bulge=.05, bevel=.022); slab_top(M, x0, x1, z0 - t / 2, z0 + t / 2, y0 + h + .08, .045, seed); M.solid(x0, y0 - .1, z0 - t / 2, x1, y0 + h, z0 + t / 2)
    else: f = west(x0 - t / 2, y0, z0); L = z1 - z0; wall(M, f, 0, L, -.1, h, course=.17, brick=.27, seed=seed, spread=.20, bulge=.05, bevel=.022); wall(M, south(x0 - t / 2, y0, z1), 0, t, -.1, h, course=.17, brick=.27, seed=seed + 1, spread=.2, bulge=.05, bevel=.022); slab_top(M, x0 - t / 2, x0 + t / 2, z0, z1, y0 + h + .08, .045, seed); M.solid(x0 - t / 2, y0 - .1, z0, x0 + t / 2, y0 + h, z1)


def buildings(M):
    bell_gate(M); tower(M); mill(M); strongroom(M); stone_gate(M); low_wall(M, (19.0, 11.5), (19.52, 11.5), y0=L1, seed=3); low_wall(M, (21.5, 11.5), (24.6, 11.5), y0=L1, seed=5)


# --- the town beyond the board --------------------------------------------------------------------------------------------------------------------------------------------
def town(M):
    SH = [GREEN, rgb("#7e4b38"), None, rgb("#5b7a80")]; lime = [PLASTER, PLASTER * [1, .975, .90], PLASTER * [1.0, .95, .84], PLASTER * [.97, .99, .97]]
    house(M, 24.05, 4.3, 27.7, 7.9, L1, 2, seed=5, g="world", ridge_="x", front="w", base="lime", shut=GREEN, sign=True, tag="", lime=lime[0])
    for i, (x0, z0, x1, z1, fl, rg, bs) in enumerate(((15.2, -5.8, 18.6, -2.6, 2, "z", "stone"), (19.4, -4.6, 23.3, -1.3, 2, "x", "timber"), (24.6, -2.4, 28.0, 1.4, 3, "z", "stone"), (28.6, 3.4, 32.2, 6.9, 2, "z", "lime"), (28.8, -3.4, 32.8, .2, 2, "x", "stone"), (24.6, 10.6, 28.4, 14.0, 2, "x", "timber"), (29.4, 10.4, 33.0, 13.8, 2, "z", "stone"), (33.4, 4.2, 37.4, 7.6, 2, "x", "timber"), (20.6, -10.0, 24.2, -6.6, 2, "z", "timber"), (25.2, -9.4, 29.4, -5.9, 3, "x", "stone"), (30.6, -9.8, 34.0, -5.6, 2, "z", "lime"), (16.2, -11.4, 19.6, -8.2, 2, "x", "lime"), (34.2, -2.4, 38.0, 1.2, 3, "z", "stone"), (38.6, 2.0, 42.6, 5.4, 2, "x", "stone"), (34.4, 11.2, 38.2, 14.4, 2, "x", "lime"), (26.0, -15.0, 30.0, -11.6, 2, "x", "timber"), (31.6, -15.4, 35.0, -11.6, 2, "z", "stone"), (39.0, -4.0, 42.4, -.2, 2, "z", "timber"))):
        y = max(gy((x0 + x1) / 2, z1 + .3), L1 - .1); house(M, x0, z0, x1, z1, y, fl, seed=i + 11, ridge_=rg, front="s" if i % 3 else "w", base=bs, lime=lime[i % 4], shut=SH[i % 4], dormer=i % 3 != 1, pitch=1.0 + .12 * (i % 3))
    church(M, 38.5, -11.5); [windmill(M, x, z, i, s) for i, (x, z, s) in enumerate(((30.5, -38.0, 1.35), (47.0, -29.0, 1.05), (-22.0, -24.0, .95)))]


def church(M, x, z, g="town"):
    """The parish church: a square tower with a tall red helm, a nave behind it."""
    y0 = gy(x, z + 2) - .2; w = 1.55
    for fr in (south(x - w, y0, z + w), west(x - w, y0, z - w)):
        wall(M, fr, 0, 2 * w, -.5, 8.6, course=.42, brick=.8, seed=60, g=g); [ledge(M, fr, -.05, 2 * w + .05, y, .10, .18, PALE, 1.0, g=g, shadow=False) for y in (3.0, 6.0, 8.6)]; [pane(M, fr, w + q, y, .5, h_, g=g, glow=1.0, sill=False, frame=PALE * .9) for q, y, h_ in ((0, 3.8, 1.0), (-.6, 6.6, 1.3), (.6, 6.6, 1.3))]
    quoin(M, x - w, z + w, -1, 1, y0, y0 + 8.6, h=.42, g=g); quoin(M, x + w, z + w, 1, 1, y0, y0 + 8.6, h=.42, g=g); M.solid(x - w, y0, z - w, x + w, y0 + 8.7, z + w, "shadefar"); hip(M, (x, z), 2 * w + .5, 2 * w + .5, y0 + 8.8, 5.6, seed=33, g=g, sides="sw", flare=.24); hip_body(M, (x, z), 2 * w, 2 * w, y0 + 9.2, 5.0, g="shadefar"); M.lathe("gold", (x, y0 + 14.3, z), [(0, .08), (.2, .22), (.4, .06), (1.1, .03)], GOLD, 7, g=g, shadow=False)
    house(M, x + w, z - 2.4, x + w + 8.0, z + 2.0, y0, 1, seed=14, pitch=1.15, chim=False, dormer=False, h0=4.0, base="stone", lime=STONE * .98)


def windmill(M, x, z, i=0, s=1.0, g="town", near=False):
    """風車: a tower of lime on a stone foot, a cap of shingles, four sails of canvas."""
    y0 = (gy(x, z) if not near else 0.0) - .1; h = 5.6 * s; c = (x, y0, z); g = "world" if near else g; M.lathe("plaster", c, np.array([(.9, 1.62), (2.4, 1.42), (4.2, 1.22), (5.6, 1.08)]) * s, PLASTER * .985, 16 if near else 12, g=g, shadow=False); dr = Drum(c, 1.74 * s, .06); q = np.pi * 1.74 * s; wall(M, dr, -q * .75, q * .42, -.4, .92 * s, course=.23 if near else .4, brick=.42 if near else .7, seed=44, g=g); M.cast(*cone(c, np.array([(0, 1.7), (5.6, 1.1), (6.6, 1.2), (7.9, .1)]) * s, 9), "shade" if near else "shadefar")
    M.lathe("trim", c, np.array([(.86, 1.74), (.98, 1.74)]) * s, PALE, 16 if near else 12, g=g, shadow=False); M.lathe("wood", c, np.array([(5.5, 1.10), (5.6, 1.26), (5.74, 1.26)]) * s, OAK, 16 if near else 12, g=g, shadow=False); M.lathe("tile", c, np.array([(5.70, 1.30), (6.3, 1.12), (7.0, .72), (7.5, .30), (7.72, .04)]) * s, CLAY * 1.02, 16 if near else 12, g=g, shadow=False); M.lathe("gold", (x, y0 + 7.68 * s, z), [(0, .05), (.12, .11), (.24, .03), (.5, .02)], BRASS, 7, g=g, shadow=False)
    f = lambda a, y: tangent(Drum(c, (1.62 - (y / s) * .098) * s), np.radians(a) * (1.62 - (y / s) * .098) * s); [pane(M, Frame(f(a, y).o + UP * y, f(a, y).r), 0, 0, .38, .52, g=g, d=.02, glow=.95) for a, y in ((-22, 2.3 * s), (18, 3.8 * s), (-60, 3.4 * s))]; fd = f(-14, 0); door(M, Frame(fd.o + UP * .12, fd.r), 0, .84, 1.5, GREEN, g=g, arch=True, d=.12, step=False)
    with Put(M, (x, y0 + 6.05 * s, z), -24):
        M.lathe("wood", (0, 0, 0), [(0, .13), (1.62 * s, .13)], OAK, 8, rot=rx(90), g=g)
        with Loose(M, "sails%d" % i, (0, 0, 1.5 * s), (0, 0, 1), "spin", speed=-.42 + .05 * i, wind=True): sails(M, (0, 0, 1.5 * s), 3.5 * s, .35 + i, g=g)


def far_land(M):
    """Villages, copses and hedgerows on the hills: next to no triangles, but in the right places."""
    r = np.random.default_rng(12); g = "far"

    def gab(x, z, w, d, h, y, rx_=True, wallc=PLASTER):
        s = south(x - w / 2, y, z + d / 2); q = west(x - w / 2, y, z - d / 2); o = .10 * d; M.plate("plaster", s, [(0, -1), (w, -1), (w, h), (0, h)] if rx_ else [(0, -1), (w, -1), (w, h), (w / 2, h + w * .52), (0, h)], 0, wallc * r.uniform(.88, 1.04), g=g); M.plate("plaster", q, [(0, -1), (d, -1), (d, h), (d / 2, h + d * .52), (0, h)] if rx_ else [(0, -1), (d, -1), (d, h), (0, h)], 0, wallc * r.uniform(.70, .86), g=g); c = CLAY * r.uniform(.86, 1.14) * [1, r.uniform(.92, 1.12), 1]
        P = np.array([(x - w / 2 - o, y + h - o * .52, z + d / 2 + o), (x + w / 2 + o, y + h - o * .52, z + d / 2 + o), (x + w / 2 + o, y + h + d * .52, z), (x - w / 2 - o, y + h + d * .52, z)]) if rx_ else np.array([(x - w / 2 - o, y + h - o * .52, z - d / 2 - o), (x - w / 2 - o, y + h - o * .52, z + d / 2 + o), (x, y + h + w * .52, z + d / 2 + o), (x, y + h + w * .52, z - d / 2 - o)]); n = np.cross(P[1] - P[0], P[2] - P[0]); M.add("tile", P, np.repeat(unit(n * np.sign(n[1]))[None], 4, 0), P[:, [0, 2]], [[0, 1, 2], [0, 2, 3]], c, 0.0, g)
        oak = OAK * r.uniform(.85, 1.15); near_ = np.hypot(x - 12, z - 8) < 58
        for f, l, gable in ((s, w, not rx_), (q, d, rx_)) if near_ else (): t_ = lambda a, b, c_, e: M.plate("wood", f, [(a, b), (c_, b), (c_, e), (a, e)], .04, oak, g=g); [t_(0, yy, l, yy + .22) for yy in (.55, h * .52, h - .2)]; [t_(xx - .10, .5, xx + .10, h) for xx in np.linspace(.10, l - .10, max(3, int(l / 1.5)))]; [M.plate("wood", f, [(a, h * .54), (a + .2, h * .54), (b + .1, h - .2), (b - .1, h - .2)], .04, oak, g=g) for a, b in ((.3, 1.2), (l - .5, l - 1.2))]; (t_(l / 2 - .1, h, l / 2 + .1, h + l * .46), t_(l * .22, h + l * .2, l * .78, h + l * .2 + .2)) if gable else None
        for f, l in ((s, w), (q, d)): [M.plate("lattice", f, np.array([(-.3, 0), (.3, 0), (.3, .8), (-.3, .8)]) + [(i + .5) * l / max(1, int(l / 2)), h * .40], 0, rgb("#d9d2bd"), .05, mask=.9, g=g, exact=True) for i in range(max(1, int(l / 2))) if r.random() < .8]
    for cx, cz, n, R_ in ((-8, -34, 7, 9), (52, -14, 10, 12), (16, -56, 8, 10), (62, -50, 9, 13), (-30, -14, 6, 9), (-24, -72, 8, 13), (34, -92, 9, 15), (98, -40, 9, 16), (0, -130, 10, 20), (80, -140, 10, 22), (150, -90, 10, 24), (-60, -120, 9, 20), (30, -210, 10, 26), (120, -220, 10, 30)):
        spots = []
        for _ in range(200):
            a, q = r.uniform(0, 6.28), R_ * r.random() ** .5; x, z = cx + np.cos(a) * q, cz + np.sin(a) * q * .8
            if len(spots) < n and all(np.hypot(x - p[0], z - p[1]) > 5.2 for p in spots) and land.shore(x, z) > 3 and land.crop(np.array(x), np.array(z)) == 0: spots.append((x, z))
        for k, (x, z) in enumerate(sorted(spots, key=lambda p: p[1])): gab(x, z, r.uniform(3.8, 6.4), r.uniform(3.6, 4.8), r.uniform(2.8, 4.2), gy(x, z), r.random() < .6)
        if n > 8: x, z = cx + 2, cz - 2; y = gy(x, z); [M.plate("stone", f, [(0, -1), (3, -1), (3, 9), (0, 9)], 0, STONE * k, g=g) for f, k in ((south(x - 1.5, y, z + 1.5), 1.0), (west(x - 1.5, y, z - 1.5), .76))]; M.lathe("tile", (x, y + 9, z), [(0, 2.3), (.9, 1.5), (6.0, .05)], CLAY, 4, g=g, phase=np.pi / 4, sharp=True)


# --- furniture of the board -----------------------------------------------------------------------------------------------------------------------------------------------------------
def furniture(M):
    for t in ((16, 6), (23, 6)): STANDS[t] = (.52, .60)
    lit = lambda p, e=1.55, r_=5.0: lamps(p, e, r_, .075)
    for x, z, yaw, two in ((5.24, 7.72, 0, 0), (18.62, 7.60, 180, 0), (1.06, 7.84, 0, 0), (19.30, 10.30, 0, 0), (23.72, 7.96, 180, 0), (15.30, 7.24, 0, 0), (4.92, 4.10, 180, 0), (22.66, 4.76, 180, 0)): lit(street_lamp(M, (x, gy(x, z) - .02, z), 2.05, yaw, two))
    for x in (8.45, 15.55): y = float(land.deck(x)); M.box("trim", (x, y + .24, ZS + .02), (.40, .66, .40), tone(PALE, .04), bevel=.03); lit(street_lamp(M, (x, y + .50, ZS + .02), 1.62, 0 if x < 12 else 180), 1.6)
    lamps(fire_basket(M, (19.42, L1 + land.PAVED, 9.52), 1.05, 1.0, 1), 3.2, 6.0, .20); lamps(fire_basket(M, (1.30, L2 + land.PAVED, 5.62), 1.0, .95, 2), 3.0, 5.6, .20); STANDS[(19, 9)] = (.62, .36); STANDS[(1, 5)] = (.66, .40); STANDS[(18, 7)] = (.40, .50); STANDS[(4, 4)] = (.42, .62)
    well(M, (22.5, L1 + land.PAVED, 10.5), 1); pole_banner(M, (15.42, L1 + land.PAVED, 7.70), 2.9, .56, 1.6); [pole_banner(M, (x, gy(x, z) - .02, z), 2.9, .58, 1.7, seed=i) for i, (x, z) in enumerate(((-.62, 7.62), (-.62, 10.42)))]
    # the meadow, the fords, the river
    jetty(M, 6.4, 8.55, 11.72, 12.62, .28, -1.0, 3, along="x"); afloat(M, 0, 9.42, 12.42, 62, 1, GREEN); afloat(M, 1, 13.2, -3.2, 80, 2, OCHRE); M.tube("straw", [(8.42, .52, 11.84), (8.7, .12, 11.9), (9.0, -.05, 11.78)], .012, ROPE, 5, shadow=False)
    haystack(M, (-1.9, gy(-1.9, 9.0 + 13.6), 22.8), 1.0, 1); hay_wagon(M, (25.6, gy(25.6, 16.4), 16.6), 78, 2); hay_wagon(M, (-3.4, gy(-3.4, 8.9) - .02, 8.75), 4, 5); haystack(M, (27.8, gy(27.8, 18.6), 18.6), 1.05, 3); haystack(M, (30.2, gy(30.2, 17.4), 17.4), .9, 4)
    wattle(M, (-.05, 0, 10.62), (-4.2, 0, 11.1), 1, .60, on_ground); wattle(M, (24.35, 0, 12.1), (24.45, 0, 15.2), 2, .60, on_ground); rail_fence(M, (5.14, 0, 18.1), (5.0, 0, 23.0), 1, .70, on_ground); rail_fence(M, (19.2, 0, 18.4), (19.4, 0, 23.0), 2, .70, on_ground); rail_fence(M, (-.1, 0, -.2), (6.6, 0, -.35), 3, .70, on_ground); rail_fence(M, (-.1, 0, -.2), (-1.4, 0, 4.4), 4, .70, on_ground); field_gate(M, (21.0, gy(20.9, 21.8), 21.9), 4)
    low_wall(M, (18.0, -.9), (19.2, -.9), .7, .34, gy(18.4, -.6), 7); bench(M, (17.35, gy(17.35, -.55), -.42), 0, 1.1, 1); flour_sacks(M, (17.62, L1 + land.PAVED, 6.30), 0, 3); flower_tub(M, (15.32, L1 + land.PAVED, 6.26), .40, 1); flower_tub(M, (23.78, L1 + land.PAVED, 4.78), .42, 2)


# --- plants -------------------------------------------------------------------------------------------------------------------------------------------------------------------------
LINDENS = [(1.5, .5, 5.6, 1, 1.0), (7.5, 17.5, 3.1, 4, 1.05), (16.5, 17.5, 3.0, 5, 1.05), (22.5, 17.5, 3.0, 6, 1.0), (18.55, -2.0, 6.4, 2, 1.05), (-2.6, 2.6, 6.2, 7, 1.0), (-4.6, 6.0, 5.4, 8, 1.0), (26.2, 19.2, 5.6, 9, 1.0), (6.6, -2.6, 5.2, 10, 1.0), (-6.5, 16.5, 5.6, 11, 1.0), (24.6, 9.4 + 18, 5.0, 12, 1.0), (19.6, 25.2, 5.0, 13, 1.0)]


def plants(M):
    r = np.random.default_rng(21)
    for x, z, h, s, w in LINDENS: linden(M, (x, gy(x, z) - .05, z), h, s, w, near=-5 < x < 27 and -4 < z < 21)
    for i, (x, z, h) in enumerate(((-7.5, 7.4, 8.5), (-10.5, 8.6, 9.2), (-13.6, 9.7, 8.8), (-16.8, 10.9, 9.4), (-7.0, 11.6, 8.6), (-10.2, 12.6, 9.0))): poplar(M, (x, gy(x, z) - .05, z), h, i, near=False)
    hedge(M, (-.4, 0, 5.4), (-1.6, 0, 6.6), .75, .5, 1, ground=land.surface); hedge(M, (24.25, 0, 16.0), (24.4, 0, 18.4), .80, .5, 2, ground=land.surface, bloom=True); hedge(M, (5.4, 0, -.9), (2.6, 0, -1.2), .9, .6, 3, ground=land.surface, bloom=True); hedge(M, (15.2, 0, -1.9), (17.0, 0, -2.0), .7, .5, 4, ground=land.surface)
    for i, (x, z, s, k) in enumerate(((6.72, 6.62, .62, 0), (-.5, 1.4, .8, 1), (6.7, .5, .7, 0), (15.45, .30, .55, 2), (18.78, 13.35, .60, 1), (18.72, 16.4, .55, 0), (5.35, 10.55, .50, 2), (15.7, 10.55, .5, 0), (23.9, 13.4, .5, 1), (-1.4, 10.2, .7, 2), (20.9, 18.5, .7, 0), (6.4, 19.4, .8, 1), (18.2, 19.6, .8, 2))): shrub(M, (x, gy(x, z) - .03, z), s, i, col=WHITE_ * [1, 1, 1])
    X, Z = r.uniform(-9, 30, 5200), r.uniform(-6, 24, 5200); sy = np.array([sym(int(np.floor(x)), int(np.floor(z))) for x, z in zip(X, Z)]); s = land.shore(X, Z); wall_ = (np.abs(Z - 7.0) < .25) & (X < 7.2) | (np.abs(Z - 10.0) < .3) & (X < 8) | (np.abs(X - 19.0) < .25) & (Z > 10); on = np.isin(sy, list(" 02v~,g-L")) & (land.way(X, Z) < .22) & (land.crop(X, Z) == 0) & (s > .10) & ~wall_ & ~((X > 15) & (X < 33) & (Z > -8) & (Z < 12) & ~np.isin(sy, list("v0"))) & ((sy == " ") & (r.random(5200) < .55) | (sy != " ") & (r.random(5200) < .85)); X, Z, s, sy = X[on], Z[on], s[on], sy[on]; edge = (sy != " ")
    qx, qz = X - np.floor(X), Z - np.floor(Z); mid_ = edge & (np.maximum(np.abs(qx - .5), np.abs(qz - .5)) < .34); keep = ~mid_ | (r.random(len(X)) < .16); X, Z, s, edge = X[keep], Z[keep], s[keep], edge[keep]; Y = land.surface(X, Z); patch = fbm(flat(X, Z, .33), 2, 77)
    for x, y, z, s_, e, p in zip(X, Y, Z, s, edge, patch):                          # grass in tufts, flowers in drifts, rushes along the water
        q = r.random()
        if s_ < .55 and q < .55: blades(M, (x, y - .05, z), r.uniform(.42, .68) * (.8 if e else 1), "reed", WHITE_, n=2, aspect=2.0)
        elif p > .60 and q < .62: blades(M, (x, y - .03, z), r.uniform(.26, .36), "flower", WHITE_ * 1.05, n=1, k=int(p * 60) % 5)
        elif q < .22 and not e: blades(M, (x, y - .03, z), r.uniform(.40, .62), "tall", WHITE_, n=2)
        else: blades(M, (x, y - .03, z), r.uniform(.20, .36), "grass", WHITE_ * [1.04, 1.02, .9], n=1)
    for i, (x, z, s) in enumerate(((8.25, 11.0, .42), (8.6, 10.7, .30), (15.35, 10.8, .46), (15.0, 11.3, .30), (8.9, 16.4, .40), (15.2, 16.7, .46), (15.55, 16.2, .28), (10.75, 12.15, .34), (13.35, 13.95, .32), (7.35, 5.7, .52), (7.6, 4.9, .36), (7.4, 2.4, .60), (7.75, 1.7, .34), (7.3, -.5, .5), (12.9, 17.6, .42), (10.6, 18.2, .55), (9.7, 18.9, .4), (14.6, 19.2, .6), (8.5, 20.4, .7), (15.8, 20.6, .7), (5.6, 14.0, .0))):
        if s: y = gy(x, z); (POSTS.append((x, z, s * .55)) if 7.6 < x < 16.4 and y < 0 and y + s * .5 > WATER and (x, z, s * .55) not in POSTS else None); M.rock((x, y + s * .16, z), (s * r.uniform(1.0, 1.4), s * r.uniform(.8, 1.05), s * r.uniform(.9, 1.2)), tone((STONE * .92, DARKSTONE)[i % 2], .08), sub=3 if s > .5 else 2, cuts=8)
    [POSTS.append((x, 14.6, .22)) for x in (9.35, 10.1, 10.95, 11.75, 12.6, 13.4, 14.25) if (x, 14.6, .22) not in POSTS]
    for i, (x, z) in enumerate(((9.35, 14.35), (10.1, 14.75), (10.95, 14.4), (11.75, 14.85), (12.6, 14.45), (13.4, 14.8), (14.25, 14.5))): M.rock((x, WATER - .02, z), (.52, .24, .44), tone(DARKSTONE * 1.05, .08), sub=2, top=WATER + .05, cuts=5)      # stepping stones
    # the middle distance: whole trees with fewer leaves, then cards
    pts, X, Z = [], r.uniform(-48, 80, 9000), r.uniform(-60, 44, 9000); s = land.shore(X, Z); built = (X > 14) & (X < 44) & (Z > -17) & (Z < 16); rows_ = np.zeros(9000, bool)
    for _, P, _ in land.FIELDS: rows_ |= np.abs(land.rim(P, X, Z) + .9) < .7
    copse = fbm(flat(X, Z, .055), 3, 88) > .585; on = (s > 1.4) & ~((X > -8.5) & (X < 30) & (Z > -5) & (Z < 24)) & ~built & (land.crop(X, Z) == 0) & (land.way(X, Z) < .1) & (land.near(land.ROAD, X, Z) > 2.4) & (land.near(land.ROAD_E, X, Z) > 2.6) & (copse | rows_ & (r.random(9000) < .8) | (s < 4) & (r.random(9000) < .5)) & (np.hypot(X - 8.4, Z + 23.5) > 6) & (np.hypot(X - 47, Z + 29) > 6); X, Z = X[on], Z[on]; keep = []
    for i in range(len(X)):
        if len(keep) < 700 and (not keep or ((X[keep] - X[i]) ** 2 + (Z[keep] - Z[i]) ** 2).min() > 3.0): keep.append(i)
    X, Z = X[keep], Z[keep]; Y = land.wild(X, Z)
    for i, (x, y, z) in enumerate(zip(X, Y, Z)):
        d = np.hypot(x - 12, z - 8); h = r.uniform(3.2, 6.4)
        if d < 26 and i % 2: linden(M, (x, y - .1, z), h, i + 200, 1.0, near=False)
        else: pts.append((x, y - .15, z, h * 1.05))
    P = np.array(pts); forest(M, P[:, :3], P[:, 3], 1)
    x, z = r.uniform(-240, 340, 60000), r.uniform(-560, 60, 60000); s = land.shore(x, z); d = np.hypot(x - 12, z - 8); near_ = (x > -48) & (x < 80) & (z > -60) & (z < 44); thick = fbm(flat(x, z, .030), 3, 88); edge = np.zeros(60000, bool)
    for _, P, _ in land.FIELDS: edge |= np.abs(land.rim(P, x, z) + 1.2) < 1.3
    keep = ~near_ & (s > 2) & (land.crop(x, z) == 0) & ((thick > .565) & (r.random(60000) < .8) | edge & (r.random(60000) < .55)) & (r.random(60000) < np.clip(90 / d, .22, 1.0)); x, z, d = x[keep][:5200], z[keep][:5200], d[keep][:5200]; y = np.maximum(land.wild(x, z), 0); forest(M, np.stack([x, y - .3, z], 1), r.uniform(5, 8.5, len(x)) * (1 + np.clip(d - 120, 0, 400) / 420), 2, stretch=1.0)
    for i, (_, P, _) in enumerate(land.FIELDS[2:16]):                               # hedgerows round the fields nearby
        for a, b in zip(P, P[1:] + P[:1]):
            L = np.hypot(b[0] - a[0], b[1] - a[1]); t = (np.arange(int(L / 1.9)) + .5) / max(1, int(L / 1.9)); q = np.array(a) + (np.array(b) - a) * t[:, None]; o = unit(np.array([b[1] - a[1], a[0] - b[0]], float)); q = q + o * .8 * (1 if land.rim(P, *(q.mean(0) + o * .8)) < 0 else -1); ok = (r.random(len(q)) < .72) & (land.shore(q[:, 0], q[:, 1]) > 1.5) & (land.way(q[:, 0], q[:, 1]) < .2) & (land.outside(q[:, 0], q[:, 1]) > 4.5); q = q[ok]
            if len(q): forest(M, np.stack([q[:, 0], land.wild(q[:, 0], q[:, 1]) - .06, q[:, 1]], 1), r.uniform(.95, 1.35, len(q)), i + 5, name="row", stretch=3.0)


# --- the wheat that is made of stalks -----------------------------------------------------------------------------------------------------------------------------------------------------
def wheat_spots(seed=3, dens=11.0):
    """Feet of all wheat cards near the board: x, y, z, size, tile that decides whether it burns (or -1), cell of the drawing, turn."""
    r = np.random.default_rng(seed); out = []
    for i in range(3):
        P = np.asarray(land.FIELDS[i][1], float); lo, hi = P.min(0), P.max(0); a = np.radians(land.FIELDS[i][2]); n = int((hi - lo).prod() * (dens if i < 2 else 5.0)); x, z = r.uniform(lo[0], hi[0], n), r.uniform(lo[1], hi[1], n); u = -x * np.sin(a) + z * np.cos(a); u2 = np.round(u / .26) * .26; x, z = x - (u2 - u) * np.sin(a) * .75, z + (u2 - u) * np.cos(a) * .75; ok = (land.rim(P, x, z) > .06) & (land.crop(x, z) == i + 1)
        x, z = x[ok], z[ok]; out.append(np.stack([x, land.surface(x, z), z, r.uniform(.84, 1.08, len(x)) * (.94 + .16 * fbm(flat(x, z, .5), 2, 5)), np.full(len(x), float(i)), r.integers(0, 5, len(x)), np.radians(r.uniform(-34, 34, len(x)))], 1))
    return np.concatenate(out)


def living(M):
    """Cards on which shaders/flame and shaders/smoke draw fire and smoke. COLOR = number of the piece, size, 0."""
    for i, (p, s) in enumerate(FLAMES): w, h = .62 * s, 1.0 * s; q = np.array([p - RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 + UP * h, p - RIGHT * w / 2 + UP * h]) + BACK * .05 * s; M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "flame", raw=True)
    for i, (p, s) in enumerate(SMOKES):
        n = 9; t = np.linspace(0, 1, n); h = 3.8 * s; w = (.13 + .72 * t ** .8) * s; c = p + np.outer(t * h, UP) + np.outer(t ** 1.7 * 1.9 * s, RIGHT) ; q = np.concatenate([c - RIGHT * w[:, None], c + RIGHT * w[:, None]]); k = np.arange(n - 1); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t], 1), np.stack([0 * t + 1, t], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "smoke", raw=True)


def build(only=None):
    [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES)]; M = Kit()
    for f in (ground, crops, terraces, bridge, buildings, town, far_land, furniture, plants, living):
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time, sys
    t = time.time(); [q.clear() for q in (FIRES, LAMPS)]; M = Kit()
    for f in (ground, crops, terraces, bridge, buildings, town, far_land, furniture, plants, living): a = time.time(); n0 = sum(len(p[5]) for v in M.parts.values() for p in v); f(M); print("%-10s %7d triangles %5.1f s" % (f.__name__, sum(len(p[5]) for v in M.parts.values() for p in v) - n0, time.time() - a), flush=True)
    n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, len(FLAMES), len(SMOKES), len(LAMPS), len(FIRES), list(MOVES)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])]); print("wheat", len(wheat_spots()))
