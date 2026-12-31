"""月白の石環と古樹の浅瀬: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Everything tall stands in the north and at the west and east ends; towards the camera lie the marsh, the board walks and reeds. Everything on the
board stands on tiles nobody can enter or on the borders between tiles; what grows stands in blocks, the ways stay empty."""
import numpy as np
import elven
from elven import *
from board import *
import land, trees
from land import ST, WATER, WALK

L1, L2 = 1 * E, 2 * E
STANDS = {}                                   # tile -> where the feet go inside it, when something shares the tile
POSTS = []                                    # what stands in the water, for the rings round it: discs (x, z, radius) and walls (x, z, x, z, half width)


def posts(x, z):
    """Metres to the nearest thing that stands in the water."""
    d = np.full(np.shape(x), 9.0)
    for p in POSTS: d = np.minimum(d, np.hypot(x - p[0], z - p[1]) - p[2]) if len(p) == 3 else np.minimum(d, land.near([p[:2], p[2:4]], x, z) - p[4])
    return np.maximum(d, 0)


def before_board(c, size):
    """Can this cushion hide somebody on the board from the camera? Looked at along both ends of its tilt."""
    m = size[0] / 2 + .8
    for tilt, y in ((22.0, .4), (22.0, 2.8), (30.0, .4), (30.0, 2.8)):
        a = np.radians(tilt); d = np.array([.5 * np.cos(a), -np.sin(a), -.866 * np.cos(a)]); t = (c[1] - y) / -d[1]; p = c + d * max(t, 0)
        if t > -.5 and -m < p[0] < W + m and -m < p[2] < H + m: return True
    return False


trees.REACH = before_board


def gy(x, z): return float(land.surface(x, z, True))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))
def tiles_of(s): return [(x, z) for z in range(H) for x in range(W) if sym(x, z) in s]


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
STONE_ = lambda x, z: np.isin(land.symbols(x, z), list("=2ORAHs"))


def soil_sheet(M, xs, zs, f, g, skip=None, sink=None, e=None):
    """A piece of the height field. COLOR = tint, mask = how bare it is (silt, earth, leaves) instead of moss and grass."""
    X, Z = np.meshgrid(xs, zs); Y = f(X, Z) - (0 if sink is None else sink(X, Z)); N = land.normal(f, X, Z, e or max(.09, (xs[1] - xs[0]) * .6)); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2
    if skip is not None: a = a[~skip(mx, mz)]
    if not len(a): return
    turn = np.abs(Y.ravel()[a] - Y.ravel()[a + c + 1]) > np.abs(Y.ravel()[a + 1] - Y.ravel()[a + c]); p, q = a[~turn], a[turn]; F = np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)]); used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]; x, y, z = P.T
    v = fbm(flat(x, z, .10), 3, 32)[:, None]; u = fbm(flat(x, z, .37), 3, 33)[:, None]; T = land.MOSS * (.78 + .50 * v) * (1 + (u - .5) * [.55, .20, -.30]); n = N.reshape(-1, 3)[used]; litter = ST(fbm(flat(x, z, .23), 3, 71), .50, .62) * (y > WATER) * .75; under = ST(WATER + .05 - y, 0, .12); bare = np.maximum(np.maximum(litter, under), 1 - ST(n[:, 1], .55, .80)); C = np.where((y < WATER + .02)[:, None], land.SILT * (.84 + .30 * v), np.array([.350, .285, .165]) * (.80 + .45 * u))
    M.add("soil", P, n, P[:, [0, 2]] * 0, inv.reshape(-1, 3), np.clip(T * (1 - bare[:, None]) + C * bare[:, None], 0, 1), bare, g, raw=True, shadow=False)


def ground(M):
    """Moss, leaves, silt: on land and under the water, as far as one can see."""
    xs = grid((-13, -5, .50), (-5, 3.4, .28), (3.4, 7.4, .16), (7.4, 25, .28), (25, 34, .50), (3.96, 4.04, .08), (6.96, 7.04, .08), (23.96, 24.04, .08)); zs = grid((-9, -3, .50), (-3, 8, .22), (8, 19, .28), (19, 31, .50), (4.96, 5.04, .08), (10.96, 11.04, .08)); soil_sheet(M, xs, zs, land.wild, "field", STONE_)
    inner = lambda x, z: (x > -12.0) & (x < 33.0) & (z > -8.0) & (z < 30.0); soil_sheet(M, grid((-60, 90, 1.6)), grid((-72, 46, 1.6)), land.wild, "field", inner, lambda x, z: .06 * ((x > -13) & (x < 34) & (z > -9) & (z < 31)))
    soil_sheet(M, np.arange(-260, 300, 7.0), np.arange(-330, 90, 7.0), land.wild, "fieldfar", lambda x, z: (x > -57) & (x < 87) & (z > -69) & (z < 42), lambda x, z: .15 + 0 * x)


# --- stone: walls, steps, paving ------------------------------------------------------------------------------------------------------------------------
def terraces(M):
    P1, P2 = L1 + land.PAVED, L2 + land.PAVED; calm = PAVE * 1.0
    bankwall(M, south(7.0, 0, 11.0), 0, 17.0, P1 + .022, -.75, 1); bankwall(M, west(7.0, 0, 5.0), 0, 6.0, P1 + .022, -1.0, 2); bankwall(M, west(7.0, 0, -.9), 0, 5.9, P2 + .022, -.8, 3); slope_wall(M, south(7.0, 0, 5.0), 0, 2.9, L1, L2, 4); slope_wall(M, south(14.1, 0, 5.0), 0, 3.6, L1, L2, 5)
    M.solid(7.02, -1.0, 5, 24, L1 - .02, 10.98); M.solid(7.02, -1.0, -1.0, 24, L2 - .02, 4.98)
    flight(M, 10, 14, 5, 6, L1, L2, 1); [flight(M, a, b, 11, 12, -.12, L1, 2 + i, cheeks=True) for i, (a, b) in enumerate(((8, 10), (11, 17), (20, 22)))]
    for x0, x1 in ((1, 3),): stairs(M, x0, x1, 6, 7, -.02, L1, 5, seed=9); [boulders(M, [(x, .0, 6.35, .62), (x + (.12 if x < 2 else -.1), .35, 6.0, .5)], int(x * 3)) for x in (.55, 3.45)]
    pave = lambda x, z: sym(x, z) not in "=2ORAH"; paving(M, 7, 24, 0, 5, P2, calm * 1.03, skip=pave, spread=.040); paving(M, 7, 24, 5, 11, P1, calm, skip=pave, spread=.040); paving(M, 9, 15, -1, 0, P2, calm * 1.02, spread=.05)
    sub = lambda a, b, c, d, y: M.box("stone", ((a + b) / 2, y + land.PAVED - .05, (c + d) / 2), (b - a, .02, d - c), MORTAR * .80, bevel=0, g="flat", shadow=False); sub(7, 17, 0, 5, L2); sub(17, 22, 2, 5, L2); sub(7, 10, 5, 11, L1); sub(10, 24, 6, 11, L1); sub(14, 24, 5, 6, L1); sub(9, 15, -1, 0, L2)


def walks(M):
    """The board walks through the marsh, their lanterns, the rails where nobody steps off."""
    for i, (a, b, c, d, w) in enumerate(((1, 3, 7, 13, "z"), (1, 10, 13, 15, "x"), (8, 10, 12, 13, "z"), (8, 10, 15, 16, "z"), (20, 22, 12, 16, "z"), (16, 22, 16, 17, "x"))): pier(M, a, b, c, d, WALK, -1.15, i, w)
    for a, b, c, d in ((1, 3, 7, 13), (1, 10, 13, 15), (20, 22, 12, 16), (16, 22, 16, 17)): POSTS.extend([(x, z, .07) for x in (a + .12, b - .12) for z in np.arange(c + .12, d, 1.25)])
    rail(M, [(.96, WALK, 12.7), (.94, WALK, 15.02), (2.6, WALK, 15.06), (4.4, WALK, 15.05)], h=.46, seed=1, posts=.85); rail(M, [(22.04, WALK, 13.0), (22.06, WALK, 15.4), (22.04, WALK, 17.02), (19.4, WALK, 17.06)], h=.46, seed=2, posts=.9)
    for i, (x, z, sg) in enumerate(((.92, 15.10, 1), (22.10, 17.10, -1), (.90, 7.6, 1), (22.06, 12.5, -1))): t = np.linspace(0, 1, 9); P = np.stack([x + sg * .30 * t ** 4, -.6 + 2.15 * np.sin(t * 1.62), z + 0 * t], 1); M.tube("wood", P, np.interp(t, [0, 1], [.050, .022]), tone(OAK, .05), 7); lamp(glass_lantern(M, P[-1], .26, None, i, .06), 1.15, 4.4, .07); POSTS.append((x, z, .06))


def stones(M):
    """The ring in the sanctuary, the arch of roots over the steps, the marks and lamps that can be worked, crystal lamps."""
    moonring(M, L2 + .01); lit = lambda ps, e=1.5, r=5.2: lamps(ps, e, r, .085)
    with Put(M, (12.0, L1, 5.52)): root_arch(M, 5.0, 3.35, 4)
    for x, z, yaw in ((10.50, 10.66, 0), (17.50, 10.66, 0), (22.62, 10.62, 180), (7.46, 5.42, 0)): lit(crystal_lamp(M, (x, L1 + land.PAVED, z), 2.05, yaw))
    for x, z, yaw in ((9.62, 4.62, 180), (14.38, 4.62, 0), (8.36, .42, 0), (16.5, .5, 180)): lit(crystal_lamp(M, (x, L2 + land.PAVED, z), 1.95, yaw), 1.3, 4.8)
    lit(crystal_lamp(M, (3.72, L1, 5.66), 1.95, 180), 1.3, 4.8)
    ice_mark(M, (11.24, .04, 16.30), 8, .92, 1); STANDS[(11, 16)] = (.62, .60); ice_mark(M, (14.80, L1 + land.PAVED, 10.30), -8, .92, 2); STANDS[(14, 10)] = (.38, .56)
    fog_lamp(M, (3.66, L1, 4.30), 0, "glow_w"); STANDS[(3, 4)] = (.32, .62); fog_lamp(M, (7.34, L2 + land.PAVED, 4.30), 0, "glow_e"); STANDS[(7, 4)] = (.70, .62)
    boulders(M, [(8.6, L1, 5.35, .5), (15.35, L1, 5.3, .46)], 3)


def buildings(M):
    hall(M); lookout(M, 0.0, 1.0, 3.0, 2.0, L2, L1, "", (2.0, 3.0)); wood_steps(M, 2.04, 2.96, 3, 4, L1, L2 + .05, 5); banner(M, south(0, L2 + .05, 3.02), 1.0, -.06, .5, .86, d=.05)
    with Put(M, (.52, L2 + .05, 1.36)): bow_rack(M, (0, 0, 0), 24)
    STANDS[(0, 1)] = (.62, .74)
    t = np.linspace(0, 1, 7); M.tube("wood", np.stack([1.98 + .22 * t ** 3, L2 + .05 + 1.45 * np.sin(t * 1.5), 2.92 + 0 * t], 1), np.interp(t, [0, 1], [.040, .020]), tone(OAK, .05), 6); lamp(glass_lantern(M, (2.20, L2 + 1.50, 2.92), .22, None, 2, .05), 1.0, 4.2, .06)
    pole_banner(M, (17.12, L1 + land.PAVED, 5.42), 2.7, .52, 1.45, seed=1); pole_banner(M, (23.55, L1 + land.PAVED, 10.5), 2.8, .52, 1.5, yaw=0, seed=2)


def root_way(M):
    """The ravine between the bank and the sanctuary: brook, falls, mist, and the root that is a bridge."""
    root_bridge(M); [STANDS.__setitem__((x, 3), (.5, .5)) for x in (4, 5, 6)]
    fall(M, 4.35, 6.75, -1.98, 1.09, -.05, 9, 1); cx, hw, _ = land.ravine(np.array([-7.8])); fall(M, float(cx[0] - hw[0]) + .15, float(cx[0] + hw[0]) - .1, -7.75, 2.17, 1.12, 6, 2)
    for z0, z1, y in land.STREAM: z = np.linspace(z0, z1, 12); c, h, _ = land.ravine(z); elven.STREAMS.append((np.stack([c - h - .12, 0 * z + y, z], 1), np.stack([c + h + .12, 0 * z + y, z], 1)))
    boulders(M, [(4.15, -.1, .5, .7), (6.8, -.2, 1.35, .62), (4.25, -.2, 2.1, .5), (6.75, -.2, 4.6, .66), (4.2, -.2, 5.2, .72), (6.6, -.15, 6.6, .7), (4.35, -.15, 7.0, .6), (5.35, -.45, -1.0, .8), (4.5, .85, -2.35, .55), (6.3, .85, -2.4, .62), (5.3, .95, -2.9, .42), (6.6, .9, -5.0, .7), (4.6, .9, -6.2, .6), (3.75, .75, -1.2, .95), (7.35, 1.5, -1.6, .9), (3.8, 1.6, -4.0, .8), (7.4, 1.8, -4.4, .8)], 5)
    r = np.random.default_rng(8)
    with Loose(M, "mist", (5.5, 1.0, 3.0), (0, 1, 0), "mist", gear="lamp"):                          # veils of mist, one behind the other, broad side to the camera
        for i, (x, z, y, w, h) in enumerate(((5.3, .2, 1.0, 3.6, 2.5), (5.6, 1.2, 1.0, 3.4, 2.4), (5.4, 2.1, .95, 3.4, 2.4), (5.6, 2.9, 1.0, 3.2, 2.3), (5.4, 3.7, .95, 3.4, 2.3), (5.6, 4.5, .8, 3.3, 2.1), (5.4, 5.4, .6, 3.4, 1.8), (5.6, 6.3, .45, 3.4, 1.5), (5.4, 7.4, .3, 3.2, 1.1))): p = np.array([x, y, z]); q = np.array([p - RIGHT * w / 2 - UP * h / 2, p + RIGHT * w / 2 - UP * h / 2, p + RIGHT * w / 2 + UP * h / 2, p - RIGHT * w / 2 + UP * h / 2]); M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, w / 8, h / 8], 1.0, "mist", raw=True)


def frozen(M):
    """The sheet of ice over the shallows and the deep place between the islet and the terrace. mask = how far inside its rim, uv = metres."""
    s = .25; xs, zs = np.arange(9.25, 18.01, s), np.arange(11.5, 16.76, s); X, Z = np.meshgrid(xs, zs); T = np.array([[sym(int(np.floor(x)), int(np.floor(z))) in "fi" for x in np.arange(8.05, 19, .1)] for z in np.arange(10.05, 18, .1)]); from small import far_from, sample; D = (far_from(~T) - far_from(T)) * .1; d = sample(D, (Z - 10.05) / .1, (X - 8.05) / .1) + .16 + (fbm(flat(X, Z, 1.1), 2, 91) - .5) * .22; c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); on = np.max([d.ravel()[a + q] for q in (0, 1, c, c + 1)], 0) > 0; a = a[on]
    with Loose(M, "ice", (0, 0, 0), (0, 1, 0), "ice", gear="ice"): M.add("soil", np.stack([X, 0 * X + .012, Z], -1).reshape(-1, 3), np.repeat(UP[None], X.size, 0), np.stack([X, Z], -1).reshape(-1, 2), np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]), WHITE, np.clip(d.ravel() * .5 + .5, 0, 1), "ice", raw=True)


# --- the forest ------------------------------------------------------------------------------------------------------------------------------------
def near_trees(M):
    g_ = lambda x, z: gy(x, z); board_ = lambda x, z: 0 <= x < W and 0 <= z < H
    ancient(M, (12.0, L2 - .05, -4.4), 17.0, 3, 1.35, ground=g_, roots=13, spread=1.05, first=.50, gold=.55, strands=7, skip=None, tag="")       # 千年樹
    ancient(M, (1.45, L1, .30), 10.8, 5, .86, ground=g_, roots=8, first=.52, tiers=((.66, 6), (.82, 5), (.96, 2)), spread=.62, skip=lambda x, z: z > 2.4)      # carries the look-out
    for i, (x, z, h, gi) in enumerate(((-3.6, -3.0, 12.5, 1.0), (-7.4, .8, 11.0, .95), (7.9, -8.6, 13.5, 1.0), (18.2, -4.6, 14.0, 1.1), (22.4, -1.6, 11.5, .95), (26.6, .4, 13.0, 1.05), (28.6, 6.2, 11.0, .95), (32.6, 11.2, 10.5, .9), (-11.4, 5.2, 10.0, .9), (2.0, -9.4, 13.0, 1.0))): ancient(M, (x, gy(x, z) - .08, z), h, 11 + i, gi, ground=g_, roots=9 if i < 7 else 6, first=.42, strands=4 if i < 7 else 2, tiers=((.60, 5), (.80, 4), (.95, 2)))
    for i, (x, z, h, ln) in enumerate(((18.9, 1.0, 4.8, (.06, .0)), (23.2, 2.2, 4.4, (-.05, .02)), (-1.8, 2.4, 4.2, (.0, -.05)), (25.4, 9.4, 4.6, (.08, -.02)), (15.9, -2.0, 4.6, (.05, .04)), (8.2, -2.4, 4.4, (-.06, .03)), (-5.6, 5.6, 4.4, (-.06, 0)), (30.6, 14.4, 4.6, (.05, .05)))): maple(M, (x, gy(x, z) - .05, z), h, 21 + i, ground=g_, lean=ln)
    for i, (x, z, h) in enumerate(((21.0, .6, 5.2), (24.6, 6.6, 5.0), (3.5, -1.6, 4.8), (-1.5, 6.25, 3.9), (27.6, 11.6, 4.8), (10.0, -7.6, 5.4), (15.2, -6.6, 5.2), (-8.4, 8.8, 4.4), (33.2, 17.6, 4.8))): moontree(M, (x, gy(x, z) - .05, z), h, 31 + i, stems=2 + i % 2, ground=g_)


def far_trees(M):
    r = np.random.default_rng(22); spots = []; near_ = [(12, -4.4), (1.4, .3), (-3.6, -3.0), (-7.4, .8), (7.9, -8.6), (18.2, -4.6), (22.4, -1.6), (26.6, .4), (28.6, 6.2), (32.6, 11.2), (-11.4, 5.2), (2.0, -9.4)]
    for _ in range(6000):
        x, z = r.uniform(-30, 58), r.uniform(-40, 26); d = float(land.outside(x, z))
        if d > 7 and (z < -8 or x < -9 or x > 30) and land.shore(x, z) > 1.6 and abs(x - float(land.ravine(np.array([z]))[0][0])) > 2.4 and all((x - a) ** 2 + (z - b) ** 2 > (4.6 + d * .05) ** 2 for a, b in spots + near_): spots.append((x, z))
        if len(spots) >= 62: break
    for i, (x, z) in enumerate(spots): ancient(M, (x, gy(x, z) - .2, z), r.uniform(10, 14.5), 60 + i, .95, near=False, tiers=((.58, 5), (.80, 4)))
    # walls of forest behind them: cards
    X, Z, H_ = [], [], []
    for ring_, (d0, n, h) in enumerate(((44, 46, 15), (58, 54, 17), (78, 60, 20), (108, 64, 24), (150, 64, 30), (210, 60, 38))):
        a = np.radians(np.linspace(-108, 118, n) + r.uniform(-1.5, 1.5, n)); q = d0 * r.uniform(.92, 1.08, n); x, z = 12 + np.sin(a) * q, 6 - np.cos(a) * q; on = (x > -44) & (x < 64) & (z < 34) & (z > -74); s = np.where(on, land.shore(np.clip(x, -44, 64), np.clip(z, -74, 40)), 5); k = s > 1.5; X.append(x[k]); Z.append(z[k]); H_.append(r.uniform(.85, 1.15, k.sum()) * h)
    X, Z, H_ = np.concatenate(X), np.concatenate(Z), np.concatenate(H_); forest(M, np.stack([X, land.wild(X, Z) - .5, Z], 1), H_, 3, name="wood", stretch=1.333)


def undergrowth(M):
    """Ferns, moss, shrubs, reeds, lilies: in blocks, never on a way."""
    r = np.random.default_rng(31); F_ = tiles_of("F")
    for i, (x, z) in enumerate(F_):
        if r.random() < .52 and z > 0: shrub(M, (x + r.uniform(.3, .7), gy(x + .5, z + .5) - .03, z + r.uniform(.3, .7)), r.uniform(.55, .95), i, n=2)
        for _ in range(3): q, p = x + r.random(), z + r.random(); blades(M, (q, gy(q, p) - .02, p), r.uniform(.40, .62), "fern", n=1, g="leaf", sway=.3)
    X, Z = r.uniform(-12, 34, 5200), r.uniform(-9, 19, 5200); S = land.symbols(X, Z); Y = land.surface(X, Z, True); s = land.shore(X, Z); th = fbm(flat(X, Z, .33), 3, 88); on = (S == " ") & (s > .25) & (th > .46) & ~((X > 6.6) & (X < 24.4) & (Z > -1.2) & (Z < 11.2)); X, Z, Y, th = X[on][:760], Z[on][:760], Y[on][:760], th[on][:760]
    for i, (x, y, z, t) in enumerate(zip(X, Y, Z, th)):
        k = r.random()
        if t > .60 and k < .13: shrub(M, (x, y - .04, z), r.uniform(.5, 1.0), i % 40, n=2)
        else: blades(M, (x, y - .03, z), r.uniform(.34, .60) if k < .62 else r.uniform(.24, .38), "fern" if k < .62 else ("flower" if k > .93 else "grass"), n=1, g="leaf" if k < .62 else "sprig", sway=.35)
    # tufts at the rims of the bank and the islet, inside the board but off the ways
    for (x0, z0, x1, z1, n) in ((0, 3.05, .5, 5.95, 5), (3.55, 5.0, 3.95, 5.9, 2), (8.1, 17.45, 16, 17.95, 13), (8.0, 16.1, 8.3, 17.8, 4), (.0, 5.6, 1.0, 5.95, 3)):
        for _ in range(n): x, z = r.uniform(x0, x1), r.uniform(z0, z1); blades(M, (x, gy(x, z) - .02, z), r.uniform(.20, .34), r.choice(["fern", "grass", "flower"]), n=1, sway=.3)
    # reeds and boulders in front of the terrace, reeds round the marsh
    B = []
    for x, z in tiles_of("N"): B += [(x + r.uniform(.2, .8), -.12, z + r.uniform(.25, .75), r.uniform(.40, .66))]
    boulders(M, B, 7)
    P = [(x + r.uniform(.06, .94), -.18, z + r.uniform(.10, .92)) for x, z in tiles_of("N") if z > 8 for _ in range(6)]; reeds(M, P, (.62, .98), 1)
    for a, b, rx_, rz_, h in land.ISLES[1:]: n = int(6 * rx_); q = r.uniform(0, 6.28, n); P = np.stack([a + np.cos(q) * rx_ * .98, 0 * q - .15, b + np.sin(q) * rz_ * .98], 1); reeds(M, P, (.8, 1.25), int(a)); [blades(M, (a + r.uniform(-.7, .7) * rx_, h * .7, b + r.uniform(-.6, .6) * rz_), r.uniform(.3, .5), r.choice(["fern", "grass", "flower"]), n=1, sway=.3) for _ in range(5)]; boulders(M, [(a + rx_ * .5, h * .4, b + rz_ * .2, .6)], int(b))
    X, Z = r.uniform(-14, 38, 5000), r.uniform(6, 30, 5000); s = land.shore(X, Z); y = land.wild(X, Z); on = (land.symbols(X, Z) == " ") & (np.abs(s + .35) < .5) & (y < 0) & (y > -.5) & (fbm(flat(X, Z, .30), 2, 66) > .47) & (land.outside(X, Z) > .3); reeds(M, np.stack([X, 0 * X - .2, Z], 1)[on][:150], (.8, 1.3), 4)
    X, Z = r.uniform(-10, 34, 3000), r.uniform(7, 29, 3000); S = land.symbols(X, Z); y = land.wild(X, Z); clear = lambda s_: np.all([land.symbols(X + a, Z + b) == s_ for a, b in ((.3, 0), (-.3, 0), (0, .3), (0, -.3))], 0); on = ((clear("~") & (fbm(flat(X, Z, .55), 2, 67) > .46)) | (clear(" ") & (y < -.35) & (fbm(flat(X, Z, .25), 3, 68) > .55))); Q = np.stack([X, Z], 1)[on]; keep = []
    for q in Q:
        if len(keep) < 150 and all((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 > .21 for p in keep): keep.append(q)
    lilies(M, keep, WATER, 5, .22)
    log(M, (25.2, .06, 13.6), (27.4, .32, 12.6), .30, 3); log(M, (-4.0, 1.05, 4.9), (-1.6, 1.12, 5.4), .26, 4); stump(M, (15.3, .02, 17.55), .72, 2); stump(M, (-2.2, .95, 7.05), .9, 3); crystals(M, (8.5, .0, 17.35), .8, 1); crystals(M, (4.32, -.1, 3.9 + 2.6), .7, 2, stone=True); crystals(M, (24.6, L1, 5.2 + 5.2), .8, 3); lamps([(8.5, .4, 17.35), (4.35, .3, 6.5), (24.6, 1.4, 10.4)], .5, 2.6, .10); mushrooms(M, (15.0, .05, 17.2), .15, 1, .5); mushrooms(M, (3.55, 1.02, 5.2), .13, 2, .5)
    boulders(M, [(-1.0, .3, 6.7, .8), (24.7, .4, 11.8, .9), (25.6, .2, 12.4, .6), (.2, .9, 5.95, .55), (6.4, 1.4, -.8, .6), (16.6, L2, -.6, .7), (7.6, L2, -.7, .6), (24.5, L1, 4.6, .8)], 9)


def boats(M):
    for i, (x, z, yaw, tint) in enumerate(((3.75, 12.25, 14, JADE * 1.15), (18.6, 14.9, 74, IVORY * .92), (23.2, 14.4, 96, SKYBLUE * .9))):
        c = np.array([x, WATER - .02, z])
        with Loose(M, "boat%d" % i, c, (0, 1, 0), "float", base=WATER, least=-.6): canoe(M, c, yaw, 2.05 if i else 1.9, .58, i, tint)


def light_and_shade(M):
    """What the crowns high above the picture do to the sun: spots of shade over moss and stone; and the shafts of light between them."""
    r = np.random.default_rng(17); n = 0
    for _ in range(3400):
        x, z = r.uniform(-16, 42), r.uniform(-8, 38); k = float(fbm(flat(x, z, .16), 2, 81))
        if k > .45 and r.random() < .56: s = r.uniform(.40, 1.05); a = np.arange(6) * 1.047 + r.uniform(0, 1); q = s * r.uniform(.6, 1.1, 6); M.cast(np.concatenate([np.stack([x + np.cos(a) * q, 0 * a + 13.0 + r.uniform(-.6, .6), z + np.sin(a) * q * .9], 1)]), [[0, i, i + 1] for i in range(1, 5)]); n += 1
    d = unit(np.array([.34, -.72, -.60]))
    B = [(9.4, 1, 7.6, .55, 11), (10.1, 1, 7.9, .30, 11), (13.8, 1, 7.0, .42, 11), (16.6, 1, 8.2, .50, 10), (17.3, 1, 8.5, .28, 10), (11.4, 2, 1.7, .60, 12), (12.4, 2, 1.9, .34, 12), (2.6, 0, 9.4, .50, 10), (3.2, 0, 9.0, .26, 10), (6.2, 0, 11.6, .46, 9), (19.8, 0, 12.8, .55, 10), (5.4, 0, 1.6, .55, 11), (4.7, 0, 2.2, .30, 11), (2.4, 1, 4.6, .36, 11), (-2.8, 1.5, -.6, .7, 12), (8.6, 2, -3.0, .6, 13), (16.2, 2, -2.2, .7, 13), (20.4, 2.2, -1.2, .5, 12)]
    for i, (x, y, z, w, l) in enumerate(B):
        p = np.array([x, y, z], float); sd = unit(np.cross(-d, VIEW)) * w / 2; t = -d * l; q = np.array([p - sd, p + sd, p + sd + t, p - sd + t]); M.add("bark", np.repeat(p[None], 4, 0) * 0 + q, np.repeat(p[None] / 40.0, 4, 0) * 0 + BACK, [[-w / 2, 0], [w / 2, 0], [w / 2, l], [-w / 2, l]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, w / 4, l / 16], 1.0, "beam", raw=True)


def living(M):
    """Running water: shaders/jet and pool draw it. COLOR = number of the piece, size, kind."""
    was, M.tag, M.at = (M.tag, M.at), "", None
    for i, (a, b, w) in enumerate(elven.JETS): n = 7; t = np.linspace(0, 1, n); c = a + (b - a) * np.stack([t, 0 * t, t], 1) + np.outer((b - a)[1] * t ** 2, UP); e = (w * (.62 + .45 * t))[:, None]; q = np.concatenate([c - RIGHT * e, c + RIGHT * e]); k = np.arange(n - 1); L = float(np.linalg.norm(b - a)); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t * L], 1), np.stack([0 * t + 1, t * L], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(L / 2, 1), 0], 1.0, "jet", raw=True)
    for i, (c, r_, n, kind) in enumerate(elven.POOLS): a = (np.arange(n) + .5) * 2 * np.pi / n; q = np.concatenate([c[None], c + np.stack([np.sin(a), 0 * a, np.cos(a)], 1) * r_]); k = np.arange(n); M.add("bark", q, np.repeat(UP[None], n + 1, 0), np.concatenate([[[0, 0]], np.stack([np.sin(a), np.cos(a)], 1)]), np.stack([0 * k, k + 1, (k + 1) % n + 1], 1), [min(r_ / 4, 1), i * .13 % 1, kind / 4], np.concatenate([[0.0], np.ones(n)]), "pool", raw=True)
    for i, (a, b) in enumerate(elven.STREAMS): n = len(a); q = np.concatenate([a, (a + b) / 2, b]); k = np.arange(n - 1); z = np.concatenate([a[:, 2]] * 3); u = np.repeat([-1, 0, 1.0], n); M.add("bark", q, np.repeat(UP[None], 3 * n, 0), np.stack([u, z], 1), np.concatenate([np.stack([k + o, k + n + o, k + n + 1 + o], 1) for o in (0, n)] + [np.stack([k + o, k + n + 1 + o, k + 1 + o], 1) for o in (0, n)]), [.4, i * .13 % 1, .25], np.abs(u), "pool", raw=True)
    M.tag, M.at = was


ALL = lambda: (ground, terraces, walks, stones, buildings, root_way, frozen, near_trees, far_trees, undergrowth, boats, light_and_shade, living)


def build(only=None):
    [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, POSTS, elven.JETS, elven.POOLS, elven.STREAMS)]; M = Kit()
    for f in ALL():
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time, sys
    t = time.time(); [q.clear() for q in (FIRES, LAMPS)]; M = Kit()
    for f in ALL(): a = time.time(); n0 = sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v); f(M); print("%-14s %7d triangles %5.1f s" % (f.__name__, sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v) - n0, time.time() - a), flush=True)
    n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, len(LAMPS), len(FIRES), list(MOVES)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])])
