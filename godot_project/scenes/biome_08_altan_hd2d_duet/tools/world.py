"""大草原の白馬営と浅瀬の渡し: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Everything tall stands in the north and at the west and east ends; towards the camera lie the ford, short grass and open plain. Everything on the board
stands on tiles nobody can enter or on the borders between tiles; props stand in blocks."""
import numpy as np
import goods
from steppe import *
from board import *
import land, trees
from land import ST, WATER

L1, L2 = 1 * E, 2 * E
STANDS = {}                                   # tile -> where the feet go inside it, when something shares the tile
POSTS = []                                    # stones in the water, for the rings round them: x, z, radius
BEASTS = []                                   # x, y, z, heading (degrees from east, towards north), kind (0 horse, 1 horse far off, 2 sheep), head down 0..1, coat, size: drawn by stage/herd.gd
GREETS = []


def posts(x, z):
    """Metres to the nearest thing that stands in the water."""
    d = np.full(np.shape(x), 9.0)
    for p in POSTS: d = np.minimum(d, np.hypot(x - p[0], z - p[1]) - p[2])
    return np.maximum(d, 0)


def before_board(c, size):
    """Can this cushion hide somebody on the board from the camera? Looked at along both ends of its tilt."""
    m = size[0] / 2 + .8
    for tilt, y in ((22.0, .4), (22.0, 2.8), (30.0, .4), (30.0, 2.8)):
        a = np.radians(tilt); d = np.array([.5 * np.cos(a), -np.sin(a), -.866 * np.cos(a)]); t = (c[1] + size[1] / 2 - y) / -d[1]; p = c + d * max(t, 0)
        if t > -.5 and -m < p[0] < W + m and -m < p[2] < H + m: return True
    return False


trees.REACH = before_board


def gy(x, z): return float(land.surface(x, z, True))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
def soil_tint(P, n):
    """What grows at these points: colour, and how bare it is."""
    x, y, z = P.T; v = fbm(flat(x, z, .10), 3, 32)[:, None]; u = fbm(flat(x, z, .37), 3, 33)[:, None]; w = fbm(flat(x, z, .016), 3, 35)[:, None]; q, hw, side, _ = land.river(x, z); q = q - hw; near_ = ST(land.outside(x, z), 3, 30)[:, None]
    T = land.TURF * (.82 + .36 * v) * (1 + (u - .5) * [.34, .08, -.22]) * (1 + near_ * (w - .5) * [.50, .10, -.45]); moist = (1 - ST(q, .8, 5 + near_[:, 0] * 9))[:, None]; T = T * (1 - moist * [.24, .02, .05]); dry = (ST(fbm(flat(x, z, .21), 3, 36), .55, .70) * ST(y, .5, 1.6))[:, None]; T = T * (1 - .45 * dry) + land.SAND * .95 * .45 * dry
    shingle = (q < .05) | (q < np.where(side < 0, .4, 1.2)) & (y < .4); gravel = ST(fbm(flat(x, z, .31), 3, 71), .60, .72) * .6 * ST(y, .6, 1.5); bare = np.maximum(np.maximum(gravel, 1.0 * shingle), 1 - ST(n[:, 1], .50, .78)); C = np.where(shingle[:, None], land.GRAVEL, land.EARTH * .6 + land.SAND * .4) * (.86 + .28 * v); return np.clip(T * (1 - bare[:, None]) + C * bare[:, None], 0, 1), bare


def sod(M, V, N, F): t, b = soil_tint(V, N); M.add("soil", V, N, V[:, [0, 2]] * 0, F, t, b * 0 + np.minimum(b, .5), "field", raw=True, shadow=False)      # the turf that hangs over the edge of a bank


def _sheet(M, X, Z, Y, N, F, g, reach=0.0):
    used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]; n = N.reshape(-1, 3)[used]; tint, bare = soil_tint(P, n); M.add("soil", P, n, P[:, [0, 2]] * 0, inv.reshape(-1, 3), tint, bare, g, raw=True, shadow=False)


def _quads(Y, c, rows):
    a = np.arange((rows - 1) * c).reshape(rows - 1, c)[:, :-1].ravel(); y = Y.ravel(); turn = np.abs(y[a] - y[a + c + 1]) > np.abs(y[a + 1] - y[a + c]); return a, turn


def _tri(a, turn, c): p, q = a[~turn], a[turn]; return np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)])


NEAR = (-13.0, -17.0, 35.0, 26.5)
def ground(M):
    """Grass, gravel and the bed of the river, as far as one can see: a fine sheet round the board, and one that grows coarser towards the horizon."""
    x0, z0, x1, z1 = NEAR; e = .03; xs = grid((x0, -4, .50), (-4, 24.2, .29), (24.4, x1, .50), *[(q - e, q + e, 2 * e) for q in (4.0, 12.0, 16.0)]); zs = grid((z0, -3, .50), (-3, 18.4, .29), (18.6, z1, .45), *[(q - e, q + e, 2 * e) for q in (4.0, 11.0)]); X, Z = np.meshgrid(xs, zs); Y = land.wild(X, Z); N = land.normal(land.wild, X, Z, .14); a, turn = _quads(Y, len(xs), len(zs)); _sheet(M, X, Z, Y, N, _tri(a, turn, len(xs)), "field")
    f = [-46.0]; r = [0.0]
    while f[-1] < 900: f.append(f[-1] + float(np.clip(1.5 + max(f[-1] - 24, 0) * .040, 1.5, 40)))
    while r[-1] < 640: r.append(r[-1] + float(np.clip(1.5 + max(r[-1] - 30, 0) * .055, 1.5, 42)))
    r = np.concatenate([-np.array(r[:0:-1]), r]); R_, F_ = np.meshgrid(r, np.array(f)); c = np.array([12.0, 0, 9.0]); P = c + AHEAD * F_[..., None] + SIDE * R_[..., None]; X, Z = P[..., 0], P[..., 2]; inner = lambda x, z, m: (x > x0 + m) & (x < x1 - m) & (z > z0 + m) & (z < z1 - m); Y = land.wild(X, Z) - .05 - .30 * inner(X, Z, .8); step = np.maximum(np.gradient(F_, axis=0), 1.5); N = np.stack([-(land.wild(X + step * .5, Z) - land.wild(X - step * .5, Z)) / step, 0 * X + 1, -(land.wild(X, Z + step * .5) - land.wild(X, Z - step * .5)) / step], -1); N = unit(N); a, turn = _quads(Y, len(r), len(f)); k = a + 0; mx, mz = (X.ravel()[k] + X.ravel()[k + len(r) + 1]) / 2, (Z.ravel()[k] + Z.ravel()[k + len(r) + 1]) / 2; on = ~inner(mx, mz, 2.2) & (np.abs(R_.ravel()[k]) < 46 + np.maximum(F_.ravel()[k], 0) * .86); _sheet(M, X, Z, Y, N, _tri(a[on], turn[on], len(r))[:, ::-1], "fieldfar")


AHEAD, SIDE = np.array([.5, 0, -.866]), np.array([.866, 0, .5])          # of the picture


def face(M, P, seed, style=BANK, k=.18, out=.40, **more):
    """A bank along a line of points: its upper edge follows the ground behind it, its foot the ground before it. Runs of it that are not steep are left out."""
    P = np.asarray(P, float); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); at = lambda q: np.stack([np.interp(q, run, P[:, 0]), np.interp(q, run, P[:, 1])], -1)
    def look(s, o): p = at(s); t = unit(np.array([at(s + .2) - at(s - .2)])[0]); return land.wild(p[:, 0] + t[:, 1] * o, p[:, 1] - t[:, 0] * o)
    q = {**style, "cap": .42, "turf": sod, **more}; crag(M, P, lambda s: np.maximum(look(np.asarray(s), k), look(np.asarray(s), -out) + .05), lambda s: np.minimum(look(s, -out), look(s, k)) - .30, seed, **q)


def banks(M):
    """The edges of the terraces: earth where the camp stands, dry rock on the knoll in the north-west."""
    e1, e2, w1 = land.E1[::-1], land.E2[::-1], land.W1[::-1]; north = lambda P, z0, z1: P[(P[:, 0] < 14) & (P[:, 1] < z1) & (P[:, 1] > z0)]
    face(M, np.concatenate([north(e2, -9.5, -.05), [(12, 0), (12, 4)]]), 1); face(M, [(12, 4), (16, 4)], 2); i = int(np.argmin(np.hypot(e2[:, 0] - 24, e2[:, 1] - 4))); face(M, np.concatenate([[(19, 4)], e2[i:][e2[i:][:, 1] > -3.0]]), 3)
    face(M, north(e1, -11.5, .01), 4); face(M, [(12, 6.05), (12, 9.05)], 5); face(M, [(16, 9.1), (16, 11.0)], 6); face(M, [(16, 11), (18, 11)], 7); i = int(np.argmin(np.hypot(e1[:, 0] - 24, e1[:, 1] - 11))); face(M, np.concatenate([[(20, 11)], e1[i:][e1[i:][:, 1] > 1.0]]), 8)
    w = w1[:-2]; i = int(np.argmin(np.hypot(w[:, 0] + 12.4, w[:, 1] + 4.6))); face(M, np.concatenate([w[(np.arange(len(w)) > 0) & (w[:, 0] < -.01)][::1], [(0, 4), (1, 4)]]) if w[0][0] > w[-1][0] and False else np.concatenate([west_side(w1), [(0, 4), (1, 4)]]), 9, BANK); face(M, [(3, 4), (4, 4)], 10)


def west_side(w1):
    """The knoll's outline from its north-west corner round the west and south side to the board."""
    i = int(np.argmin(np.hypot(w1[:, 0] - 0, w1[:, 1] - 4))); q = np.roll(w1, -i, 0) if i else w1; q = w1[(w1[:, 0] < -.01) & (w1[:, 1] > -5.2)]; return q if q[0][1] < q[-1][1] else q[::-1]


def rocks(M):
    """乾いた岩場: the tor on the knoll with the beacon on its shoulder, blocks that have rolled down from it, knolls of rock further out."""
    M.tag = "tor."; tor(M, [(-1.5, 1.55), (.6, 1.80), (3.86, 1.84), (3.90, .3), (3.3, -1.5), (.6, -2.5), (-2.4, -1.6)], 2.85, .7, 31); tor(M, [(-1.6, .2), (-.2, .7), (1.5, .5), (1.9, -.9), (.4, -2.2), (-1.9, -1.8)], 4.55, 2.5, 32, cell=(.9, .95)); M.tag = ""
    boulders(M, [(3.5, L1, 2.14, .30), (.25, L1, 2.05, .26), (-2.4, gy(-2.4, 2.1), 2.1, 1.1), (-3.3, gy(-3.3, .9), .9, .8), (-1.4, gy(-1.4, 4.9), 4.9, .55), (-3.0, gy(-3, 5.3), 5.3, .42), (4.35, 0, 1.0, .60), (4.55, 0, .35, .40), (4.30, 0, 2.3, .34)], 3)
    for i, (x, z, s, h) in enumerate(((-9.0, -2.4, 1.6, 2.0), (-6.4, -5.0, 1.3, 1.5), (29.6, -6.4, 1.5, 1.7), (33.0, 6.2, 1.2, 1.1), (-19, 8.5, 1.9, 1.7), (38, 17, 1.8, 1.5))): y = gy(x, z); a = np.arange(7) * 2 * np.pi / 7 + i; r = np.random.default_rng(i).uniform(.8, 1.2, 7) * s; tor(M, np.stack([x - np.cos(a) * r * 1.3 * -1, z - np.sin(a) * r], 1)[::1], y + h, y - .5, 40 + i, ds=.44)
    r = np.random.default_rng(9); spots = []
    for cx, cz, n, sp in ((-9, -2.4, 7, 3.2), (-5, -4, 6, 2.6), (30, -6, 6, 3), (33, 6.5, 5, 2.4), (-18, 9, 7, 4), (38, 17, 6, 3), (27, 13.5, 3, 1.4), (-3.6, 18.6, 3, 1.6)): spots += [(x, gy(x, z), z, s) for x, z, s in zip(r.normal(cx, sp * .5, n), r.normal(cz, sp * .4, n), r.uniform(.25, .9, n)) if land.outside(x, z) > .5 and float(land.shore(x, z)) > .6]
    boulders(M, spots, 5)
    P = [(7.9, 6.35, .55), (8.7, 7.5, .42), (.9, 6.55, .50), (1.6, 8.4, .36), (11.15, 9.6, .46), (9.45, 10.5, .36), (10.2, 17.6, .52), (12.2, 17.3, .40), (-2.2, 7.1, .6), (-3.6, 8.5, .45), (10.2, 20.3, .6), (11.2, 22.4, .5), (9.0, 19.3, .36), (6.4, 8.75, .34)]; boulders(M, [(x, max(gy(x, z), WATER - .22), z, s) for x, z, s in P], 8, rgb("#9c958a")); POSTS.extend([(x, z, s * .50) for x, z, s in P])
    beacon(M, (2.85, 2.86, .72), 1.15, 2, "tor")


# --- the camp -------------------------------------------------------------------------------------------------------------------------------------
def camp(M):
    """白馬営: three tents joined by tunnels of felt on the upper terrace, two on the lower one; standards, flags, a rope of streamers."""
    ger(M, (18.5, gy(18.5, -.75), -.75), 2.46, 1.72, 1.86, 1, "great", 0, SKYBLUE, 2, smoke=True, flap=.2); ger(M, (14.55, gy(14.5, -2.7), -2.75), 1.62, 1.50, 1.24, 2, "west", 0, RUSSET, 1, smoke=True); ger(M, (22.55, gy(22.5, -2.7), -2.75), 1.62, 1.50, 1.24, 3, "east", 0, SKYBLUE, 1)
    passage(M, (15.85, L2, -2.0), (16.55, L2, -1.65), .56, 1.30, "west"); passage(M, (20.45, L2, -1.65), (21.15, L2, -2.0), .56, 1.30, "east")
    ger(M, (22.50, L1, 6.52), 1.44, 1.42, 1.10, 4, "south", -24, RUSSET, 1, smoke=True); ger(M, (25.95, gy(25.9, 5.9), 5.95), 1.60, 1.46, 1.18, 5, "south", -10, SKYBLUE, 1); passage(M, (23.9, L1, 6.3), (24.5, L1, 6.2), .50, 1.20, "south")
    for i, (x, z, r, d, tr, sm) in enumerate(((28.9, -2.6, 1.55, -12, RUSSET, 1), (32.0, .6, 1.45, -24, SKYBLUE, 0), (30.2, 7.6, 1.5, -18, RUSSET, 1), (34.6, -4.6, 1.7, -14, SKYBLUE, 1), (26.6, -7.0, 1.5, -6, RUSSET, 0), (36.4, 4.4, 1.5, -30, RUSSET, 0))): ger(M, (x, gy(x, z) - .02, z), r, 1.42, None, 11 + i, "", d, tr, i % 2, smoke=bool(sm))
    M.box("wood", (15.0, L2 + .05, 1.0), (1.72, .14, 1.72), tone(OAK, .05), bevel=.03, shadow=False); [M.box("wood", (15.0, L2 + .135, 1.0 + q * .34), (1.66, .05, .32), tone(BOARD, .07), bevel=.008, shadow=False) for q in (-2, -1, 0, 1, 2)]; [standard(M, (15.0 + x, L2 + .15, 1.0 + z), h, WHITE, i) for i, (x, z, h) in enumerate(((0, -.30, 2.9), (-.55, .25, 2.35), (.55, .25, 2.35)))]                          # the standards of white horsehair
    steppe_cart(M, (22.15, L2, 1.10), 172, 2)
    watchtower(M, (23.0, L1, 10.0), 3.35, 1.62, 1, "tower")
    palisade(M, (12.02, .02, 11.62), (15.98, .02, 11.62), 1.25, 1); M.cast(np.array([[12, .1, 11.7], [16, .1, 11.7], [16, 1.1, 11.9], [12, 1.1, 11.9]]), [[0, 1, 2], [0, 2, 3]], hides=False) if False else None
    for i, (x, z, h, L, w, t, d, tl) in enumerate(((12.18, .10, 4.1, 1.55, .92, SKYBLUE, 0, 0), (12.16, 3.84, 3.5, 1.35, .80, WHITE, 1, .28), (19.16, 3.86, 3.3, 1.3, .78, RUSSET, 3, 0), (23.86, 3.86, 3.5, 1.35, .80, SKYBLUE, 2, .28), (16.14, 9.10, 3.1, 1.25, .74, WHITE, 0, 0), (20.14, 10.86, 3.2, 1.25, .74, SKYBLUE, 1, 0), (16.5, -4.9, 4.6, 1.7, 1.0, WHITE, 0, 0), (21.2, -5.6, 4.4, 1.6, .95, RUSSET, 1, .28), (29.4, 3.4, 4.0, 1.45, .86, SKYBLUE, 0, 0), (27.9, 10.4, 3.4, 1.3, .78, WHITE, 3, .28), (-.35, 11.9, 3.0, 1.2, .72, RUSSET, 1, 0), (20.9, 12.02, 2.9, 1.15, .70, SKYBLUE, 3, 0), (9.0, 2.2, 0, 0, 0, WHITE, 0, 0))):
        if h: flag(M, (x, gy(x, z), z), h, L, w, t, d, tl, seed=i)
    streamers(M, (18.5, L2 + 3.5, -.75), (12.18, L2 + 2.5, .10), 13, 1); streamers(M, (18.5, L2 + 3.5, -.75), (23.86, L2 + 2.4, 3.86), 13, 2); streamers(M, (22.5, L1 + 2.3, 6.5), (20.14, L1 + 2.4, 10.86), 9, 3)


def yard(M):
    """What the people of the camp do: the hearth, hides and meat that dry, rails for horses, the two pens of the herd, fires at the edge of the tall grass."""
    hearth(M, (19.0, L1 - .0, 7.5), 0, 1); hide_frame(M, (25.3, gy(25.3, 8.4), 8.4), -18, 1); hide_frame(M, (26.5, gy(26.5, 8.2), 8.2), -6, 2); meat_rack(M, (28.0, gy(28, 9.3), 9.3), -10, 1.6, 1); steppe_cart(M, (30.6, gy(30.6, 10.2), 10.2), 200, 3, False); ger_cart(M, (27.4, gy(27.4, -10.4), -10.4), 176, 7) if False else None
    hitch_rail(M, (24.9, gy(25, 12.6), 12.6), (28.0, gy(28, 12.9), 12.9), .84, 2)
    g = lambda x, z: gy(x, z); f = lambda a, b, s, **k: rail_fence(M, (a[0], gy(*a), a[1]), (b[0], gy(*b), b[1]), .78, s, ground=g, **k)
    f((0, 12), (3, 12), 1, ends=(True, False)); f((0, 15), (3, 15), 2, ends=(True, False)); f((-.02, 12), (-.02, 15), 3, ends=(False, False)); f((21, 12), (24, 12), 4, ends=(False, True)); f((21, 15), (24, 15), 5, ends=(False, True)); f((24.02, 12), (24.02, 15), 6, ends=(False, False))
    gate(M, (3.0, gy(3, 12), 12.0), (3.0, gy(3, 15), 15.0), "gate_west", start=78.0, turn=0.0, span=(.88, 1.0)); gate(M, (21.0, gy(21, 12), 12.0), (21.0, gy(21, 15), 15.0), "gate_east", start=0.0, turn=78.0, span=(0, .10))
    campfire(M, (1.5, gy(1.5, 11.5), 11.5), .58, 2); T = np.array([1.5, 1.05, 11.5]); [M.tube("wood", [T + [np.cos(a) * .50, -1.05, np.sin(a) * .50], T + [np.cos(a) * -.06, .06, np.sin(a) * -.06]], [.026, .018], tone(OAK, .06), 6) for a in (.4, 2.5, 4.6)]; M.lathe("iron", (1.5, .42, 11.5), [(0, .06), (.05, .15), (.14, .18), (.20, .17), (.22, .19)], IRON * .9, 12, cap=(True, False)); M.tube("iron", [T - UP * .05, (1.5, .66, 11.5)], .008, IRON, 4, shadow=False)
    campfire(M, (18.5, gy(18.5, 14.5), 14.5), .62, 3); [sit_stone(M, (x, gy(x, z), z), s, i) for i, (x, z, s) in enumerate(((18.10, 14.12, .26), (18.92, 14.88, .24), (1.10, 11.14, .24), (.98, 11.80, .22)))]
    cairn(M, (-2.3, gy(-2.3, 16.0), 16.2), 1.5, 1); cairn(M, (25.6, gy(25.6, 18.2), 18.2), 1.2, 2); windbreak(M, (-4.6, gy(-4.6, 12.2), 12.2), 2.4, .7, 1)


def herds(M):
    """Animals that only stand and graze. The herd that runs is not in here: play and stage/herd.gd move it."""
    r = np.random.default_rng(14)
    for x, z, a in ((25.6, 13.5, 96), (26.7, 13.6, 78), (27.6, 13.9, 104)): BEASTS.append([x, gy(x, z), z, a, 0, 0.0, r.uniform(0, 1), .82])
    def flock(cx, cz, n, spread, kind, size=1.0, down=.7):
        for _ in range(n):
            x, z = cx + r.normal(0, spread), cz + r.normal(0, spread * .7)
            if land.outside(x, z) > .8 and float(land.shore(x, z)) > .8: BEASTS.append([x, gy(x, z), z, r.uniform(0, 360) if kind == 2 else r.normal(20, 70), kind, float(r.random() < down) * r.uniform(.8, 1), r.uniform(0, 1), size * r.uniform(.80, .92)])
    flock(8.0, -3.6, 5, 1.6, 0); flock(-9, 14.5, 4, 1.6, 0); flock(29, 16.5, 12, 1.9, 2); flock(-6.4, 1.4, 0, 1, 2); flock(3, -14, 16, 3.0, 2); flock(-16, -8, 12, 3.2, 1); flock(22, -30, 22, 5.0, 1); flock(50, -34, 20, 6.0, 1); flock(-6, -44, 24, 6.0, 1); flock(40, -12, 14, 3.2, 2); flock(70, -70, 30, 9, 1); flock(18, -66, 26, 7, 1)


# --- what grows -----------------------------------------------------------------------------------------------------------------------------------
FIELDS = [(3, 10, 8, 12), (4, 12, 8, 15), (13, 12, 17, 16), (6, 0, 10, 4)]
def on_board(x, z): return np.max([land.rect(x, z, *q) for q in FIELDS], 0) + (fbm(flat(x, z, 1.5), 3, 91) - .5) * .50 + .03
OUT = [(-4.8, 22.2, 4.6, 2.5), (1.4, 22.8, 4.2, 2.2), (5.6, 20.6, 1.6, .8), (15.8, 21.2, 2.4, 1.3), (20.4, 21.8, 4.0, 2.0), (26.4, 21.0, 2.8, 1.8), (-7.4, 12.6, 1.8, 2.0), (-4.4, 19.0, 1.8, .9), (7.8, -5.6, 1.7, 2.0), (3.4, -10.5, 4, 2.6), (30.4, 15.0, .1, .1), (33.6, 15.4, 2.4, 2.4), (-15.5, 12.8, 4, 2.8), (-12, 21, 3, 3), (20, 26.4, 7, 1.6), (0, 26.6, 7, 1.6)]
def off_board(x, z):
    d = np.max([(1 - np.hypot((x - a) / c, (z - b) / e)) * min(c, e) for a, b, c, e in OUT], 0) + (fbm(flat(x, z, .8), 3, 92) - .5) * 1.3; return np.minimum(np.minimum(d, land.outside(x, z) - .35), land.shore(x, z) - .7)


def grass(M):
    """背の高い穂草: the fields of the map and the wide fields round it."""
    y = lambda x, z: land.surface(x, z); [sward(M, on_board, (a - .2, b - .2, c + .2, d + .2), y, .46, .25, 0.0, i, 11.0) for i, (a, b, c, d) in enumerate(((3, 10, 8, 15), (13, 12, 17, 16), (6, 0, 10, 4)))]
    [sward(M, off_board, q, y, .48, .30 if d > 4.1 else .40, 1.0, 10 + i, d * 1.25) for i, (q, d) in enumerate((((-9.5, 18.3, 8.6, 27), 4.6), ((12.6, 18.3, 30, 27.5), 4.6), ((-10, 9.5, -.3, 15.5), 4.6), ((-1.5, -14, 10.6, -.3), 4.0), ((24.3, 11.8, 36.5, 18.3), 4.2), ((-20, 9.5, -10, 24.5), 2.6)))]


def growth(M):
    """Willows at the river, thorn shrubs on dry ground, tufts at the foot of banks and fences, never on a way."""
    r = np.random.default_rng(31)
    for i, (x, z, h) in enumerate(((-4.9, 4.6, 3.7), (-7.6, 5.0, 3.1), (5.6, -5.3, 3.3), (-13.5, 2.2, 4.0), (-16.5, .6, 3.4), (-20.5, 5.9, 3.8), (30.5, 20.5, 3.6), (8.9, -10.5, 3.6), (36.2, 14.0, 3.9))): willow(M, (x, gy(x, z) - .06, z), h, 11 + i)
    for i, (x, z, s) in enumerate(((.62, 2.05, .34), (2.25, 2.02, .30), (4.42, 1.65, .44), (-1.9, 3.0, .7), (-3.9, 2.5, .8), (-5.6, -.4, .9), (-7.8, 1.2, .7), (11.45, -1.3, .6), (10.4, -3.4, .8), (25.2, 11.9, .5), (29.0, 11.4, .7), (31.8, 11.2, .8), (25.2, 1.9, .6), (27.0, 3.6, .7), (33.0, -2.0, .8), (-1.6, 9.9, .5), (-3.6, 10.8, .6), (14.0, 18.9, .6), (18.4, 18.8, .5), (23.8, 19.0, .7), (-6.6, 17.4, .7), (28.0, 17.2, .8), (31.5, 19.0, .9), (22.0, -7.4, .8), (15.5, -6.9, .7), (-10.0, 8.8, .8), (-12.5, 16.5, .9))): shrub(M, (x, gy(x, z) - .03, z), s, i, n=2 if s < .6 else 3)
    X, Z = r.uniform(-12, 34, 9000), r.uniform(-9, 26, 9000); o = land.outside(X, Z); k = (o > .3) & (land.shore(X, Z) > .9) & (fbm(flat(X, Z, .33), 3, 88) > .47) & (off_board(X, Z) < -.1) & ~((X > 12) & (X < 25) & (Z > -5) & (Z < 1)); X, Z = X[k][:520], Z[k][:520]; meadow(M, np.stack([X, land.surface(X, Z), Z], 1), 5)
    for (x0, z0, x1, z1, n) in ((12.1, 4.05, 15.9, 4.22, 10), (19.1, 4.05, 23.9, 4.22, 11), (11.62, .2, 11.86, 3.8, 9), (11.60, 6.2, 11.84, 8.8, 7), (16.1, 11.12, 17.9, 11.34, 6), (20.1, 11.12, 23.9, 11.34, 10), (.1, 11.84, 2.9, 11.98, 6), (.1, 15.02, 2.9, 15.2, 7), (21.1, 15.02, 23.9, 15.2, 7), (0, 17.75, 9, 17.98, 20), (13.4, 17.75, 24, 17.98, 24), (.02, 5.2, .9, 5.9, 4), (3.1, 4.05, 3.95, 4.2, 3), (8.9, 5.9, 11.0, 6.4, 5), (.0, 9.15, 2.4, 9.6, 6), (5.6, 9.1, 7.6, 9.5, 5)): x, z = r.uniform(x0, x1, n), r.uniform(z0, z1, n); q = land.shore(x, z) > .35; meadow(M, np.stack([x, land.surface(x, z), z], 1)[q], int(x0 * 7 + z0), .15, .16)
    for i, (x, z, s) in enumerate(((7.6, 5.95, .42), (10.7, 7.2, .46), (11.5, 8.3, .44), (-.5, 5.95, .5), (-1.4, 9.6, .5), (8.3, 18.6, .5), (13.3, 18.4, .5), (8.1, 9.7, .36), (13.1, 17.3, .38), (-4.2, 6.1, .5), (2.9, 9.15, .34))): blades(M, (x, gy(x, z) - .03, z), s, "herb" if i % 3 == 0 else "tall", n=2, g="leaf", sway=.5)
    G, S, gr = [], [], np.random.default_rng(8)                                    # groves along the river, far off
    for _ in range(900):
        i = gr.integers(0, 120); c = land.COURSE[i]; x, z = c[0] + gr.normal(0, c[2] * 2.4), c[1] + gr.normal(0, c[2] * 2.4)
        if float(land.shore(x, z)) > 1.0 and z < -24 and len(G) < 120: G.append((x, gy(x, z) - .15, z)); S.append(gr.uniform(3.2, 5.6))
    forest(M, G, S, 3, name="grove", stretch=2.0)


# --- what lies far off ----------------------------------------------------------------------------------------------------------------------------
def far_camps(M):
    """The tents of other camps, white specks on the plain, each with its smoke."""
    r = np.random.default_rng(23)
    for cx, cz, n, sp in ((2.5, -26, 4, 3.0), (31, -31, 5, 4.0), (-22, -24, 3, 3.0), (60, -42, 6, 5.5), (28, -74, 7, 7.0), (84, -104, 8, 9), (-30, -78, 6, 7)):
        for i in range(n):
            a = i * 2.4 + cx; x, z = cx + np.cos(a) * sp * np.sqrt(i / n) * 1.3, cz + np.sin(a) * sp * np.sqrt(i / n)
            if float(land.shore(x, z)) < 2.5: continue
            ger(M, (x, gy(x, z) - .05, z), r.uniform(1.3, 1.7), 1.4, None, 50 + i, "", r.uniform(-26, -4) if cz > -50 else None, (SKYBLUE, RUSSET)[i % 2], 0, g="town", glow=.55)
            if i % 2 == 0: SMOKES.append((np.array([x, gy(x, z) + 3.0, z]), 1.3 if cz > -50 else 2.0))


def peak(M, f, r_, top, wide, seed, foot=-6.0, snow=.62, haze=0.0, long=1.4, n=60, m=32):
    """A mountain at the end of the plain: a summit with shoulders, ribs between them, flat faces of rock, snow above. f metres ahead, r_ to the right of
    the board. Only the side that looks at the board is built."""
    c = np.array([12.0, 0, 9.0]) + AHEAD * f + SIDE * r_; k = np.random.default_rng(seed); H_ = top - foot; U, W_ = np.meshgrid(np.linspace(-1, 1, n + 1) * long, np.linspace(.22, -1.0, m + 1)); U = U + k.uniform(-.35, .35, U.shape) * 2 * long / n * (np.abs(U) < long * .99); W_ = W_ + k.uniform(-.35, .35, U.shape) * 1.2 / m
    tops_ = [(k.uniform(-.06, .06), 0.0, 1.0, 1.0)] + [(sg * k.uniform(.26, .62) * long * .7, k.uniform(-.22, .05), k.uniform(.55, .88), k.uniform(.8, 1.1)) for sg in (-1, 1, k.choice([-1, 1]))]; Q = np.stack([U * 1.0 + seed * 1.7, 0 * U, W_ * 1.0], -1); wu, ww = (fbm(Q * 3.0, 2, seed) - .5) * .30, (fbm(Q * 3.0 + 9, 2, seed + 1) - .5) * .30; y = np.zeros(U.shape)
    for u0, w0, h0, st in tops_: du, dw = U + wu - u0, W_ + ww - w0; a = np.arctan2(dw, du); rib = np.abs(np.sin(a * 2.5 + seed + h0 * 9)) * .55 + np.abs(np.sin(a * 5.5 + seed * 2.0)) * .25; d = np.hypot(du, dw * 1.15); y = np.maximum(y, h0 * (1.03 - d * 1.0 * st * (1.0 + .5 * (1 - rib)) - .08 * np.minimum(d * 9, 1) * (1 - rib)))
    y = np.clip(y + (fbm(Q * 7.0, 3, seed + 2) - .5) * .16 * np.minimum((1.04 - y) * 4, 1), 0, 1.05); V = SIDE * (U * wide)[..., None] + UP * (foot + H_ * y)[..., None] + AHEAD * (W_ * wide)[..., None] + c; i = (np.arange(m)[:, None] * (n + 1) + np.arange(n)[None]).ravel(); F = np.concatenate([np.stack([i, i + 1, i + n + 2], 1), np.stack([i, i + n + 2, i + n + 1], 1)]); V = V.reshape(-1, 3); h = y.ravel()
    F = F[(h[F] > .02).any(1)]; fn = unit(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); turn = fn[:, 1] < 0; F[turn] = F[turn][:, ::-1]; fn[turn] *= -1; hm, mid = h[F].mean(1), V[F].mean(1); no = fbm(mid * [1, 1.4, 1] * 5.0 / wide + seed, 2, seed + 3); s = ST(hm + (no - .5) * .22 + (fn[:, 1] - .56) * .9, snow - .07, snow + .07)[:, None]; T = rgb("#7d7f88") * (.72 + .5 * k.random(len(F)))[:, None] * (1 - s) + np.array([.90, .93, .98]) * (.94 + .06 * k.random(len(F)))[:, None] * s; low = (1 - ST(hm, .10, .42))[:, None]; T = T * (1 - low) + land.TURF * .9 * low; T = T * (1 - haze) + np.array([.62, .72, .86]) * haze; soft_ = np.zeros_like(V); [np.add.at(soft_, F[:, i_], fn) for i_ in range(3)]; soft_ = unit(soft_); q = V[F].reshape(-1, 3); M.add("rock", q, unit(np.repeat(fn, 3, 0) * .6 + soft_[F].reshape(-1, 3) * .7), np.stack([(q - c) @ SIDE, q[:, 1]], -1) * min(4.0 / wide, .4), np.arange(len(q)).reshape(-1, 3), np.clip(np.repeat(T, 3, 0), 0, 1), 1.0, "far", shadow=False, exact=True)


def peaks(M):
    """遠くに連なる地平線: a long blue range behind the last swell of the plain. Only the low view shows it."""
    for i, (f, r_, top, w) in enumerate(((620, -330, 64, 150), (660, -190, 84, 170), (640, -60, 60, 130), (700, 60, 96, 180), (650, 190, 66, 140), (690, 320, 88, 170), (600, 430, 58, 130), (610, -450, 60, 140))): peak(M, f, r_, top, w, 70 + i, -14, .60, .10, 1.45, 54, 22)


def living(M):
    """Flames and smoke: one card each, shaders/flame and shaders/smoke move them. COLOR = number of the piece, size / 4."""
    was, M.tag, M.at = (M.tag, M.at), "", None
    for i, (p, s) in enumerate(FLAMES):
        for k, (dx, q) in enumerate(((0.0, 1.0), (.16, .7), (-.15, .62))): a = np.asarray(p, float) + RIGHT * dx * s + BACK * (.05 * k); w, h = .62 * s * q, 1.10 * s * q * 1.5; M.add("bark", [a - RIGHT * w / 2, a + RIGHT * w / 2, a + RIGHT * w / 2 + UP * h, a - RIGHT * w / 2 + UP * h], np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37 + k * .29) % 1, min(s * q / 2, 1), 0], 1.0, "flame", raw=True)
    for i, (p, s) in enumerate(SMOKES):
        n = 9; t = np.linspace(0, 1, n); a = np.asarray(p, float); H_ = 4.2 * s ** .7; w = .16 * s + t ** 1.1 * 1.25 * s; V = np.concatenate([a + np.outer(t * H_, UP) - np.outer(w, RIGHT), a + np.outer(t * H_, UP) + np.outer(w, RIGHT)]); k = np.arange(n - 1); M.add("bark", V, np.repeat(BACK[None], 2 * n, 0), np.stack([np.repeat([0.0, 1.0], n), np.tile(t, 2)], 1), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .41) % 1, min(s / 4, 1), 0], 1.0, "smoke", raw=True)
    M.tag, M.at = was


ALL = lambda: (ground, banks, rocks, camp, yard, herds, grass, growth, far_camps, peaks, living)


def clear(): [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, goods.FLAGS, BODIES, MOVES, POSTS, BEASTS, trees.PLUMES)]
def build(only=None):
    clear(); M = Kit()
    for f in ALL():
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time, sys
    t = time.time(); clear(); M = Kit()
    for f in ALL(): a = time.time(); n0 = sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v); f(M); print("%-14s %7d triangles %5.1f s" % (f.__name__, sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v) - n0, time.time() - a), flush=True)
    n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])[:30]); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, "lamps", len(LAMPS), len(FIRES), list(MOVES), "flags", len(goods.FLAGS), "plumes", len(trees.PLUMES), "beasts", len(BEASTS)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])])
