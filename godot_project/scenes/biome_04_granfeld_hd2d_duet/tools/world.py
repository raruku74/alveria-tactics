"""渓谷石橋と工兵砦: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Everything tall stands in the north and at the west and east ends; towards the camera the gorge opens, walls are low and only the tips of the trees
below the rim are seen. Everything on the board stands on tiles nobody can enter or on the borders between tiles; props stand in blocks."""
import numpy as np
import goods
from granite import *
from goods import STREAMS
from board import *
import land, trees
from land import ST, WATER

L1, L2 = 1 * E, 2 * E
P1, P2 = L1 + land.PAVED, L2 + land.PAVED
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
        a = np.radians(tilt); d = np.array([.5 * np.cos(a), -np.sin(a), -.866 * np.cos(a)]); t = (c[1] + size[1] / 2 - y) / -d[1]; p = c + d * max(t, 0)
        if t > -.5 and -m < p[0] < W + m and -m < p[2] < H + m: return True
    return False


trees.REACH = before_board


def gy(x, z): return float(land.surface(x, z, True))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))
def tiles_of(s): return [(x, z) for z in range(H) for x in range(W) if sym(x, z) in s]


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
STONE_ = lambda x, z: (np.asarray(x) > 13) & (np.isin(land.symbols(x, z), list("2=yxWKTcsS")) | (land.symbols(x, z) == "M") & (z < 11) | (land.symbols(x, z) == "h"))      # masonry covers it
ROAD_ = lambda x, z: .06 * ((x > 3.95) & (x < 7.0) & (z > 5.98) & (z < 9.02))              # slabs lie on it


def soil_tint(P, n):
    """What grows at these points: colour, and how bare it is."""
    x, y, z = P.T
    v = fbm(flat(x, z, .10), 3, 32)[:, None]; u = fbm(flat(x, z, .37), 3, 33)[:, None]; T = land.TURF * (.78 + .50 * v) * (1 + (u - .5) * [.55, .20, -.30]); gravel = ST(fbm(flat(x, z, .23), 3, 71), .50, .62) * .70; deep = ST(-3.0 - y, 0, 1.0); snow = ST(y + 5.0 * (fbm(flat(x, z, .16), 2, 74) - .5), 12.6, 13.4) * ST(n[:, 1], .60, .80); heath = (ST(fbm(flat(x, z, .47), 3, 72), .56, .66) * ST(y, .3, 2.0))[:, None]; T = T * (1 - .55 * heath) + np.array([.44, .345, .175]) * .55 * heath; bare = np.maximum(np.maximum(np.maximum(gravel, deep), 1 - ST(n[:, 1], .55, .80)), snow); C = land.SCREE * (.80 + .36 * v) * np.where((y < WATER + .1)[:, None], .82, 1.0); C = C * (1 - snow[:, None]) + np.array([.90, .93, .97]) * snow[:, None]
    return np.clip(T * (1 - bare[:, None]) + C * bare[:, None], 0, 1), bare


def sod(M, V, N, F): t, b = soil_tint(V, N); M.add("soil", V, N, V[:, [0, 2]] * 0, F, t, b * 0 + np.minimum(b, .7), "field", raw=True, shadow=False)      # the turf that hangs over the edge of a rock


def soil_sheet(M, xs, zs, f, g, skip=None, sink=None, e=None):
    """A piece of the height field. COLOR = tint, mask = how bare it is (gravel, rock, snow) instead of turf; heath is browner, snow stays above ten metres."""
    X, Z = np.meshgrid(xs, zs); Y = f(X, Z) - (0 if sink is None else sink(X, Z)); N = land.normal(f, X, Z, e or max(.09, (xs[1] - xs[0]) * .6)); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2
    if skip is not None: a = a[~skip(mx, mz)]
    if not len(a): return
    turn = np.abs(Y.ravel()[a] - Y.ravel()[a + c + 1]) > np.abs(Y.ravel()[a + 1] - Y.ravel()[a + c]); p, q = a[~turn], a[turn]; F = np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)]); used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]
    n = N.reshape(-1, 3)[used]; tint, bare = soil_tint(P, n)
    M.add("soil", P, n, P[:, [0, 2]] * 0, inv.reshape(-1, 3), tint, bare, g, raw=True, shadow=False)


def ground(M):
    """Turf, gravel, rock and the bed of the torrent, as far as one can see."""
    xs = grid((-13, -5, .50), (-5, 6.7, .28), (6.85, 7.15, .15), (7.3, 12.7, .30), (12.85, 13.15, .15), (13.3, 24, .30), (24, 36, .50), (2.96, 3.04, .08)); zs = grid((-19, -9, .60), (-9, -3, .50), (-3, 18, .28), (18, 27, .40), (4.94, 5.06, .06), (10.94, 11.06, .06), (1.96, 2.04, .08)); soil_sheet(M, xs, zs, land.wild, "field", STONE_, ROAD_)
    inner = lambda x, z: (x > -12.0) & (x < 35.0) & (z > -18.0) & (z < 26.0); soil_sheet(M, grid((-60, 112, 1.6)), grid((-72, 62, 1.6)), land.wild, "fieldfar", inner, lambda x, z: .06 * ((x > -13) & (x < 36) & (z > -19) & (z < 27)))


def rims(M):
    """The faces of rock: both walls of the gorge, the drop round the plateau, the two steps behind the pass."""
    def top(P, f, k=.16):
        P = np.asarray(P, float); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); at = lambda q: np.stack([np.interp(q, run, P[:, 0]), np.interp(q, run, P[:, 1])], -1)
        def go(s): p = at(s); t = unit(np.array([at(s + .3) - at(s - .3)])[0]); return f(p[:, 0] + t[:, 1] * k, p[:, 1] - t[:, 0] * k)
        return go
    wt, et = land.west_top, land.east_top; g_ = np.array([(7.0, 18.0), (7.0, -.05)]); bare_road = lambda M, V, N, F: sod(M, V, N, F[~((V[F][:, :, 0].max(1) > 3.9) & (V[F][:, :, 2].max(1) > 5.98) & (V[F][:, :, 2].min(1) < 9.02))]); crag(M, g_, top(g_, wt), -6.1, 1, .19, .46, damp=land.BED + .3, cap=.85, turf=bare_road); g_ = np.array([(7.0, .0)] + [tuple(p) for p in land.GORGE_W[2:]] + [(14.2, -19.8), (12.4, -20.8), (9.0, -21.4)]); crag(M, g_, top(g_, wt), -6.1, 21, .13, .34, (1.9, 2.5), .34, bench=2.6, damp=land.BED + .3, cap=.85, turf=sod)
    e_ = land.GORGE_E[::-1]; e_ = e_[e_[:, 1] < 18.01]; hi = top(e_, et); n_ = np.concatenate([e_[e_[:, 1] < -.05], [(13.0, .0)]]); crag(M, n_, top(n_, et), -6.1, 22, .13, .34, (1.9, 2.5), .34, bench=2.6, damp=land.BED + .3, cap=.85, turf=sod); e_ = np.array([(13.0, -.05), (13.0, 18.0)]); hi = top(e_, et); crag(M, e_, lambda s: np.where((np.interp(s, *_line(e_)) > .0) & (np.interp(s, *_line(e_)) < 11.0), -1.35, hi(s)), -6.1, 2, .19, .46, damp=land.BED + .3, cap=.85, turf=sod)
    w = land.WEST_RIM[::-1]; w = w[(w[:, 1] > -8) | (w[:, 0] < -8)]; crag(M, w, top(w, wt), -9.6, 3, .16, .62, (1.35, 1.6), .32, cap=.85, turf=sod); s = land.EAST_RIM[land.EAST_RIM[:, 0] < 46]; crag(M, s, top(s, et), -9.6, 4, .16, .62, (1.35, 1.6), .32, cap=.85, turf=sod)
    a = land.STEP1[(land.STEP1[:, 0] > -9) & (land.STEP1[:, 0] < 7.2)]; a = np.concatenate([[(-9.6, 3.4)], a[:-1] if a[-1][0] > 7.01 else a, [(7.0, 2.0)]]); a = np.concatenate([a[a[:, 0] < 0], [(0, 3.0), (2.85, 3.0), (3.0, 2.9), (3.0, 2.12), (3.1, 2.0), (7.0, 2.0)]]); crag(M, a, top(a, wt), lambda s: np.where(np.interp(s, *_line(a, 0)) > 3.0, L2 - .1, L1 - .5), 5, .10, .30, (.95, .85), .22, cap=.85, turf=sod)
    b = land.STEP2[(land.STEP2[:, 0] > -9.5) & (land.STEP2[:, 0] < 8.45)]; crag(M, b, top(b, wt), lambda s: land.CRAG1 - .5 + 0 * s, 6, .12, .40, (1.1, 1.0), .26, cap=.85, turf=sod)
    for x0, x1, sd in ((-6.0, 1.0, 7), (4.0, 7.0, 8)): crag(M, [(x0, 11.0), (x1, 11.0)], lambda s, x0=x0: wt(x0 + s, 0 * s + 10.8), -.25, sd, .05, .20, (.62, .52), .15, cap=.85, turf=sod)
    crag(M, [(4.98, 5.0), (7.0, 5.0)], L2, L1 - .15, 9, .05, .20, (.62, .52), .15, cap=.85, turf=sod)
    for i, (P, h, f) in enumerate((([(24.2, -1.4), (25.6, .4), (26.0, 3.2), (27.6, 5.6)], 1.7, 1.6), ([(28.8, -3.2), (30.2, .6), (30.4, 4.2), (32.6, 8.0), (33.0, 11.6)], 2.4, 2.2), ([(27.0, 10.4), (28.6, 13.0), (31.0, 15.0)], 1.5, 1.4), ([(35.0, -6.0), (37.4, -1.0), (38.6, 5.0), (41.6, 10.0), (43.0, 16.0)], 3.4, 3.4), ([(15.0, -3.6), (18.6, -4.3), (22.6, -3.9)], 1.7, 1.2))): Q = soft_line(P); crag(M, Q, lambda s, Q=Q, h=h: et(np.interp(s, *_line(Q, 0)) + .4, np.interp(s, *_line(Q))) + h * np.sin(np.pi * np.clip(s / _line(Q)[0][-1], .02, .98)) ** .5 * .62, lambda s, Q=Q, f=f: et(np.interp(s, *_line(Q, 0)) - .3, np.interp(s, *_line(Q))) - f * .5, 20 + i, .14, .45, (1.1, 1.1), .28, cap=1.1, tops=-.12, turf=sod)


def _line(P, k=1): P = np.asarray(P, float); return np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]), P[:, k]


# --- stone: walls, steps, paving ------------------------------------------------------------------------------------------------------------------------
def terraces(M):
    """The three levels of the fort: walls of granite, stairs, low parapets."""
    s5, s11, w13, w21 = south(13.0, 0, 5.0), south(13.0, 0, 11.0), west(13.0, 0, 0.0), west(21.0, 0, 5.0)
    bankwall(M, s5, 0, .80, P2 + .02, L1 - .15, 1); bankwall(M, s5, 3.22, 5.90, P2 + .02, L1 - .15, 2); bankwall(M, w21, -.02, 6.0, P2 + .02, L1 - .15, 3); bankwall(M, south(21.0, 0, 11.0), 0, 3.05, P2 + .02, -.15, 4); bankwall(M, s11, 7.10, 8.0, P1 + .02, -.15, 5)
    bankwall(M, w13, -.6, 5.02, P2 + .02, -1.75, 6); bankwall(M, w13, 5.02, 6.9, P1 + .02, -1.75, 7); bankwall(M, w13, 9.1, 11.0, P1 + .02, -1.75, 8); quoin(M, 21.0, 11.0, -1, 1, -.1, P2 - .14, h=.31, long=.56, short=.32); quoin(M, 13.0, 5.0, -1, 1, P1, P2 - .14, h=.31, long=.52, short=.30); quoin(M, 13.0, 11.0, -1, 1, -1.6, P1 - .14, h=.31, long=.52, short=.30)
    M.solid(13.02, -6, -1, 24, L2 - .02, 4.98); M.solid(21.02, -.4, 4.9, 24.4, L2 - .02, 10.98); M.solid(13.02, -6, 5, 21, L1 - .02, 10.98)
    flight(M, 19, 21, 5, 6, L1, L2, 1); flight(M, 18, 20, 11, 12, 0, L1, 2); flight(M, 13, 14, 11, 12, 0, L1, 3); flight(M, 3, 5, 5, 6, L1, L2, 4, cheeks=False); flight(M, 1, 4, 11, 12, 0, L1, 5, cheeks=False)
    for a, b, y, sd in (((13.14, 2.05), (13.14, 4.98), P2, 1), ((16.26, 4.87), (18.72, 4.87), P2, 2), ((21.13, 5.12), (21.13, 10.72), P2, 3), ((13.14, 5.04), (13.14, 6.55), P1, 4), ((13.14, 9.45), (13.14, 10.95), P1, 5), ((20.14, 10.87), (20.90, 10.87), P1, 6), ((23.86, 2.9), (23.86, 9.2), P2, 7)): parapet(M, a, b, y - .02, .40, .24, sd)
    no = lambda x, z: sym(x, z) not in "2=yxWM" or sym(x, z) == "M" and z > 10; calm = PAVE * 1.02; paving(M, 13, 24, 2, 11, P2, calm * 1.03, skip=lambda x, z: no(x, z) or level(x, z) < L2, spread=.045); paving(M, 13, 21, 5, 11, P1, calm, skip=lambda x, z: no(x, z) or level(x, z) != L1, spread=.045)
    sub = lambda a, b, c, d, y: M.box("stone", ((a + b) / 2, y + land.PAVED - .05, (c + d) / 2), (b - a, .02, d - c), MORTAR * .80, bevel=0, g="flat", shadow=False); sub(13, 24, 2, 5, L2); sub(21, 24, 5, 11, L2); sub(13, 14, 5, 11, L1); sub(13, 21, 6, 9, L1); sub(16, 19, 5, 6, L1); sub(18, 21, 9, 11, L1)
    paving(M, 4, 7, 6, 9, P1, calm, skip=lambda x, z: sym(x, z) != "=" or x < 5, spread=.06); sub(5, 7, 6, 9, L1 - .01)


def buildings(M):
    fort_hall(M); fort_tower(M, (22.5, 1.5)); barracks(M); hut(M, 0.0, 3.0); viaduct(M, 7.0, 13.0, 7.0, 9.0, P1, 2, land.BED - .3); rope_bridge(M, 7.0, 13.0, 14.5, .03, land.SAG)
    POSTS.extend([(9.4, 8.0, 10.6, 8.0, 1.2)])
    banner(M, south(13.0, 0, 5.03), 4.1, P2 - .22, .52, .72, d=.10, sway=.3) if False else None
    for x, z, y, sd in ((6.72, 6.70, P1, 1), (6.72, 9.30, P1, 2), (13.30, 6.70, P1, 3), (13.30, 9.30, P1, 4)): lamp(lamp_stone(M, (x, y - .03, z), 1.02, 0, sd), 1.35, 4.8, .075)
    STANDS.update({(6, 6): (.34, .50), (6, 9): (.36, .62), (13, 6): (.66, .50), (13, 9): (.66, .62)})
    pole_banner(M, (18.72, P2, 4.62), 2.9, .56, 1.35, seed=1); pole_banner(M, (13.42, P2, 2.42), 3.0, .56, 1.4, seed=2); STANDS[(18, 4)] = (.34, .50); STANDS[(13, 2)] = (.62, .66)


def machines(M):
    rock_gate(M, 14.0, 6.0, L1 + .02, L2 + .02); STANDS[(17, 4)] = (.42, .46); pull_post(M, (13.40, P1, 5.36), 0); STANDS[(13, 5)] = (.66, .68)
    lift(M, 21.0, 11.0, 0.0, L2); STANDS[(22, 9)] = (.50, .56); pull_post(M, (23.68, 0, 12.30), 0); STANDS[(23, 12)] = (.40, .60); STANDS[(21, 11)] = (.50, .54); STANDS[(22, 11)] = (.50, .54)


def yard(M):
    """What the engineers have ready: stone, timber, one side of a field bridge. All of it in one block; and the marks of the road."""
    truss(M, (18.45, 0, 13.45), 0, 2.75, .80, 1); ashlar_stack(M, (17.88, 0, 14.50), 0, 1); timber_pile(M, (19.35, 0, 14.48), 0, 1.15, 2, 4); stone_sledge(M, (21.6, 0, 16.55), 188, 1); ashlar_stack(M, (22.85, 0, 17.45), 8, 3, (2, 1))
    ibex_statue(M, (6.42, L1, 5.52), 0, 1.0); waymark(M, (.50, 0, 11.62), 2.2, 8, 1); waymark(M, (-1.3, gy(-1.3, 6.2), 6.2), 2.3, -10, 2); bench(M, (16.9, P2, 2.36), 0, 1.3) if False else None
    boulders(M, [(5.42, L1, 5.55, .72), (5.82, L1, 5.30, .42), (4.52, .0, 11.50, .62), (4.80, .0, 11.80, .34), (5.55, L1, 10.52, .66), (6.45, L1, 10.45, .80), (6.80, L1, 10.80, .42), (.45, 0, 14.5, .70), (.50, 0, 15.5, .58), (.85, 0, 14.95, .36), (3.45, 0, 16.55, .86), (4.45, 0, 16.75, .66), (3.75, 0, 17.40, .62), (4.60, 0, 17.55, .46), (23.45, 0, 15.5, .66), (22.35, 0, 16.75, .38), (23.5, 0, 16.6, .56), (13.5, 0, 17.5, .62), (14.45, 0, 17.55, .74), (13.95, 0, 17.80, .40), (18.5, 0, 17.55, .60), (19.5, 0, 17.50, .78), (20.4, 0, 17.6, .50), (21.45, 0, 17.6, .56), (19.95, 0, 17.80, .36)], 3)
    rail(M, [(13.12, 0, 12.1), (13.12, 0, 13.75)], .52, 1, .85); rail(M, [(13.12, 0, 15.3), (13.12, 0, 16.95)], .52, 2, .85); rail(M, [(6.90, 0, 12.0), (6.90, 0, 13.75)], .52, 3, .85); rail(M, [(6.90, 0, 15.3), (6.90, 0, 17.6)], .52, 4, .85)


def torrent(M):
    """The water in the gorge: falls at its head, a fall down the wall, boulders, the lip where it drops into the clouds."""
    c, h = land.torrent(np.array([land.HEAD, land.LIP])); fall(M, c[0] - h[0], c[0] + h[0], land.HEAD + .05, -1.70, land.BED + .55, 7, 1, .7); fall(M, c[1] - h[1] - .2, c[1] + h[1] + .2, land.LIP, WATER, -11.0, 8, 2, .9); r = np.random.default_rng(6)
    top = np.array([13.55, 2.55, -2.75]); [goods.JETS.append((np.array([13.15 + r.uniform(-.05, .08), 1.95 - .1 * k, -2.75 + (k - 1.5) * .30]), np.array([12.05 + r.uniform(-.1, .1), land.BED + .5, -2.55 + (k - 1.5) * .36]), .34 * r.uniform(.8, 1.1))) for k in range(4)]; STREAMS.append((np.array([(14.6 - .35 * i, 2.36 - .09 * i, -3.6 + .16 * i) for i in range(5)]), np.array([(14.9 - .35 * i, 2.36 - .09 * i, -2.7 + .10 * i) for i in range(5)])))
    z = np.linspace(-15.0, land.HEAD, 12); a, b = land.torrent(z); STREAMS.append((np.stack([a - b - .15, 0 * z - 1.72, z], 1), np.stack([a + b + .15, 0 * z - 1.72, z], 1)))
    P = []
    for z in np.arange(-7.4, 22.0, .82): c, h = (float(q) for q in land.torrent(z)); [P.append((c + sg * h * r.uniform(.80, 1.35), land.bed(z) + .52, z + r.uniform(-.3, .3), r.uniform(.35, .95))) for sg in (-1, 1) if r.random() < .78 and not 6.2 < z < 10.0]; P.append((c + r.uniform(-.5, .5) * h, land.bed(z) + .50, z, r.uniform(.42, .74))) if r.random() < .35 and not 5.5 < z < 10.5 else None
    boulders(M, P, 8, rgb("#9a9ea3")); POSTS.extend([(x, z, s * .52) for x, y, z, s in P])


# --- the forest ------------------------------------------------------------------------------------------------------------------------------------
SPRUCES = [(-7.6, -.6, 6.6), (-5.2, 1.5, 5.4), (-3.4, .2, 6.2), (-1.4, 1.5, 4.6), (.5, .2, 5.4), (1.7, 1.2, 3.8), (-6.4, -4.6, 7.2), (-3.0, -4.4, 6.4), (.6, -4.8, 6.8), (3.6, -5.4, 5.8), (5.4, -.4, 4.2), (6.6, -7.4, 5.6),
           (14.6, -5.6, 5.2), (17.2, -6.4, 6.4), (20.0, -5.8, 5.6), (24.2, -5.2, 6.8), (27.2, -2.6, 6.2), (26.6, 1.6, 5.0), (29.4, 1.0, 6.6), (28.6, 7.6, 5.4), (31.6, 4.6, 6.8), (29.6, 11.4, 5.6), (32.6, 9.4, 6.6), (28.4, 16.2, 4.8), (31.4, 14.6, 6.0), (30.2, 19.0, 5.2), (34.6, 13.4, 6.8), (25.4, -8.6, 7.0), (22.0, -9.4, 6.4), (30.8, -5.4, 7.2)]
def near_trees(M):
    [spruce(M, (x, gy(x, z) - .10, z), h, 11 + i, lean=((i * 7 % 5 - 2) * .006, 0)) for i, (x, z, h) in enumerate(SPRUCES)]
    [larch(M, (x, gy(x, z) - .08, z), h, 31 + i) for i, (x, z, h) in enumerate(((3.7, .9, 4.4), (-1.9, 3.75, 3.8), (25.5, 4.6, 4.6), (27.2, 12.9, 4.4), (16.0, -3.0, 4.0), (-4.6, 5.2, 3.9), (33.0, 18.0, 4.8)))]
    [spruce(M, (x, gy(x, z) - .10, z), h, 21 + i) for i, (x, z, h) in enumerate(((16.5, -16.0, 2.9), (15.5, -14.2, 2.3), (20.3, -15.4, 3.4)))]          # at the head of the valley, over the clouds
    r = np.random.default_rng(12)                                                 # below the rim: only the tips look over it
    for i, (x, z, top) in enumerate(((-6.6, 10.8, -1.3), (-8.2, 8.0, -.9), (-5.6, 14.6, -1.7), (-7.6, 13.0, -2.2), (-5.4, 18.4, -2.0), (-3.6, 21.6, -2.0), (-1.2, 23.0, -2.4), (1.6, 22.2, -1.9), (4.0, 23.0, -2.6), (15.0, 23.2, -2.2), (17.4, 22.2, -1.8), (20.2, 23.6, -2.2), (23.2, 23.2, -1.7), (26.0, 25.0, -2.0), (29.0, 25.2, -1.6), (-10.4, 5.0, -1.2), (32.4, 27.4, -1.8))): h = r.uniform(4.8, 6.0); spruce(M, (x, top - h, z), h, 60 + i, tag="")


def far_trees(M):
    r = np.random.default_rng(22); spots = []
    for _ in range(5000):
        x, z = r.uniform(24, 74), r.uniform(-22, 34)
        if float(land.rim(land.EAST, x, z)) > 1.4 and (x > 34 or z < -9) and all((x - a) ** 2 + (z - b) ** 2 > 7.5 for a, b in spots): spots.append((x, z))
        if len(spots) >= 60: break
    [spruce(M, (x, gy(x, z) - .2, z), r.uniform(5.2, 7.6), 90 + i, near=False) for i, (x, z) in enumerate(spots)]
    X, Z = r.uniform(34, 108, 1500), r.uniform(-38, 58, 1500); k = (land.rim(land.EAST, X, Z) > 2) & (fbm(flat(X, Z, .07), 2, 9) > .42) & (X > 46); X, Z = X[k][:260], Z[k][:260]; forest(M, np.stack([X, land.wild(X, Z) - .4, Z], 1), r.uniform(6, 10, len(X)), 3, name="wood", stretch=1.333)


def undergrowth(M):
    """Dwarf pine, bilberry, tufts of grass: at the foot of walls and rocks, never on a way."""
    r = np.random.default_rng(31)
    for i, (x, z, s) in enumerate(((5.30, 5.72, .52), (6.05, 10.22, .62), (5.22, 10.22, .44), (4.20, 11.35, .36), (3.95, 16.95, .74), (3.25, 17.55, .50), (4.95, 16.30, .40), (14.05, 17.35, .62), (23.75, 15.95, .55), (22.95, 16.35, .48), (18.95, 17.85, .55), (20.75, 17.25, .50), (.25, 14.95, .50), (23.6, 17.0, .5))): dwarf(M, (x, gy(x, z) - .04, z), s, i, n=2)
    for i, (x, z, s) in enumerate(((-1.2, 8.8, .8), (-2.6, 9.8, 1.0), (-1.6, 13.6, .9), (-2.3, 15.2, .7), (-1.0, 17.4, 1.0), (1.2, 18.8, .9), (3.2, 19.3, .7), (5.6, 18.7, .8), (14.6, 18.9, .8), (16.8, 19.2, 1.0), (19.2, 18.8, .7), (22.0, 19.4, 1.0), (24.8, 17.4, .9), (25.4, 14.6, .8), (24.7, 12.4, .7), (26.6, 18.8, 1.1), (24.6, 19.0, .8), (25.2, 8.2, .8), (24.9, 6.0, .6), (-3.2, 7.2, .9), (4.9, 1.7, .7), (6.3, 1.6, .5), (-.6, 2.6, .7), (5.6, -1.8, .9), (7.0, -2.8, .7), (14.0, -1.5, .7), (18.4, -1.9, .8), (21.8, -2.2, .9), (24.6, -1.0, .7), (26.6, 9.2, .9), (28.0, 14.2, .9))): dwarf(M, (x, gy(x, z) - .05, z), s, 40 + i)
    for x, z, s in ((5.65, 5.85, .34), (4.65, 11.25, .30), (6.55, 10.1, .34), (.75, 15.65, .34), (4.75, 17.15, .36), (14.75, 17.2, .32), (21.25, 17.25, .32), (23.15, 15.25, .30), (-.8, 9.6, .5), (-1.8, 12.4, .5), (24.6, 13.6, .5), (25.0, 16.0, .5), (2.4, 18.6, .5), (17.8, 18.5, .5), (-.5, 5.95, .4)): blades(M, (x, gy(x, z) - .03, z), s, "berry", n=1, g="leaf", sway=.2)
    X, Z = r.uniform(-9, 34, 5200), r.uniform(-7, 20, 5200); S = land.symbols(X, Z); Y = land.surface(X, Z, True); on = (S == " ") & (np.maximum(land.rim(land.WEST, X, Z), land.rim(land.EAST, X, Z)) > .35) & (fbm(flat(X, Z, .33), 3, 88) > .46) & ~((X > 12.8) & (X < 24.3) & (Z > -1.2) & (Z < 11.2)); meadow(M, np.stack([X, Y, Z], 1)[on][:430], 5)
    for (x0, z0, x1, z1, n) in ((.05, 11.02, .95, 11.3, 5), (4.1, 11.05, 6.9, 11.22, 9), (.0, 17.2, 2.9, 17.95, 9), (5.0, 17.3, 6.8, 17.95, 6), (3.0, 16.05, 5.0, 16.3, 6), (.05, 9.2, .5, 10.9, 5), (5.0, 10.05, 6.8, 10.3, 5), (13.2, 17.1, 15.0, 17.95, 6), (18.1, 17.1, 23.9, 17.95, 14), (23.2, 13.2, 23.95, 15.0, 5), (.02, 13.2, .5, 16.0, 6)): meadow(M, [(x, gy(x, z), z) for x, z in zip(r.uniform(x0, x1, n), r.uniform(z0, z1, n))], int(x0 * 7 + z0), .15, .3)
    P = [(-.9, 11.6, .8), (-2.8, 12.6, 1.0), (-1.9, 17.0, .7), (.8, 19.2, .9), (6.0, 19.2, .8), (13.8, 18.7, .7), (18.2, 19.0, .9), (24.9, 11.6, 1.0), (25.6, 13.4, .7), (25.0, 18.6, .9), (24.7, 7.2, .7), (24.8, 4.0, .6), (-1.6, 5.4, .7), (27.6, 17.6, 1.2), (29.2, 14.0, 1.1), (26.0, 11.0, .8), (13.6, -1.2, .7), (16.4, -1.7, .6), (20.6, -2.6, .8), (2.4, 1.2, .8), (5.9, 1.2, .5), (-3.4, 2.4, .8), (30.6, 17.0, 1.3)]; boulders(M, [(x, gy(x, z), z, s) for x, z, s in P], 9)


# --- what lies far off ----------------------------------------------------------------------------------------------------------------------------
AHEAD, SIDE = np.array([.5, 0, -.866]), np.array([.866, 0, .5])          # of the picture
def peak(M, f, r_, top, wide, seed, foot=-13.0, snow=.45, haze=0.0, long=1.4, n=60, m=32):
    """A mountain in the sea of clouds: a summit with two or three shoulders, arêtes between them, flat faces of rock where it is steep, snow above and in
    the gullies. f metres ahead, r_ to the right of the board. Only the side that looks at the board is built."""
    c = np.array([12.0, 0, 9.0]) + AHEAD * f + SIDE * r_; k = np.random.default_rng(seed); H_ = top - foot; U, W_ = np.meshgrid(np.linspace(-1, 1, n + 1) * long, np.linspace(.22, -1.0, m + 1)); U = U + k.uniform(-.35, .35, U.shape) * 2 * long / n * (np.abs(U) < long * .99); W_ = W_ + k.uniform(-.35, .35, U.shape) * 1.2 / m
    tops_ = [(k.uniform(-.06, .06), 0.0, 1.0, 1.0)] + [(sg * k.uniform(.26, .52) * long * .7, k.uniform(-.22, .05), k.uniform(.50, .80), k.uniform(.85, 1.15)) for sg in (-1, 1, k.choice([-1, 1]))]; Q = np.stack([U * 1.0 + seed * 1.7, 0 * U, W_ * 1.0], -1); wu, ww = (fbm(Q * 3.0, 2, seed) - .5) * .30, (fbm(Q * 3.0 + 9, 2, seed + 1) - .5) * .30; y = np.zeros(U.shape)
    for u0, w0, h0, st in tops_:                                                  # each summit falls away in ribs
        du, dw = U + wu - u0, W_ + ww - w0; a = np.arctan2(dw, du); rib = np.abs(np.sin(a * 2.5 + seed + h0 * 9)) * .55 + np.abs(np.sin(a * 5.5 + seed * 2.0)) * .25; d = np.hypot(du, dw * 1.15); y = np.maximum(y, h0 * (1.03 - d * 1.05 * st * (1.0 + .55 * (1 - rib)) - .10 * np.minimum(d * 9, 1) * (1 - rib)))
    y = np.clip(y + (fbm(Q * 7.0, 3, seed + 2) - .5) * .16 * np.minimum((1.04 - y) * 4, 1), 0, 1.05); V = SIDE * (U * wide)[..., None] + UP * (foot + H_ * y)[..., None] + AHEAD * (W_ * wide)[..., None] + c; i = (np.arange(m)[:, None] * (n + 1) + np.arange(n)[None]).ravel(); F = np.concatenate([np.stack([i, i + 1, i + n + 2], 1), np.stack([i, i + n + 2, i + n + 1], 1)]); V = V.reshape(-1, 3); h = y.ravel()
    F = F[(h[F] > .16).any(1)]; fn = unit(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); turn = fn[:, 1] < 0; F[turn] = F[turn][:, ::-1]; fn[turn] *= -1; hm, mid = h[F].mean(1), V[F].mean(1); no = fbm(mid * [1, 1.4, 1] * 5.0 / wide + seed, 2, seed + 3); s = ST(hm + (no - .5) * .22 + (fn[:, 1] - .56) * 1.25, snow - .07, snow + .07)[:, None]; T = rgb("#6f7785") * (.66 + .62 * k.random(len(F)))[:, None] * (1 - s) + np.array([.90, .93, .98]) * (.94 + .06 * k.random(len(F)))[:, None] * s; T = T * (1 - haze) + np.array([.62, .72, .86]) * haze
    soft_ = np.zeros_like(V); [np.add.at(soft_, F[:, i_], fn) for i_ in range(3)]; soft_ = unit(soft_)
    for kd, on in (("rock", s[:, 0] < .5), ("pave", s[:, 0] >= .5)):              # mask 1 on the rock: no turf up there
        if on.any(): G_ = F[on]; q = V[G_].reshape(-1, 3); M.add(kd, q, unit(np.repeat(fn[on], 3, 0) * (.8 if kd == "rock" else .35) + soft_[G_].reshape(-1, 3) * .6), np.stack([(q - c) @ SIDE, q[:, 1]], -1) * min(4.0 / wide, .4), np.arange(len(q)).reshape(-1, 3), np.clip(np.repeat(T[on], 3, 0), 0, 1), 1.0 if kd == "rock" else 0.0, "far", shadow=False, exact=True)


def peaks(M):
    """Three rows of summits: islands in the clouds for the battle view, and behind them the high range that only the low view shows."""
    for i, (f, r_, top, w, s) in enumerate(((60, -21, 6.6, 13.5, .60), (68, -51, 4.8, 12, .60), (60, 13, 2.2, 9, .66), (76, 38, 5.0, 13, .58), (112, -38, 2.6, 15, .52), (124, -5, 3.4, 17, .50), (118, -82, 2.0, 16, .54), (128, 40, 3.0, 18, .50), (196, -30, 1.6, 21, .46), (204, -78, 2.0, 22, .46), (206, 22, 1.8, 22, .46), (198, 78, 2.2, 22, .46))): peak(M, f, r_, top, w, 40 + i, snow=s, haze=min(.12 + f / 700, .34))
    for i, (f, r_, top, w) in enumerate(((250, -118, 40, 92), (300, -34, 62, 110), (268, 42, 44, 88), (340, 104, 70, 130), (350, -190, 58, 130), (330, 210, 60, 130))): peak(M, f, r_, top, w, 70 + i, -30, .50, .06, 1.35, 76, 40)
    r = np.random.default_rng(5)                                                  # crags that only just look out of the clouds, with a few trees on them
    for i, (f, r_, top, w) in enumerate(((34, -17, -4.6, 6.0), (44, -28, -3.4, 9.0), (40, 0, -5.0, 6.5), (28, -36, -4.4, 8.0), (52, 12, -4.2, 9.0), (4, -34, -5.6, 7.0), (-22, -26, -6.0, 6.0))): peak(M, f, r_, top, w, 90 + i, -12.0, 1.4, 0, 1.3, 24, 12); c = np.array([12.0, 0, 9.0]) + AHEAD * f + SIDE * r_; k = 9; a = r.uniform(0, 6.28, k); q = r.uniform(.10, .42, k) * w; spires(M, np.stack([c[0] + np.cos(a) * q, top - 7.4 * q / w * 1.0 - .8, c[2] + np.sin(a) * q], 1), r.uniform(2.6, 4.2, k), i)


def living(M):
    """Running water: shaders/jet and pool draw it. COLOR = number of the piece, size, kind."""
    was, M.tag, M.at = (M.tag, M.at), "", None
    for i, (a, b, w) in enumerate(goods.JETS): n = 7; t = np.linspace(0, 1, n); c = a + (b - a) * np.stack([t, 0 * t, t], 1) + np.outer((b - a)[1] * t ** 2, UP); e = (w * (.62 + .45 * t))[:, None]; q = np.concatenate([c - RIGHT * e, c + RIGHT * e]); k = np.arange(n - 1); L = float(np.linalg.norm(b - a)); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t * L], 1), np.stack([0 * t + 1, t * L], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(L / 2, 1), 0], 1.0, "jet", raw=True)
    for i, (c, r_, n, kind) in enumerate(goods.POOLS): a = (np.arange(n) + .5) * 2 * np.pi / n; q = np.concatenate([c[None], c + np.stack([np.sin(a), 0 * a, np.cos(a)], 1) * r_]); k = np.arange(n); M.add("bark", q, np.repeat(UP[None], n + 1, 0), np.concatenate([[[0, 0]], np.stack([np.sin(a), np.cos(a)], 1)]), np.stack([0 * k, k + 1, (k + 1) % n + 1], 1), [min(r_ / 4, 1), i * .13 % 1, kind / 4], np.concatenate([[0.0], np.ones(n)]), "pool", raw=True)
    for i, (a, b) in enumerate(STREAMS): n = len(a); q = np.concatenate([a, (a + b) / 2, b]); k = np.arange(n - 1); z = np.concatenate([a[:, 2]] * 3); u = np.repeat([-1, 0, 1.0], n); M.add("bark", q, np.repeat(UP[None], 3 * n, 0), np.stack([u, z], 1), np.concatenate([np.stack([k + o, k + n + o, k + n + 1 + o], 1) for o in (0, n)] + [np.stack([k + o, k + n + 1 + o, k + 1 + o], 1) for o in (0, n)]), [.4, i * .13 % 1, .25], np.abs(u), "pool", raw=True)
    M.tag, M.at = was


ALL = lambda: (ground, rims, terraces, buildings, machines, yard, torrent, near_trees, far_trees, undergrowth, peaks, living)


def build(only=None):
    [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, POSTS, goods.JETS, goods.POOLS, STREAMS)]; M = Kit()
    for f in ALL():
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time, sys
    t = time.time(); [q.clear() for q in (FIRES, LAMPS)]; M = Kit()
    for f in ALL(): a = time.time(); n0 = sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v); f(M); print("%-14s %7d triangles %5.1f s" % (f.__name__, sum(len(p[5]) for k, v in M.parts.items() if "shade" not in k for p in v) - n0, time.time() - a), flush=True)
    n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, len(LAMPS), len(FIRES), list(MOVES)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])])
