"""跳ね橋と灯台の港: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Only the sides the fixed camera can see are worked out (it looks north-north-east): south, west and top. Everything on the board stands on
tiles nobody can enter, on the borders between tiles, or above the heads; goods stand together in blocks, the paving stays empty."""
import numpy as np
import port
from port import *
from board import *
import land
from land import ST, WATER

L1, L2 = 1 * E, 2 * E
STANDS = {}                                   # tile -> where the feet go inside it, when something shares the tile
# what stands in the water, for foam: discs (x, z, radius) and walls (x, z, x, z)
POSTS = [(6.7, 15.0, 17.2, 15.0, 1.12), (7.0, 7.9, 8.0, 7.9, .0), (8.0, 7.9, 8.0, 10.1, .0), (7.0, 10.1, 8.0, 10.1, .0)] + [(x, z, .10) for x in (3.13, 4.87) for z in (14.13, 15.38, 16.62)] + [(x, z, .10) for x in (3.13, 4.37, 5.62, 6.88, 8.12, 9.87) for z in (17.13, 17.87)] + [(6.1, 13.7, .12), (18.6, 13.75, .12), (24.6, 13.75, .12), (7.7, .8, .12), (7.7, 5.2, .12)]


def posts(x, z):
    """Metres to the nearest thing that stands in the water."""
    d = np.full(np.shape(x), 9.0)
    for p in POSTS: d = np.minimum(d, np.hypot(x - p[0], z - p[1]) - p[2]) if len(p) == 3 else np.minimum(d, land.near([p[:2], p[2:4]], x, z) - p[4])
    return np.maximum(d, 0)


def gy(x, z): return float(land.surface(x, z))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))
def on_ground(p): return gy(p[0], p[2])


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
PAVED_ = lambda x, z: (x > -4) & (x < 7) & (z > 6) & (z < 13) | (x > 11) & (x < 29) & (z > 5.9) & (z < 13) | (x > 11) & (x < 24) & (z > -.4) & (z < 6) | (x > 11) & (x < 13) & (z > -24) & (z < 0) | (x > 0) & (x < 5) & (z > 0) & (z < 5) | (x > 3) & (x < 5) & (z > 4.5) & (z < 6.5)


def soil_sheet(M, xs, zs, f, g, skip=None, sink=None, e=None):
    """A piece of the height field. COLOR = tint, mask = how bare it is (rock, sand, paving seen from afar) instead of scrub."""
    X, Z = np.meshgrid(xs, zs); Y = f(X, Z) - (0 if sink is None else sink(X, Z)); N = land.normal(f, X, Z, e or max(.09, (xs[1] - xs[0]) * .6)); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2
    if skip is not None: a = a[~skip(mx, mz)]
    if not len(a): return
    turn = np.abs(Y.ravel()[a] - Y.ravel()[a + c + 1]) > np.abs(Y.ravel()[a + 1] - Y.ravel()[a + c]); p, q = a[~turn], a[turn]; F = np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)]); used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]; x, z = P[:, 0], P[:, 2]
    v = fbm(flat(x, z, .10), 3, 32)[:, None]; T = land.SCRUB * (.86 + .28 * v) * (1 + (fbm(flat(x, z, .045), 2, 35)[:, None] - .5) * [.40, .05, -.30]); s = land.shore(x, z); r = land.rock(x, z); y = P[:, 1]; n = N.reshape(-1, 3)[used]; patch = fbm(flat(x, z, .42), 3, 71); d0 = np.hypot(x - 12, z - 8)
    bare = np.maximum(ST(patch, .44, .56) * (r > 0), ST(1.5 - np.abs(s), 0, 1)); bare = np.maximum(bare, 1 - ST(n[:, 1], .72, .90)); C = land.CHALK * (.90 + .16 * v)
    street = (land.rim(land.TOWN, x, z) > 0) & (r <= 0) & (d0 < 46); green = fbm(flat(x, z, .11), 2, 73) > .56; C = np.where((street & ~green)[:, None], PAVE * (.90 + .12 * v), C); bare = np.where(street & ~green, 1.0, bare); C = np.where((s < .1)[:, None], land.SAND * (.90 + .16 * v), C); bare = np.where(s < .1, 1.0, bare)
    M.add("soil", P, n, P[:, [0, 2]] * 0, inv.reshape(-1, 3), np.clip(T * (1 - bare[:, None]) + C * bare[:, None], 0, 1), bare, g, raw=True, shadow=False)


def ground(M):
    """Everything that is rock, scrub, sand: on land and under the water, as far down as one can see."""
    deep = lambda x, z: (land.wild(x, z) < -3.3); wall_ = lambda x, z: PAVED_(x, z)
    xs = grid((-13, -6, .36), (-6, 7.4, .20), (7.4, 34, .36), (7, 7, 1), (6.96, 7.04, .08), (11, 11, 1), (10.96, 11.04, .08), (24, 24, 1), (13, 13, 1)); zs = grid((-9, -5, .36), (-5, 7, .20), (7, 30, .36), (13, 13, 1), (12.96, 13.04, .08), (6, 6, 1), (0, 0, 1))
    soil_sheet(M, xs, zs, land.wild, "field", lambda x, z: wall_(x, z) | deep(x, z)); soil_sheet(M, grid((4, 10.9, .5), (10.96, 11.04, .08)), grid((-26, -9, .6), (-9, -9, 1)), land.wild, "field", lambda x, z: (x > 11) | deep(x, z))
    inner = lambda x, z: (x > -12.4) & (x < 33.4) & (z > -8.4) & (z < 29.4); drown = lambda x, z: land.shore(x, z) < -2.2
    soil_sheet(M, grid((-60, 90, .9)), grid((-72, 40, .9)), land.wild, "field", lambda x, z: inner(x, z) | drown(x, z) | (x > 4.2) & (x < 13) & (z > -25.8) & (z < 0), lambda x, z: .05 * ((x > -13) & (x < 34) & (z > -9) & (z < 30)))
    soil_sheet(M, np.arange(-260, 300, 4.0), np.arange(-330, 80, 4.0), land.wild, "fieldfar", lambda x, z: (x > -57) & (x < 87) & (z > -69) & (z < 37) | (land.shore(x, z) < -6), lambda x, z: .12 + 0 * x); soil_sheet(M, np.arange(-560, 900, 18.0), np.arange(-900, 90, 18.0), land.wild, "fieldfar", lambda x, z: (x > -250) & (x < 290) & (z > -320) | (land.shore(x, z) < -24), lambda x, z: .8 + 0 * x)


# --- quays, terraces, stairs, paving ------------------------------------------------------------------------------------------------------------------
def slab_top(M, x0, x1, z0, z1, y, out=.05, seed=0, h=.10, base=PALE):
    """Cap stones on a wall, along its longer side."""
    r = np.random.default_rng(seed + 60); along = x1 - x0 > z1 - z0; L = max(x1 - x0, z1 - z0); n = max(1, int(round(L / .72))); e = np.linspace(0, L, n + 1); e[1:-1] += r.uniform(-.08, .08, n - 1)
    for a, b in zip(e[:-1], e[1:]): c, s = ((x0 + (a + b) / 2, (z0 + z1) / 2), (b - a - .008, z1 - z0 + 2 * out)) if along else (((x0 + x1) / 2, z0 + (a + b) / 2), (x1 - x0 + 2 * out, b - a - .008)); M.box("trim", (c[0], y - h / 2, c[1]), (s[0], h, s[1]), tone(base, .05, .012), bevel=.018, jit=.004, chip=.10, shadow=False)


def terrace(M, fr, s0, s1, y0, y1, n, seed=0, g="world"):
    """The wall that carries the upper town: blind arches with lime in them between piers of stone, cap stones."""
    p = (s1 - s0) / n; H_ = y1 - y0; hw = p / 2 - .16; A = [Arch(s0 + (i + .5) * p, hw, y0 + .42, y0 + .42 + min(hw, H_ - .62), y0 - .1) for i in range(n)]
    wall(M, fr, s0, s1, y0 - .1, y1 - .10, course=.235, brick=.46, holes=A, seed=seed, spread=.10, bulge=.022, g=g, back=False); plaster(M, fr, s0, s1, y0 - .1, y1 - .1, (), g, tint=PLASTER * .90, d=-.07, seed=seed); [ring(M, fr, a, .10, d0=-.03, d1=.035, step=.17, foot=False, seed=seed + i, bevel=.008, g=g) for i, a in enumerate(A)]; coping(M, fr, s0, s1, y1 + .03, seed, out=.07, back=.32); M.solid(*(lambda a, b: (min(a[0], b[0]), y0, min(a[2], b[2]), max(a[0], b[0]) + .001, y1, max(a[2], b[2]) + .001))(fr(np.array(s0), np.array(0.), np.array(-.02)), fr(np.array(s1), np.array(0.), np.array(-.5))))


def flight(M, x0, x1, z0, z1, lo, hi, seed=1, n=5):
    """Stairs between cheeks of dressed stone with a ball on each post."""
    stairs(M, x0, x1, z0, z1, lo, hi, n, seed=seed)
    for x in (x0 - .11, x1 + .11): M.box("trim", (x, (lo + hi) / 2 + .03, (z0 + z1) / 2 + .02), (.22, hi - lo + .10, z1 - z0 + .02), tone(PALE, .04), bevel=.022, jit=.005); M.box("trim", (x, lo + .34, z1 + .05), (.30, .72, .28), tone(PALE, .04), bevel=.03); M.lathe("trim", (x, lo + .70, z1 + .05), [(0, .10), (.04, .15), (.14, .165), (.24, .13), (.30, .04)], tone(PALE, .04), 11)


def quays(M):
    quay_wall(M, west(11.0, 0, -24.0), 0, 37.0, L1, seed=1); quay_wall(M, south(11.0, 0, 13.0), 0, 29.0, L1, seed=2); quay_wall(M, south(-4.0, 0, 13.0), 0, 7.0, L1, seed=3); quay_wall(M, south(-4.0, 0, 13.0), 8.9, 11.02, L1, seed=5, rings=False, fenders=False); quay_wall(M, west(-4.0, 0, 6.2), 0, 6.8, L1, seed=4); slab_top(M, 6.62, 7.04, 6.0, 7.86, L1 + .01, 0, 5, .17); slab_top(M, 6.62, 7.04, 10.14, 13.0, L1 + .01, 0, 6, .17)
    M.solid(11.02, -1.8, -24, 12, L1 - .02, 12.98); M.solid(11.02, -1.8, 12, 40, L1 - .02, 12.98); M.solid(-3.98, -1.8, 6, 6.98, L1 - .02, 12.98)
    terrace(M, south(13.0, 0, 6.0), 0.02, 3.78, L1, L2, 3, 1); terrace(M, south(13.0, 0, 6.0), 6.22, 13.4, L1, L2, 5, 2); terrace(M, west(13.0, 0, -24.0), 0, 30.0, L1, L2, 20, 3); flight(M, 17, 19, 5, 6, L1, L2, 1); flight(M, 3, 5, 5, 6, L1, L2, 2); stairs(M, 3, 5, 13, 14, .02, L1, 5, seed=3); [M.box("trim", (x, .42, 13.5), (.22, 1.16, 1.04), tone(PALE, .04), bevel=.022, jit=.005) for x in (2.89, 5.11)]
    calm = PAVE * 1.01; sk = lambda *s: lambda x, z: sym(x, z) not in s[0]
    paving(M, 0, 5, 0, 5, L2 + land.PAVED, calm * 1.02, skip=sk("2"), spread=.045); paving(M, 13, 24, 0, 6, L2 + land.PAVED, calm, skip=lambda x, z: sym(x, z) not in "2" and not (x in (20, 22) and z == 3), spread=.045); paving(M, -4, 7, 6, 13, L1 + land.PAVED, calm * .99, skip=lambda x, z: sym(x, z) not in "=n" and x >= 0, spread=.045); paving(M, 11, 29, 6, 13, L1 + land.PAVED, calm * .99, skip=lambda x, z: x < 24 and sym(x, z) not in "=fmFCc" , spread=.045); paving(M, 11, 13, -20, 6, L1 + land.PAVED, calm * .99, spread=.045); paving(M, 7, 8, 8, 10, L1 + land.PAVED, calm, spread=.045)
    [M.box("stone", ((a + b) / 2, y + land.PAVED - .05, (c + d) / 2), (b - a, .02, d - c), MORTAR * .86, bevel=0, g="flat", shadow=False) for a, b, c, d, y in ((0, 5, 0, 5, L2), (13, 24, 0, 5, L2), (13, 17, 5, 6, L2), (19, 24, 5, 6, L2), (-4, 7, 6, 13, L1), (11, 29, 6, 13, L1), (11, 13, -24, 6, L1), (7, 8, 8, 10, L1))]


def crossing(M):
    """The drawbridge with its winches, the ship, the pier, the plank and the gangway."""
    with Put(M, (8.0, 0, 9.0)): abutment(M)
    with Put(M, (11.0, 0, 9.0)): drawbridge(M)
    ship(M); pier(M, 3, 5, 14, 17, along="z", seed=1); pier(M, 3, 10, 17, 18, along="x", seed=2)
    with Put(M, (9.5, 0, 16.0)): gangway(M)
    with Put(M, (13.5, 0, 14.0)): plank(M)
    winch(M, (6.30, L1 + land.PAVED, 10.62), 0, "winch_w"); winch(M, (11.66, L1 + land.PAVED, 10.72), 0, "winch_e"); STANDS[(6, 10)] = (.66, .36); STANDS[(11, 10)] = (.52, .34)
    cleat_post(M, (14.86, L1 + land.PAVED, 12.74), 0, "cleat_q"); cleat_post(M, (14.12, L1 + .03, 14.22), 0, "cleat_d"); STANDS[(14, 12)] = (.40, .42); STANDS[(14, 14)] = (.58, .62)
    [mooring(M, x, z, seed=i) for i, (x, z) in enumerate(((6.1, 13.7), (18.6, 13.75), (24.6, 13.75), (7.7, .8), (7.7, 5.2)))]


# --- the houses on the board -------------------------------------------------------------------------------------------------------------------------------------
def buildings(M):
    lighthouse(M, (1.5, L2, 1.5)); hall(M, 13.0, 0.0, L2); warehouse(M, 0.0, 8.0, L1)
    villa(M, 20.06, 2.06, 21.98, 3.94, L2, 2, 7, tag="house.", h0=1.94, h1=1.52, shut=JADE, door_=("s", .72), quoins=False, chim=False, roof_="hip", seen=dict(w=(0, 1.88))); villa(M, 21.98, 2.26, 22.94, 3.80, L2, 1, 8, tag="house.", h0=2.10, shut=SKYBLUE, roof_="s", chim=False, sides="s", boxes=True)
    M.tag = "house."; with_ = south(20.06, L2, 3.94); awning_wall(M, with_, 1.46, .74, 1.62, "blue", 3, .62); M.tag = ""


# --- the town beyond the board --------------------------------------------------------------------------------------------------------------------------------------------
LIMES = [PLASTER, PLASTER * [1, .985, .95], PLASTER * [1.0, .97, .91], PLASTER * [.98, .995, .99]]
SHUTS = [JADE, SKYBLUE, rgb("#8a5a3c"), JADE * 1.1, OCHRE * .9]


def row(M, x0, z0, widths, depth, floors, seed, g="town", y=None, gap=(), doors=True, face="s"):
    """A row of houses, wall to wall. widths along x (face s) or along z (face w); each one a little higher or lower than its neighbour."""
    a = 0.0
    for i, (w, f) in enumerate(zip(widths, floors)):
        k = seed * 7 + i
        if f:
            X0, Z0, X1, Z1 = (x0 + a, z0 - depth, x0 + a + w, z0) if face == "s" else (x0, z0 + a, x0 + depth, z0 + a + w); yy = y if y is not None else max(gy(X0 + w / 2 if face == "s" else X0 - .3, Z1 + .3 if face == "s" else (Z0 + Z1) / 2), L1 - .02); left = i == 0 or not floors[i - 1] or face == "w"
            villa(M, X0, Z0, X1, Z1, yy, f, k, g, "hip" if (not i or i == len(widths) - 1) and w > 2.2 else "x" if face == "s" else "z", h0=1.95 + .12 * (k % 3), h1=1.50 + .10 * (k % 2), lime=LIMES[k % 4], shut=SHUTS[k % 5], door_=((face, w * (.5 if k % 2 else .3)) if doors else None), balcony=k % 3 == 1, arched=k % 4 == 2, chim=k % 2 == 0, sides=("sw" if left else "s") if face == "s" else "w" + ("s" if i == len(widths) - 1 or not floors[i + 1] else ""), boxes=k % 2 == 1, foot=-1.2 if g == "town" else -.3, quoins=k % 3 == 0 and g == "world", awn=None)
        a += w


def town(M):
    row(M, 17.1, -.42, (2.6, 2.3, 2.7), 2.8, (2, 3, 2), 1, "world", L2); row(M, 13.1, -.55, (4.0,), 3.0, (3,), 2, "town", L2)                 # behind the board, wall to wall
    row(M, 24.35, .2, (2.6, 2.3), 3.0, (3, 2), 3, "town", L2, face="w"); row(M, 27.4, 5.6, (2.4,), 3.2, (3,), 4, "world", L1, face="w"); row(M, 27.6, 10.2, (2.7,), 3.4, (2,), 5, "world", L1, face="w")
    row(M, 31.4, 13.0 - .9, (3.2, 2.8, 3.4), 2.8, (2, 3, 2), 6, y=L1); row(M, 31.6, 7.4, (3.0, 2.6, 3.2), 3.0, (3, 2, 3), 7)
    for i, (x, z, ws, fl) in enumerate(((13.2, -5.6, (3.0, 2.4, 3.2, 0.9, 2.6, 3.0, 2.8), (2, 3, 2, 0, 3, 2, 3)), (28.4, -3.0, (3.2, 2.6, 3.0, 2.8), (3, 2, 3, 2)), (13.4, -11.0, (3.4, 2.6, 1.0, 3.0, 2.8, 3.2, 3.0, .8, 3.2), (3, 2, 0, 2, 3, 2, 3, 0, 2)), (15.0, -17.2, (3.2, 3.0, 2.6, 1.2, 3.4, 3.0, 2.8, 1.4, 3.2, 3.2), (2, 3, 2, 0, 3, 2, 2, 0, 3, 2)), (17.0, -24.0, (3.6, 3.0, 1.6, 3.4, 3.0, 3.2, 1.4, 3.4, 3.0), (3, 2, 0, 2, 3, 2, 0, 2, 3)))): row(M, x, z, ws, 3.0, fl, 10 + i, doors=i < 3)
    campanile(M, 35.0, -8.5)
    villa(M, -3.7, 6.5, -.9, 9.2, L1, 1, 5, "world", h0=2.1, shut=SKYBLUE, door_=("s", 1.4), chim=True)                                          # 漁師の家, west of the warehouse


def campanile(M, x, z, g="town", y0=None):
    """The tower of the council house: white, square, an open loggia for the bell, a dome of green copper."""
    y0 = gy(x, z + 2) - .3 if y0 is None else y0; w = 1.5; H_ = 10.4
    for fr in (south(x - w, y0, z + w), west(x - w, y0, z - w)):
        plaster(M, fr, 0, 2 * w, -1.5, H_, (), g, tint=PLASTER * .99); [M.plate("lattice", fr, Arch(q, .20, y + .7, y + .9, y).line(4), 0, rgb("#d9d2bd"), .03, mask=.9, g=g, exact=True, shadow=False) for q, y in ((w, 2.6), (w, 5.2))]; [M.plate("iron", fr, Arch(q, .42, 8.9, 9.32, 7.9).line(5), 0, rgb("#4b5a58"), .03, g=g, shadow=False) for q in (w - .62, w + .62)]; [M.box("trim", fr(w, y, .05), (2 * w + .16, .20, .16), PALE, fr.m, bevel=0, g=g, shadow=False) for y in (4.2, 7.5, H_)]
    M.solid(x - w, y0 - 1, z - w, x + w, y0 + H_, z + w, "shadefar"); M.lathe("plaster", (x, y0 + H_, z), [(0, 1.30), (.8, 1.26)], PLASTER * .98, 10, g=g, shadow=False); M.lathe("paint", (x, y0 + H_ + .78, z), [(0, 1.42), (.12, 1.42), (.7, 1.20), (1.3, .78), (1.62, .30), (1.7, .12)], rgb("#58a694"), 12, g=g, shadow=False); M.lathe("gold", (x, y0 + H_ + 2.44, z), [(0, .12), (.2, .24), (.42, .08), (1.1, .03)], GOLD, 7, g=g, shadow=False); M.cast(*cone((x, y0 + H_, z), [(0, 1.3), (.9, 1.35), (2.4, .2)], 8), "shadefar"); lamp((x, y0 + 8.7, z + w + .3), 1.4, 5.0, .3, halo=False)


def far_land(M):
    """White villages with orange roofs on the hills and islands, sails far out: next to no triangles, but in the right places."""
    r = np.random.default_rng(12); g = "far"

    def gab(x, z, w, d, h, y):
        s, q = south(x - w / 2, y, z + d / 2), west(x - w / 2, y, z - d / 2); c = PLASTER * r.uniform(.95, 1.02) * [1, r.uniform(.98, 1), r.uniform(.92, 1)]; close = np.hypot(x - 12, z - 8) < 66; sh = SHUTS[r.integers(0, 5)]
        for f, l, k in ((s, w, 1.0), (q, d, .97)):
            M.plate("plaster", f, [(0, -2), (l, -2), (l, h), (0, h)], 0, c * k, g=g); M.plate("trim", f, [(0, h - .22), (l, h - .22), (l, h), (0, h)], .05, PALE, g=g) if close else None; n = max(1, int(l / 1.25))
            for i in range(n):
                for m, yy in enumerate(np.arange(.62, h - 1.1, 1.62)):
                    if r.random() > .88: continue
                    xx = (i + .5) * l / n; door_ = m == 0 and i == n // 2 and f is s
                    if door_: M.plate("paint", f, Arch(xx, .36, .95, 1.31, -.2).line(4), .03, sh, .02, g=g); continue
                    M.plate("lattice", f, np.array([(-.22, 0), (.22, 0), (.22, .74), (-.22, .74)]) + [xx, yy], 0, rgb("#d9d2bd"), .05, mask=.9, g=g, exact=True); [M.plate("paint", f, np.array([(-.10, -.02), (.10, -.02), (.10, .76), (-.10, .76)]) + [xx + e * .33, yy], 0, sh, .05, g=g) for e in (-1, 1)] if close else None
        low_roof(M, x - w / 2, z - d / 2, x + w / 2, z + d / 2, y + h, .46, .22, "hip", int(r.integers(0, 99)), g if not close else "town", sides="sw", body=False, base=CLAY * r.uniform(.94, 1.06)) if close else roof4(x, z, w, d, y + h)

    def roof4(x, z, w, d, y):
        o = .16 * d; t = CLAY * r.uniform(.88, 1.12) * [1, r.uniform(.92, 1.12), 1]; rh = min(w, d) / 2 * .5 + .1; e = np.array([(x - w / 2 - o, y, z - d / 2 - o), (x + w / 2 + o, y, z - d / 2 - o), (x + w / 2 + o, y, z + d / 2 + o), (x - w / 2 - o, y, z + d / 2 + o)]); k = max(w - d, 0) / 2; k2 = max(d - w, 0) / 2; a, b = np.array([x - k, y + rh, z - k2]), np.array([x + k, y + rh, z + k2])
        for P in ([e[3], e[2], b, a], [e[0], e[3], a if k else b, a]): P = np.array(P); n = np.cross(P[1] - P[0], P[2] - P[0]); n = n * np.sign(n[1] + 1e-9); M.add("tile", P, np.repeat(unit(n)[None], 4, 0), P[:, [0, 2]], [[0, 1, 2], [0, 2, 3]], t, 0.0, g, shadow=False)
    for cx, cz, n, R_, ry_ in ((47, -10, 15, 9, .9), (30, -34, 26, 14, .5), (50, -26, 22, 13, .7), (48, 4, 9, 7, .7), (64, -40, 22, 16, .7), (44, -54, 18, 15, .6), (84, -30, 14, 16, .7), (78, -70, 18, 20, .6), (120, -80, 16, 24, .6), (-20, -127, 12, 13, .3), (-96, -119, 12, 17, .3), (24, -174, 14, 18, .35), (-46, -83, 5, 8, .4), (160, -130, 16, 34, .5), (-60, -246, 14, 34, .3)):
        spots = []
        for _ in range(420):
            a, q = r.uniform(0, 6.28), R_ * r.random() ** .5; x, z = cx + np.cos(a) * q, cz + np.sin(a) * q * ry_
            if len(spots) < n and all(np.hypot(x - p[0], z - p[1]) > 3.9 for p in spots) and land.shore(x, z) > 2: spots.append((x, z))
        for k, (x, z) in enumerate(sorted(spots, key=lambda p: p[1])): gab(x, z, r.uniform(3.4, 5.4), r.uniform(3.0, 4.2), r.choice([2.7, 4.3, 4.3, 5.9]), gy(x, z))
    for x, z, s, a in ((-26, -34, 1.5, 20), (-52, -58, 1.9, -30), (2, -72, 1.7, 40), (-90, -76, 2.3, 10), (-14, -92, 2.0, -20), (-30, 4, 1.35, 35), (-130, -150, 3.6, 30), (-34, -170, 3.6, -10)):
        with Put(M, (x, WATER, z), a, s): P = np.array([(-1.4, .5, 0), (1.5, .55, 0), (1.1, -.1, 0), (-1.1, -.1, 0)]); [M.add("wood", P + [0, 0, q], np.repeat(np.array([[0, .3, .9 * k]]), 4, 0), P[:, :2], [[0, 1, 2], [0, 2, 3]], TAR * 1.8, 0.0, g, shadow=False) for q, k in ((.42, 1), (-.42, -1))]; S = np.array([(-1.5, .62, .1), (.62, .9, .25), (.86, 3.5, 0), (.1, 2.2, .3)]); M.add("fabric", S, np.repeat(unit(np.array([[-.3, .2, .9]])), 4, 0), S[:, :2], [[0, 1, 3], [1, 2, 3], [0, 3, 2]], IVORY, 0.0, g, shadow=False); M.beam("wood", (.35, .3, 0), (.35, 3.0, 0), .08, .08, OAK, step=9, g=g)


# --- furniture of the board -----------------------------------------------------------------------------------------------------------------------------------------------------------
def furniture(M):
    P1, P2 = L1 + land.PAVED, L2 + land.PAVED; lit = lambda p, e=1.55, r_=5.0: lamps(p, e, r_, .075)
    fountain(M, (18.0, P1, 9.0), .94)
    for i, (x, dye, w) in enumerate(((21.0, "rose", "fruit"), (23.0, "blue", "fish"))):
        with Put(M, (x, P1, 6.52)): stall(M, 1.9, .95, dye, w, i)
    with Put(M, (15.0, P1, 6.52)): flower_bed(M, 1.86, .86, 1)
    crane(M, (23.0, P1, 12.0))
    with Put(M, (21.0, P1, 12.0)): cargo(M, 2, 1.84, 1.84)
    with Put(M, (1.0, P1, 12.52)): net_rack(M, 1.8, 1.15, 1)
    big_anchor(M, (-.55, P1, 11.6), 1.25, 20); coil(M, (-.4, P1, 12.5), .20, 4)
    for x, z, yaw, two in ((6.82, 7.74, 180, 0), (13.18, 6.20, 0, 0), (19.42, 6.18, 0, 0), (12.90, 12.82, 180, 0), (18.92, 12.84, 0, 0), (23.92, 9.98, 180, 0), (2.88, 12.86, 180, 0), (24.6, 12.7, 180, 0)): lit(street_lamp(M, (x, gy(x, z) - .02, z), 2.15, yaw, two))
    for x, z in ((4.94, 4.90), (19.24, 4.92), (23.90, 5.80)): lit(street_lamp(M, (x, L2, z), 2.05, 180, 0))
    [bollard(M, (x, P1 - .02, z), seed=i) for i, (x, z) in enumerate(((11.96, 12.80), (16.0, 12.80), (17.9, 12.80), (24.0, 12.80), (26.4, 12.80), (11.22, 5.0), (11.22, 1.96), (11.22, 11.96), (6.80, 11.96)))]
    pole_banner(M, (12.88, P1, 7.66), 3.0, .58, 1.7, seed=1); pole_banner(M, (4.96, P2, .10), 3.0, .58, 1.7, seed=2); [pole_banner(M, (x, P1, 12.7), 3.0, .58, 1.7, seed=i) for i, x in ((3, 26.0), (4, 28.6))]
    bench(M, (25.2, P1, 7.2), 0, 1.2, 1)
    # boats
    for i, (x, z, yaw, tint) in enumerate(((20.9, 14.05, 86, JADE), (23.4, 14.15, 94, OCHRE), (1.75, 15.3, 12, SKYBLUE), (7.95, 3.1, 4, ROSE), (12.2, 17.9, 70, IVORY * .96))): afloat(M, i, x, z, yaw, i + 1, tint)
    for i, (x, z, yaw, s) in enumerate(((27.6, 16.2, 150, 1.35), (-6.4, 14.2, 200, 1.25))): c = np.array([x, WATER - .05, z]); L_ = Loose(M, "sail%d" % i, c, (0, 1, 0), "float", base=WATER, least=-.6); sail_boat(M, L_, c, yaw, s, i)
    for i, (x, z) in enumerate(((19.4, 17.2), (-1.6, 16.6))): c = np.array([x, WATER, z]); L_ = Loose(M, "buoy%d" % i, c, (0, 1, 0), "float", base=WATER, least=-.6); float_buoy(M, L_, c, i)
    # the quay beyond the board
    with Put(M, (25.6, P1, 11.9)): cargo(M, 5, 1.7, 1.5, False)
    with Put(M, (-2.4, P1, 11.2)): net_rack(M, 2.0, 1.1, 3)
    for i, (x, z, s) in enumerate(((-3.2, 10.0, .46), (-2.75, 10.15, .42), (-3.0, 10.55, .44))): cask(M, (x, P1, z), s, seed=i)
    with Put(M, (24.6, P1, 6.52)): stall(M, 1.0, .95, "blue", "cloth", 5)
    with Put(M, (26.2, P1, 6.6)): stall(M, 1.8, .95, "ochre", "jars", 6)
    [amphora(M, (x, P1, z), .50, i) for i, (x, z) in enumerate(((12.76, 6.42), (12.62, 6.78)))]


def afloat(M, i, x, z, yaw, seed, tint):
    """A boat that rises and falls with the swell."""
    c = np.array([x, WATER - .05, z])
    with Loose(M, "boat%d" % i, c, (0, 1, 0), "float", base=WATER, least=-.6): rowboat(M, c, yaw, seed, tint=tint)


def sail_boat(M, loose, c, yaw, s, i):
    with loose:
        with Put(M, c, yaw, s): lateen(M, sail=i == 0, hull=SKYBLUE if i == 0 else JADE)


def float_buoy(M, loose, c, i):
    with loose: buoy(M, c, 1.0, ROSE if i == 0 else JADE)


# --- plants -------------------------------------------------------------------------------------------------------------------------------------------------------------------------
def plants(M):
    r = np.random.default_rng(21); P1, P2 = L1 + land.PAVED, L2 + land.PAVED
    for i, (x, z, h) in enumerate(((-1.4, 4.4, 2.7), (5.9, 2.6, 2.3), (24.9, 6.2 - .6, 2.6), (30.2, 9.0, 3.4), (12.4, -8.0, 2.8), (31.6, 3.0, 3.6), (26.8, -6.6, 3.8), (-2.9, 1.6, 2.4))): olive(M, (x, gy(x, z) - .06, z), h, i, near=-5 < x < 27 and -5 < z < 14)
    for i, (x, z, h) in enumerate(((-1.6, -1.0, 4.6), (-.6, -1.7, 5.4), (3.3, -1.5, 4.4), (17.0, -3.9, 6.2), (25.0, -2.6, 6.6), (24.4, -3.4, 5.6), (30.6, .4, 6.4), (31.2, 1.2, 5.4), (30.6, 10.4, 5.8), (21.8, -8.6, 6.8), (22.6, -9.0, 6.0), (33.0, -12.6, 7.4), (16.4, -14.4, 6.6), (29.6, -14.4, 7.2), (38.0, 9.6, 6.4), (38.8, 10.0, 7.0))): cypress(M, (x, gy(x, z) - .1, z), h, i, near=-5 < x < 27 and -5 < z < 14)
    for i, (x, y, z, s, k) in enumerate(((16.74, L1, 6.28, .46, "lemon"), (19.30, L1, 6.62, .42, "lemon"), (15.86, P2, 2.24, .42, "lemon"), (19.86, P2, 4.14, .40, "lemon"), (23.10, P2, 3.92, .40, "lemon"), (12.76, P1, 4.86, .40, "lemon"), (24.16, P2, 4.9, .44, "lemon"), (-.6, P1, 9.6, .42, "lemon"))): pot(M, (x, y, z), s, k, i)
    bloom(M, west(20.06, L2, 2.06), [(1.7, .2), (1.62, 1.2), (1.5, 2.2), (1.0, 2.9)], 1); bloom(M, south(19.2, L1, 6.0), [(.35, .1), (.42, .6), (1.0, .92), (1.8, .95)], 2); bloom(M, west(-.02, L1, 8.0), [(2.7, .1), (2.6, 1.2), (2.3, 2.0)], 3); bloom(M, south(27.4, L1, 8.0), [(.2, .1), (.3, 1.3), (.9, 2.2)], 4)
    ivy(M, west(13.0, L1, 0.0), [(.2, .95), (.5, .5), (.9, .9), (1.4, .4), (2.0, .92)], 2); ivy(M, south(13.0, L1, 6.0), [(.1, .95), (.6, .6), (1.3, .92)], 3)
    # scrub on the headland, tufts in the cracks of the quays
    X, Z = r.uniform(-6, 7, 2600), r.uniform(-4.6, 6.4, 2600); q = land.rock(X, Z); sy = np.array([sym(int(np.floor(x)), int(np.floor(z))) for x, z in zip(X, Z)]); on = (q > .35) & np.isin(sy, list(" ^")) & (fbm(flat(X, Z, .42), 3, 71) < .50) & (r.random(2600) < .55); X, Z = X[on], Z[on]; Y = land.wild(X, Z)
    for x, y, z, p in zip(X, Y, Z, fbm(flat(X, Z, .5), 2, 77)):
        k = r.random()
        if k < .16: shrub(M, (x, y - .04, z), r.uniform(.26, .46), int(x * 10) % 9 + 9, n=7, col=WHITE_ * [1.0, 1.02, .96])
        elif p > .56 and k < .5: blades(M, (x, y - .03, z), r.uniform(.22, .32), "flower", WHITE_ * 1.05, n=1, k=int(p * 60) % 5)
        else: blades(M, (x, y - .03, z), r.uniform(.20, .38), "tall" if k < .7 else "grass", WHITE_ * [1.10, 1.02, .86], n=1)
    rocks = [(-5.4, 3.4, .9), (-5.0, 5.6, .8), (-4.9, .4, .9), (-3.4, -2.3, 1.0), (-1.0, -3.8, .9), (2.0, -4.1, 1.0), (4.7, -3.1, .9), (6.2, -1.2, .8), (6.55, .9, .62), (6.5, 2.7, .70), (6.62, 4.4, .56), (6.3, 5.55, .60), (5.6, 5.3, .5), (5.5, .5, .42), (5.7, 3.9, .46), (.4, 5.5, .55), (1.4, 5.45, .5), (2.35, 5.4, .50), (-.8, 5.7, .8), (-2.4, 5.9, .9), (-3.8, 6.0, .8), (-.5, .2, .6), (-.7, 2.6, .5), (-3.6, 3.2, .7), (3.6, -.7, .6), (.8, -.8, .6)] + [(a, b, s * .95) for a, b, s in land.REEF] + [(-7.0, 9.2, .5), (-8.2, 6.8, .6), (-6.1, 7.6, .7), (5.9, -4.0, .5)]
    for i, (x, z, s) in enumerate(rocks): y = gy(x, z); (POSTS.append((x, z, s * .62)) if y < .4 and (x, z, s * .62) not in POSTS else None); M.rock((x, max(y, -.7) + s * .10, z), (s * r.uniform(1.2, 1.7), s * r.uniform(.9, 1.3), s * r.uniform(1.0, 1.4)), tone(CHALKY * .95, .05), sub=3 if s > .6 else 2, cuts=10, rough=.30)
    # the middle distance: olives, cypresses, then cards
    X, Z = r.uniform(-60, 100, 9000), r.uniform(-90, 24, 9000); s = land.shore(X, Z); d = np.hypot(X - 12, Z - 8); town_ = (land.rim(land.TOWN, X, Z) > 1.5) & (d < 52); wood_ = fbm(flat(X, Z, .055), 3, 88); on = (s > 1.6) & (d > 24) & ((wood_ > .50) | (r.random(9000) < .10)) & ~(town_ & (r.random(9000) < .55)) & ~((X > 11) & (X < 45) & (Z > -27) & (Z < 14)); X, Z = X[on], Z[on]; keep = []
    for i in range(len(X)):
        if len(keep) < 420 and (not keep or ((X[keep] - X[i]) ** 2 + (Z[keep] - Z[i]) ** 2).min() > 3.4): keep.append(i)
    X, Z = X[keep], Z[keep]; Y = land.wild(X, Z); H_ = r.uniform(2.6, 5.2, len(X)); forest(M, np.stack([X, Y - .15, Z], 1), H_, 1)
    X, Z = r.uniform(12, 44, 900), r.uniform(-28, 3, 900); s = land.wild(X, Z); keep = []
    for i in range(900):
        if len(keep) < 46 and (Z[i] < -.5) and all(abs((Z[i] - q)) > .9 for q in (-2.0, -7.1, -12.5, -18.7, -25.5)) and (not keep or ((X[keep] - X[i]) ** 2 + (Z[keep] - Z[i]) ** 2).min() > 2.6) and not (13 < X[i] < 45 and any(q - 3.3 < Z[i] < q + .5 for q in (-.4, -5.6, -3.0, -11.0, -17.2, -24.0, 7.4))): keep.append(i)
    [(cypress if i % 3 else olive)(M, (X[k], s[k] - .1, Z[k]), r.uniform(3.4, 6.2) if i % 3 else r.uniform(2.2, 3.2), i + 60, near=False) for i, k in enumerate(keep)]
    x, z = r.uniform(-260, 340, 60000), r.uniform(-560, 60, 60000); s = land.shore(x, z); d = np.hypot(x - 12, z - 8); near_ = (x > -60) & (x < 100) & (z > -90) & (z < 44); thick = fbm(flat(x, z, .030), 3, 88); keep = ~near_ & (s > 2) & (thick > .50) & (r.random(60000) < np.clip(90 / d, .22, 1.0)); x, z, d = x[keep][:3600], z[keep][:3600], d[keep][:3600]; y = np.maximum(land.wild(x, z), 0); forest(M, np.stack([x, y - .3, z], 1), r.uniform(4, 7.5, len(x)) * (1 + np.clip(d - 120, 0, 400) / 420), 2, stretch=1.0)


def living(M):
    """Fire, smoke and running water: shaders/flame, smoke, jet and pool draw them. COLOR = number of the piece, size, kind."""
    for i, (p, s) in enumerate(FLAMES): w, h = .62 * s, 1.0 * s; q = np.array([p - RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 + UP * h, p - RIGHT * w / 2 + UP * h]) + BACK * .05 * s; M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "flame", raw=True)
    for i, (p, s) in enumerate(SMOKES):
        n = 9; t = np.linspace(0, 1, n); h = 3.4 * s; w = (.10 + .60 * t ** .8) * s; c = p + np.outer(t * h, UP) + np.outer(t ** 1.7 * 1.9 * s, RIGHT); q = np.concatenate([c - RIGHT * w[:, None], c + RIGHT * w[:, None]]); k = np.arange(n - 1); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t], 1), np.stack([0 * t + 1, t], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "smoke", raw=True)
    was, M.tag, M.at = (M.tag, M.at), "", None
    for i, (a, b, w) in enumerate(port.JETS):                                        # a thread of water from rim to basin, seen from any side
        n = 7; t = np.linspace(0, 1, n); c = a + (b - a) * np.stack([t, 0 * t, t], 1) + np.outer((b - a)[1] * t ** 2, UP)
        side = RIGHT; e = (w * (.55 + .45 * t))[:, None]; q = np.concatenate([c - side * e, c + side * e]); k = np.arange(n - 1); L = float(np.linalg.norm(b - a)); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t * L], 1), np.stack([0 * t + 1, t * L], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(L / 2, 1), 0], 1.0, "jet", raw=True)
    for i, (c, r_, n, kind) in enumerate(port.POOLS): a = (np.arange(n) + .5) * 2 * np.pi / n; q = np.concatenate([c[None], c + np.stack([np.sin(a), 0 * a, np.cos(a)], 1) * r_]); k = np.arange(n); M.add("bark", q, np.repeat(UP[None], n + 1, 0), np.concatenate([[[0, 0]], np.stack([np.sin(a), np.cos(a)], 1)]), np.stack([0 * k, k + 1, (k + 1) % n + 1], 1), [min(r_ / 4, 1), i * .13 % 1, kind / 4], np.concatenate([[0.0], np.ones(n)]), "pool", raw=True)
    M.tag, M.at = was


ALL = lambda: (ground, quays, crossing, buildings, town, far_land, furniture, plants, living)


def build(only=None):
    [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, port.JETS, port.POOLS)]; M = Kit()
    for f in ALL():
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time, sys
    t = time.time(); [q.clear() for q in (FIRES, LAMPS)]; M = Kit()
    for f in ALL(): a = time.time(); n0 = sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v); f(M); print("%-10s %7d triangles %5.1f s" % (f.__name__, sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v) - n0, time.time() - a), flush=True)
    n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, len(FLAMES), len(SMOKES), len(LAMPS), len(FIRES), list(MOVES)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])])
