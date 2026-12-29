"""MAP_K7, the small mountain fort, at full size: x east, y up, z south, one tile and one step = 1 m, figures are 1 m tall. The rules read
data/maps/map_k7.json; this file builds the same board in stone. The camera looks from the south-west, so what is tall stands in the north and
east (keep, towers, crag) and what lies in front grows downwards (gorge, curtain wall, valley).

Groups: world = ground and everything low, fort = masonry that may hide a figure and is opened round it, wood = trunks, keep = what stands
behind the board, land = rock and slopes, far = mountains, leaf / farleaf / sprig = flora.py, fence and chest = things the battle changes."""
import json, os
from arch import *
from flora import *
import flora

MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../data/maps/map_k7.json"), encoding="utf-8")); ROWS = MAP["grid_rows"]; W, H = 18, 14
WATER, DEEP = -1.04, -15.0
PIVOTS = dict(fence=[12.5, 1.0, 7.5], chest=[14.5, 2.0, 3.36])
BODIES = []                                                                        # plain boxes that can hide a figure: name, x0, x1, y0, y1, z0, z1
MOSS = np.array([.70, .80, .46])
CLOTHRED = "#8a2f26"


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def lev(x, z): t = MAP["tile_legend"].get(sym(x, z)); return (0.0, 0.0) if t is None else tuple(float(v) for v in (reversed(t["connects_elevations"]) if "connects_elevations" in t else (t["elevation"],) * 2))
def nz(x, z, f, o=3, s=0): x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return fbm(np.stack([x, 0 * x, z], -1) * f, o, s)
def ease(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


# --- ground ---------------------------------------------------------------------------------------------------------------------------------------
def track(x, z):
    """0 on the paved middle of the road, 1 on open ground."""
    c = 8.5 + 1.5 * np.sin((z - 13) * .16) * np.clip((z - 13) / 5, 0, 3); half = np.where(z < 12, 3.3, np.interp(z, [12, 14, 19], [3.0, 2.1, 1.5])); return np.clip((np.abs(x - c) - half + 1.8 * (nz(x, z, .9, 3, 5) - .5)) * 1.3 + .5, 0, 1)


def south(x, z):
    """The near bank: level under the board, falling away to the south and, over the rim, to the valley in the west; a wooded slope in the east."""
    x, z = np.asarray(x, float), np.asarray(z, float); d = np.clip(np.maximum(z - 14, 0), 0, 60); y = -.10 * d ** 1.18 + (nz(x, z, .10, 4, 5) - .5) * 2.6 * ease(1, 12, d); e = np.clip(x - 15.6, 0, 40); y = y + .62 * e ** 1.08 * ease(0, 3, e) + (nz(x, z, .35, 3, 6) - .5) * 1.4 * ease(0, 4, e); return y + .10 * (nz(x, z, 1.6, 2, 8) - .5) * ease(0, 1, np.maximum(np.maximum(-x, x - 18), z - 14) + .6)


def sheet(K, x0, x1, z0, z1, st, f, base="dirt", blend=("moor", lambda x, z: np.clip((nz(x, z, .30, 3, 9) - .34) * 5, 0, 1)), keep=None, g="land", tint=1.0):
    X, Z = np.meshgrid(np.linspace(x0, x1, int(round((x1 - x0) / st)) + 1), np.linspace(z0, z1, int(round((z1 - z0) / st)) + 1)); Y = f(X, Z); c = lambda a: (a[1:, 1:] + a[:-1, :-1]) / 2
    K.grid(base, np.stack([X, Y, Z], -1), np.stack([X, Z], -1), tint, 0, g, flip=False, lock=True, keep=None if keep is None else keep(c(X), c(Z)), blend=(blend[0], blend[1](X, Z)))


def face(K, pts, top, bot, lean=1.0, amp=.8, st=.42, rows=None, g="land", tint=1.0, seed=0, mat="rock", over=.10):
    """A rock wall along points (x, z); it looks to the right of the way. top, bot: height, or a function of (x, z). Broken into ledges."""
    p = np.asarray(pts, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = np.linspace(0, L[-1], max(2, int(L[-1] / st)) + 1); x, z = np.interp(s, L, p[:, 0]), np.interp(s, L, p[:, 1]); t = unit(np.stack([np.gradient(x), 0 * x, np.gradient(z)], 1)); t = unit(sum(np.roll(t, k, 0) for k in (-1, 0, 1)) if len(t) > 4 else t); t[0], t[-1] = t[1], t[-2]; out = np.stack([-t[:, 2], 0 * x, t[:, 0]], 1)
    ev = lambda q: np.array([float(q(a, b)) for a, b in zip(x, z)]) if callable(q) else np.full(len(x), float(q)); yt, yb = ev(top), ev(bot); m = rows or max(3, int((yt - yb).max() / st)); v = np.linspace(0, 1, m + 1)[:, None]; Y = yt + (yb - yt) * v; B = np.stack([np.broadcast_to(x, Y.shape), Y, np.broadcast_to(z, Y.shape)], -1)
    n1 = fbm(B * [.55, .42, .55] + seed, 3, 70 + seed); n2 = fbm(B * [1.5, 1.1, 1.5] + seed, 2, 71 + seed); step_ = (np.floor(Y * .9 + 2.2 * n1) - Y * .9 - 2.2 * n1 + .5) * .34; d = lean * v ** .85 + amp * ((n1 - .5) * 2.0 + (n2 - .5) * .7 + step_ * .6) * np.clip(v * 6, 0, 1) - over * (v < 1e-6)
    P = B + out * d[..., None]; run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[len(P) // 2], axis=0), axis=1))]; K.grid(mat, P, np.stack([np.broadcast_to(run, Y.shape), yt.max() - Y + lean * v * .4], -1), tint, 0, g, n=_side(P, out)); return P


def _side(P, out): n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); return n * np.where((n * out).sum(-1).mean() < 0, -1, 1)


def boulders(K, pts, s, y=None, g="land", tint=1.0, sub=2):
    for x, z in pts: q = s * R.uniform(.7, 1.35); K.rock((x, (y(x, z) if callable(y) else y) + q * .16, z), (q * 1.3, q * .9, q * 1.05), vary(tint, .10), "rock", sub, .42, g)


def floors(K):
    q = np.random.default_rng(9); wear = lambda X, Z: np.clip((nz(X, Z, .7, 3, 12) - .60) * 3.4, 0, .55)
    for z in range(H):
        for x in range(W):
            s = sym(x, z)
            if s in "CVSsLm0": continue
            y = 1.0 if (x, z) in ((12, 6), (12, 8)) else lev(x, z)[0]; t = q.uniform(.95, 1.06)      # the cross wall stands on the court
            if s == "M": flat(K, x, x + 1, z, z + 1, y, "dirt", .98, 4, ("litter" if (x + z) % 3 else "moor", lambda X, Z: np.clip((nz(X, Z, .8, 3, 9) - .30) * 4, 0, 1)), .10)
            elif s == "b": flat(K, x, x + 1, z, z + 1, y, "pave", np.array([1.0, .98, .94]) * t, 4, ("dirt", lambda X, Z: wear(X, Z) * .6))
            else: flat(K, x, x + 1, z, z + 1, y, "pave", np.array([1.0, .985, .95]) * t, 4, ("dirt" if y < 1.5 else "moor", lambda X, Z: np.maximum(wear(X, Z), edge_moss(X, Z))))
    for x in (16, 17): [flat(K, x, x + 1, z, z + 1, 1.0, "dirt", 1.0, 4, ("moor", lambda X, Z: np.clip((nz(X, Z, .5, 3, 9) - .30) * 4, 0, 1)), .12) for z in (6, 7, 8)]
    # the near bank: flags sunk in earth, so that every metre can still be read, open turf and leaves beside them
    X, Z = np.meshgrid(np.arange(1.0, 16.01, .25), np.arange(11, 24.01, .25)); K.grid("pave", np.stack([X, south(X, Z) + .012 - .06 * track(X, Z) ** 3, Z], -1), np.stack([X, Z], -1), np.array([1.0, .97, .91]), 0, "world", lock=True, blend=("dirt", np.maximum(track(X, Z), .62 * np.clip((nz(X, Z, .8, 3, 13) - .45) * 4, 0, 1))))
    turf = ("moor", lambda x, z: np.clip(track(x, z) * 1.25 - .30 + (nz(x, z, .7, 3, 9) - .5) * 1.3, 0, 1)); sheet(K, -4, 40, 11, 24, .4, south, "dirt", turf, lambda x, z: x > rim(z) - .2); sheet(K, -6, 60, 24, 60, 1.2, south, "dirt", turf, lambda x, z: x > rim(z) - .8)
    for x, z in ((2, 11), (3, 11), (14, 11), (15, 11), (3, 12), (13, 12), (14, 12), (5, 13), (12, 13)): flat(K, x, x + 1, z, z + 1, .035, "dirt", .98, 4, ("litter", lambda X, Z: np.clip((nz(X, Z, .8, 3, 19) - .26) * 4 * ragged(X, Z, x, z), 0, 1)), .05)


def ragged(X, Z, x, z): return np.clip(1.15 - 1.9 * np.maximum(np.abs(X - x - .5), np.abs(Z - z - .5)) + .8 * (nz(X, Z, 2.1, 2, 4) - .5), .1, 1)
def edge_moss(X, Z): return np.clip(1 - np.minimum(np.abs(Z - 6.0), np.minimum(np.abs(Z - 1.0), np.abs(X - 3.0))) / .34, 0, 1) * np.clip((nz(X, Z, 1.4, 2, 14) - .40) * 3.4, 0, .8)
def rim(z): z = np.asarray(z, float); return -1.7 - 1.5 * (fbm(np.stack([0 * z, 0 * z, z * .33], -1), 3, 21)) - .10 * np.clip(z - 14, 0, 40)


# --- the gorge, the crag, the valley ---------------------------------------------------------------------------------------------------------------
def rocks(K):
    K.g = "land"; bed = lambda x, z: WATER - .55 + .5 * (nz(x, z, .9, 3, 12) - .5) + np.clip(x - 18, 0, 30) * .16; sheet(K, -2.2, 34, 8.4, 11.8, .5, bed, "rock", ("dirt", lambda x, z: 0 * x + .3))
    stream = lambda x, z: bed(x, z) - .3
    face(K, [(-2.4, 11.0), (2, 11.08), (6.4, 11.02)][::-1], .02, stream, .42, .34, .30, 8, seed=1); face(K, [(10.6, 11.02), (14, 11.05), (17, 11.1), (22, 11.2), (34, 10.6)][::-1], lambda x, z: south(x, 11.1), stream, .35, .50, .34, 9, seed=2)       # near bank, seen from behind its edge
    face(K, [(-1.4, 8.95), (2.2, 8.9), (5.05, 8.98)], lambda x, z: np.interp(x, [-1.4, 2, 3], [-.4, .3, 1.0]), stream, .50, .42, .28, 9, seed=3); face(K, [(12.95, 8.98), (15.2, 8.95), (17.6, 9.0), (20, 8.8), (26, 8.9), (34, 8.4)], lambda x, z: np.interp(x, [13, 16, 17.6, 20, 26, 34], [1, 1, 2.6, 5.4, 8, 10]), stream, .45, .55, .32, 14, seed=4)
    # the crag in the east: it closes the picture behind the court
    crag = lambda x, z: 4.6 + 2.6 * nz(x, z, .22, 3, 33) + np.clip(8 - z, 0, 20) * .30; face(K, [(17.2, -9), (17.7, -4), (17.4, 1.0), (17.5, 4.0), (17.2, 6.4), (17.9, 8.2), (18.4, 9.0)], crag, lambda x, z: 1.0 if z > 5.6 else 1.6, 1.0, .85, .36, 15, seed=5)
    up = lambda x, z: 5.6 + 2.0 * (nz(x, z, .16, 4, 34) - .5) + .52 * np.clip(x - 17, 0, 60) ** 1.02 + np.clip(8 - z, 0, 30) * .22; sheet(K, 17.0, 62, -40, 8.8, .8, lambda x, z: np.minimum(up(x, z), crag(x, z) + .02 + 1.2 * np.clip(x - 17.5, 0, 50)) - .0, "dirt", ("moor", lambda x, z: np.clip((nz(x, z, .3, 3, 9) - .25) * 5, 0, 1)), lambda x, z: x > 17.6 - .0 * z)
    # the head of the gorge: rock closes it, the slopes of both sides meet behind
    head = lambda x, z: (1 - ease(8.6, 11.3, z)) * np.minimum(up(x, 8.8), crag(x, 8.8) + .02 + 1.2 * np.clip(x - 17.5, 0, 50)) + ease(8.6, 11.3, z) * south(x, 11.1); sheet(K, 21.6, 62, 8.2, 11.6, .4, head, "dirt", ("moor", lambda x, z: np.clip((nz(x, z, .3, 3, 9) - .25) * 5, 0, 1))); face(K, [(22.3, 11.7), (21.7, 10.6), (21.8, 9.4), (22.4, 8.2)], lambda x, z: float(head(x, z)), WATER - .4, .7, .7, .40, 14, seed=9)
    # earth under and beside the court, so that nothing gapes between the walls and the crag
    under = ("moor", lambda x, z: np.clip((nz(x, z, .5, 3, 9) - .30) * 4, 0, 1)); sheet(K, 10.2, 18.6, 5.9, 8.9, .3, lambda x, z: 0 * x + .965, "dirt", under); sheet(K, 3.0, 6.9, 5.9, 8.9, .3, lambda x, z: 0 * x + .965, "dirt", under); sheet(K, 14.95, 18.6, -7, 6.0, .35, lambda x, z: 1.0 + .22 * nz(x, z, .7, 3, 6), "dirt", under)
    K.panel("rock", frS(8.74), 12.9, 19.5, WATER - 1.2, .97, res=.4, tint=.8)              # behind the broken rock: no daylight between it and the wall
    # west: ledge under the wall, then the drop into the valley
    ledge = lambda x, z: np.interp(x, [-3, 0, 2.2], [-.75, -.15, .3]) + .35 * (nz(x, z, .8, 3, 36) - .5); sheet(K, -3.0, 3.2, -9, 9.0, .35, lambda x, z: np.where(z > 8.2, ledge(x, z) - (z - 8.2) * .4, ledge(x, z)), "rock", ("moor", lambda x, z: np.clip((nz(x, z, .6, 3, 37) - .36) * 4, 0, 1)), lambda x, z: x > rim(z) - .1)
    hill = lambda x, z: ledge(x, z) + ease(-2.4, 5, x) * (.9 + .30 * np.clip(-9 - z, 0, 40) ** 1.05 + 1.6 * (nz(x, z, .12, 4, 39) - .5) * ease(0, 6, -9 - z)); sheet(K, -4, 19, -40, -7.6, .7, hill, "dirt", ("moor", lambda x, z: np.clip((nz(x, z, .3, 3, 9) - .25) * 5, 0, 1)), lambda x, z: x > rim(z) - .3)
    zs = np.arange(-34, 60.1, 1.0); drop = lambda a: [(float(rim(z)) + .15, float(z)) for z in a]; face(K, drop(zs[zs <= 8.9]), lambda x, z: float(ledge(x, z)), DEEP, 3.6, 1.5, .55, 22, seed=6); face(K, [(float(rim(8.9)) + .15, 8.9), (-2.9, 9.4), (-2.8, 10.4), (float(rim(11.0)) + .15, 11.0)], WATER - .35, DEEP, 3.4, .9, .45, 20, seed=7); face(K, drop(zs[zs >= 11]), lambda x, z: float(south(x, z)) + .02, DEEP, 3.6, 1.5, .55, 22, seed=8)
    floor_ = lambda x, z: DEEP - .4 + 2.4 * (nz(x, z, .10, 4, 12) - .5) + .0045 * np.clip(-x - 12, 0, 60) ** 2; sheet(K, -64, -3, -70, 70, 2.0, floor_, "dirt", ("moor", lambda x, z: np.clip((nz(x, z, .15, 3, 9) - .28) * 5, 0, 1)))
    boulders(K, [(-.6, 8.2), (.7, 8.0), (1.6, 8.7), (-.9, 5.4), (.4, 6.6), (-1.3, 2.6), (.2, 3.4), (1.1, 5.3), (-.8, -.6)], .75, lambda x, z: float(ledge(np.array(x), np.array(z)))); boulders(K, [(1.4, 11.6), (.3, 11.7), (-.8, 12.4), (.6, 13.2), (-.6, 14.4), (1.7, 13.7), (16.6, 11.7), (17.4, 12.6), (16.4, 13.5)], .7, lambda x, z: float(south(x, z)))
    boulders(K, [(x, z) for x, z in zip(R.uniform(-1.5, 17, 34), R.choice([9.35, 9.5, 10.55, 10.75], 34) + R.normal(0, .08, 34)) if not 6.2 < x < 10.8], .42, WATER - .25, tint=.86); boulders(K, [(18.2, 9.6), (19.0, 10.5), (20.2, 9.7), (21.6, 10.4), (23, 9.8)], .9, -.9, tint=.9)
    boulders(K, [(17.0, 6.2), (17.2, 7.6), (16.9, 8.5), (16.2, 8.6)], .8, .95); boulders(K, [(R.uniform(-1, 4), R.uniform(15, 26)) for _ in range(9)] + [(R.uniform(12, 24), R.uniform(14.6, 26)) for _ in range(14)], .7, lambda x, z: float(south(x, z)))
    model(K, "mossy_boulder_01", (3.42, .96, 8.60), 14, w=.92, tint=np.array([1.0, .97, .90])); model(K, "mossy_boulder_01", (16.2, -.03, 12.4), 100, w=1.3); model(K, "mossy_boulder_01", (.9, -.10, 12.5), 210, w=1.2); K.g = "world"


# --- the curtain wall over the gorge, the bridge ----------------------------------------------------------------------------------------------------------
def kerb(K, a, b, y, z, teeth=(), g="world"):
    """The low edge of a ward: a line of dressed blocks, pale so that the step can be read, with a few merlons between."""
    n = max(1, int(round((b - a) / .62))); p = (b - a) / n
    for i in range(n): K.box("trim", (a + p * (i + .5), y + .045, z), (p - .012, .13, .30), vary(PALE * 1.05, .05), None, .022, g=g)
    for s in teeth: K.box("ashlar", (s, y + .24, z), (.46, .30, .26), vary(BLACK, .06), None, .018, drop="D", g="fort"); K.box("trim", (s, y + .42, z), (.54, .07, .34), vary(PALE, .06), None, .02, g="fort")


def gorge_wall(K):
    fr = globals()["frS"](9.0)
    for a, b in ((5.0, 7.0), (10.0, 13.0)):
        K.panel("block", fr, a, b, WATER - .9, -.15, .02, BLACK * .98, batter=.12); K.ledge("trim", [(a, 9.02), (b, 9.02)], -.16, STRING, (.08, .12), PALE, caps=False); K.panel("ashlar", fr, a, b, -.06, .90, 0, BLACK); K.ledge("trim", [(a, 9.0), (b, 9.0)], .80, CORNICE, (.12, .20), PALE)
        kerb(K, a, b, 1.0, 8.92, (a + .35, b - .35) if b < 8 else (10.35, 12.65))
    for s in (5.3, 10.45, 12.6): buttress(K, fr, s, WATER - .9, .70, .50, .44, None, 2)
    for s in (6.2, 11.5): slit(K, fr, s, .10, .5, None, 0, .5)
    # stairs of the bridge, their side walls, the bridge itself
    steps(K, 7.0, 10.0, 8.0, 9.0, 0, 1, 6, tint=1.0)
    for x, s in ((7.0, 1), (10.0, -1)): cheek(K, x - s * .05, 8.0, 9.0, 0, .20, True)
    for x, f in ((7.0, west), (10.0, east)):
        q = f(x + (-.12 if x == 7 else .12)); a, b = ((8.7, 11.35) if x == 7 else (-11.35, -8.7)); c = 10.05 if x == 7 else -10.05; h = Hole(c, WATER - .8, 1.5, 1.72, "round"); K.wall("ashlar", q, a, b, WATER - .8, -.10, [h], 0, BLACK); K.sweep("trim", *K.around(h, q, 0, 9), ORDER, (.17, .06), PALE); K.reveal("block", q, h, 0, -3.24 if x == 7 else -.3, BLACK * .85, sill=False); K.ledge("trim", [(x + (-.12 if x == 7 else .12), 8.7), (x + (-.12 if x == 7 else .12), 11.35)][:: 1 if x > 7 else -1][::-1], -.14, STRING, (.07, .12), PALE, caps=False)
        for i in range(4): K.box("trim", (x + (-.06 if x == 7 else .06), .10, 9.28 + .58 * i), (.24, .28, .565), vary(PALE, .06), None, .028)              # low parapet: the board stays free
        for z in (9.02, 11.28): K.box("ashlar", (x + (-.14 if x == 7 else .14), -.2, z), (.44, 1.5, .44), BLACK, None, .02, cut=.3); K.box("trim", (x + (-.14 if x == 7 else .14), .58, z), (.54, .10, .54), PALE, None, .025)
    for x in (6.84, 10.16): K.box("ashlar", (x, .47, 8.84), (.32, 1.0, .32), BLACK, None, .01)                 # solid between the stairs and the curtain wall
    for x, z in ((6.86, 11.28), (10.14, 11.28), (6.86, 9.02), (10.14, 9.02)): model(K, "bridge_lamp_pillar_01", (x, .62, z), 0, h=.80 if z > 10 else .74); fire((x, 1.16, z), .55, 4.0, .05)


# --- court ------------------------------------------------------------------------------------------------------------------------------------------
def court(K):
    fr = frS(6.0)
    for a, b in ((3.0, 6.0), (10.0, 13.0), (14.0, 15.0)):                                # wall between court and terrace
        K.wall("ashlar", fr, a, b, 1.0, 1.86, (), 0, BLACK, res=.25); K.ledge("trim", [(a, 6.0), (b, 6.0)], 1.0, PLINTH, (.06, .10), PALE); K.ledge("trim", [(a, 6.0), (b, 6.0)], 1.80, CORNICE, (.10, .20), PALE); kerb(K, a, b, 2.0, 5.90)
        for s in np.arange(a + .32, b - .1, .92): K.box("ashlar", (s, 2.27, 5.86), (.46, .36, .26), vary(BLACK, .06), None, .018, drop="D", g="fort"); K.box("trim", (s, 2.47, 5.86), (.53, .07, .34), vary(PALE, .06), None, .02, g="fort")
    for s in (3.1, 4.9, 11.0, 12.86, 14.2): buttress(K, fr, s, 1.0, 1.84, .34, .13, None, 1)
    ivy(K, fr, 3.2, 5.0, 1.05, 2.1, 16); ivy(K, fr, 11.2, 12.8, 1.0, 2.1, 14); ivy(K, fr, 14.2, 15.0, 1.0, 2.0, 7)
    # the niche of the ladder: a dressed gap in the wall
    K.wall("ashlar", frS(5.32), 13.0, 14.0, 1.0, 1.90, (), 0, BLACK * .92, res=.25); flat(K, 13, 14, 5.32, 6.0, 1.0, "pave", .96, 3, ("dirt", lambda X, Z: 0 * X + .2)); flat(K, 13, 14, 5.0, 5.32, 2.0, "pave", 1.0, 2); K.box("trim", (13.5, 1.955, 5.28), (1.0, .11, .26), PALE * 1.06, None, .02)
    for f, a, b in ((east(13.0), -6.0, -5.32), (west(14.0), 5.32, 6.0)): K.panel("ashlar", f, a, b, 1.0, 1.98, 0, BLACK * .95)
    for x in (13.0, 14.0): quoins(K, x, 6.0, -1 if x == 13 else 1, -1, 1.0, 1.98, a=.34, b=.24)
    model(K, "wooden_ladder_01", (13.5, 1.0, 5.66), 0, h=1.42, tint=np.array([1.12, 1.0, .86]))
    # cross wall with the gap that the barricade closes
    for z0, z1 in ((6.02, 6.98), (8.04, 8.86)):
        x0, x1, t = 12.24, 12.72, 1.50; shaft(K, x0, x1, z0, z1, 1.0, t, "rubble", "fort", BLACK, None, .25); flat_top(K, x0, x1, z0, z1, t); [K.box("trim", ((x0 + x1) / 2, t + .04, z0 + (z1 - z0) * (i + .5) / 2), (x1 - x0 + .10, .10, (z1 - z0) / 2 - .01), vary(PALE, .06), None, .025, g="fort") for i in range(2)]; BODIES.append(["fort", x0, x1, 1.0, t + .08, z0, z1])
        for z in (z0, z1): quoins(K, x0, z, 1, 1 if z == z0 else -1, 1.0, t, "fort", a=.24, b=.20); quoins(K, x1, z, -1, 1 if z == z0 else -1, 1.0, t, "fort", a=.24, b=.20)
    ivy(K, west(12.22), 6.1, 6.9, 1.0, 1.8, 8); model(K, "wooden_barricade_01", (12.5, 1.0, 7.5), 90, size=(1.0, .78, .70), tint=np.array([1.14, 1.0, .84]), g="fence")
    # two columns of an older hall, at the edges of their tiles
    for x, z, h, s in ((5.20, 6.26, 1.30, 1), (10.82, 6.26, 1.62, -1)):
        c = np.array([x, 1.0, z]); K.box("trim", c + UP * .07, (.40, .14, .40), vary(PALE, .05), None, .025, g="fort"); K.lathe("trim", c + UP * .14, [(0, .17), (.05, .175), (.09, .145), (.10, .135), (h - .30, .122)], PALE, 18, g="fort", fine=.2); K.rock(c + UP * (h - .13), (.25, .16, .25), PALE, "trim", 2, .3, "fort"); BODIES.append(["fort", x - .15, x + .15, 1.0, 1 + h, z - .15, z + .15])
        for k in range(3): K.lathe("trim", c + np.array([0, .44 + .36 * k, 0]), [(0, .128), (.012, .134), (.024, .128)], PALE * .9, 18, g="fort", cap=(False, False))
        model(K, "stone_rubble_pillar_01", c + [s * .0, 0, -.02], 30 if s > 0 else 200, w=.60, tint=np.array([1.0, .95, .84])); ivy(K, Frame((x - .2, 0, z + .13), (1, 0, 0)), .05, .35, 1.0, 1.0 + h * .8, 7, hang=False)
    # what people left lying about, all of it at the rims
    model(K, "barrel_cart_01", (3.48, 1.0, 6.52), 30, w=1.0, tint=np.array([1.2, 1.05, .88])); model(K, "grain_sheaf_01", (3.16, 1.0, 6.18), 20, h=.46); model(K, "crate_sack_stack_01", (3.5, 2.0, 5.38), 12, h=.62); model(K, "arrow_case_01", (5.45, 2.0, 5.42), 24, w=.58); model(K, "produce_basket_01", (4.24, 2.0, 5.34), -20, w=.40); model(K, "bread_tray_01", (4.72, 2.0, 5.44), 10, w=.40)
    model(K, "barrel_cluster_01", (10.55, 2.0, 5.44), 0, w=.66); model(K, "field_drum_01", (11.38, 2.0, 5.42), 0, w=.42); model(K, "signal_horn_01", (11.86, 2.0, 5.46), 24, w=.34); model(K, "tent_roll_01", (12.45, 2.0, 5.38), 8, w=.62); model(K, "waterskins_01", (14.44, 2.0, 5.42), -15, w=.52); model(K, "weapon_rack_01", (11.45, 1.0, 6.17), 0, h=.82); model(K, "hand_quern_01", (14.62, 1.0, 6.24), 0, w=.34); model(K, "grain_sheaf_01", (14.90, 1.0, 6.22), 80, h=.44)
    # the corner under the crag: cooking place, wood, washing
    y = 1.02; model(K, "iron_brazier_01", (16.45, y, 7.0), 0, w=.66); flame((16.45, y + .50, 7.0), .42, .70); fire((16.45, y + .95, 7.0), 2.0, 7.0); model(K, "wash_tub_01", (16.9, y, 7.9), 20, w=.66); model(K, "tent_roll_01", (16.2, y, 6.28), 60, w=.66); model(K, "travel_pack_01", (16.75, y, 6.35), -30, h=.46); model(K, "copper_ewer_01", (16.0, y, 7.55), 0, h=.32); model(K, "lantern_post_01", (15.94, y - .02, 8.62), 200, h=1.75); fire((15.75, y + 1.25, 8.7), .6, 4.2, .05)


def flat_top(K, x0, x1, z0, z1, y, mat="trim", g="fort"): X, Z = np.meshgrid(np.linspace(x0, x1, 4), np.linspace(z0, z1, 4)); K.grid(mat, np.stack([X, 0 * X + y, Z], -1), None, PALE * .9, 0, g, n=np.broadcast_to(UP, X.shape + (3,)))


# --- the gate over x = 7..8, y = 4 --------------------------------------------------------------------------------------------------------------------
def gate(K):
    steps(K, 7.0, 9.0, 5.0, 6.0, 1, 2, 6, tint=1.0); K.g = "fort"; zf, zb, t = 5.62, 4.26, 4.36
    for x0, x1 in ((6.02, 6.98), (9.02, 9.98)):                                         # two turrets on the wall tiles beside the stairs
        z0, z1, y1 = 5.02, 5.94, 4.10; h = [slit(K, frS(z1), (x0 + x1) / 2, 2.75, .55, "fort", 0, .6)]; shaft(K, x0, x1, z0, z1, 1.0, y1, "ashlar", "fort", BLACK, None, .25); K.ledge("trim", rect(x0, x1, z0, z1), 1.0, PLINTH, (.06, .16), PALE, "fort", True); K.ledge("trim", rect(x0, x1, z0, z1), 2.30, STRING, (.05, .09), PALE, "fort", True)
        for x, sx in ((x0, 1), (x1, -1)): quoins(K, x, z1, sx, -1, 1.16, y1 - .1, "fort", a=.30, b=.20)
        crown(K, x0, x1, z0, z1, y1 - .22, .11, .24, "fort", .24, .30); BODIES.append(["fort", x0 - .1, x1 + .1, 1.0, y1 + .62, z0 - .1, z1 + .1])
    h = Hole(8.0, 1.0, 2.04, 2.86, "round"); K.wall("ashlar", frS(zf), 6.98, 9.02, 1.0, t, [h], 0, BLACK, "fort", .25); K.reveal("ashlar", frS(zf), h, 0, zb - zf, BLACK * .92, "fort", False); K.sweep("trim", *K.around(h, frS(zf), 0, 11), ORDER, (.20, .10), PALE, "fort")
    hb = Hole(-8.0, 2.0, 2.04, 1.86, "round"); K.wall("ashlar", north(zb), -9.22, -6.78, 2.0, t, [hb], 0, BLACK, "fort", .25); K.sweep("trim", *K.around(hb, north(zb), 0, 11), ORDER, (.17, .08), PALE, "fort"); [K.panel("ashlar", west(6.78), zb, 5.02, 2.0, t, 0, BLACK, "fort"), K.panel("ashlar", east(9.22), -5.02, -zb, 2.0, t, 0, BLACK, "fort")]
    for s in np.linspace(-.90, .90, 7) + 8: k = np.sqrt(max(0, 1.02 ** 2 - (s - 8) ** 2)); K.beam("iron", (s, 2.84 + k + .1, 5.30), (s, 2.62 + k * .72 + .12, 5.30), .045, .035, 1.1, up=(0, 0, 1), g="fort"); K.lathe("iron", (s, 2.52 + k * .72 + .12, 5.30), [(0, .004), (.12, .035)], 1.1, 6, g="fort")       # portcullis, drawn up
    K.beam("iron", (7.16, 3.44, 5.30), (8.84, 3.44, 5.30), .05, .04, 1.1, g="fort"); K.ledge("trim", [(6.98, zf), (9.02, zf)], t - .16, CORNICE, (.12, .20), PALE, "fort", caps=False); K.panel("ashlar", frS(zf), 6.98, 9.02, t, t + .22, .06, BLACK, "fort"); merlons(K, frS(zf), 7.0, 9.0, t + .22, .06, .40, .22, .32, .22, "fort"); K.ledge("trim", [(9.22, zb), (6.78, zb)], t - .10, STRING, (.07, .12), PALE, "fort", caps=False); flat_top(K, 6.78, 9.22, zb, zf, t + .02, "pave"); merlons(K, north(zb), -9.2, -6.8, t + .02, 0, .40, .26, .28, .20, "fort")
    K.plate("trim", frS(zf), np.array([(-.17, .20), (.17, .20), (.17, -.04), (0, -.24), (-.17, -.04)]) + [8.0, 4.08], .07, PALE, .02, g="fort", bevel=.02); K.plate("cloth", frS(zf), np.array([(-.12, .15), (.12, .15), (.12, -.03), (0, -.18), (-.12, -.03)]) + [8.0, 4.08], .02, rgb(CLOTHRED) * CLOTH, .09, g="fort")
    BODIES.append(["fort", 6.78, 9.22, 3.5, t + .55, zb, zf]); BODIES.append(["fort", 6.78, 7.12, 2.0, 3.5, zb, zf]); BODIES.append(["fort", 8.88, 9.22, 2.0, 3.5, zb, zf])
    for x in (6.5, 9.5): model(K, "wall_torch_01", (x, 1.86, 5.99), 0, h=.52, g="props"); flame((x, 2.42, 6.14), .22, .40); fire((x, 2.62, 6.36), 1.25, 5.6, .06)
    for x in (6.5, 9.5): banner(K, frS(5.96), x, 3.66 + .16, .42, .82, .05, .95)
    K.g = "world"


# --- terrace -----------------------------------------------------------------------------------------------------------------------------------------
def terrace(K):
    wall_w = west(2.12)                                                                    # curtain wall in the west: sheer to the ledge, low parapet
    K.panel("block", wall_w, -2, 6.0, -.9, .60, 0, BLACK * .96, batter=.12); K.ledge("trim", [(2.12, -2), (2.12, 6.0)], .58, STRING, (.09, .13), PALE, caps=False); K.panel("ashlar", wall_w, -2, 6.0, .70, 1.95, 0, BLACK); corbels(K, wall_w, 0.0, 6.0, 1.56, .16, .34, .42, .13); K.ledge("trim", [(1.96, 0), (1.96, 6.0)], 1.90, STRING, (.05, .10), PALE, caps=False); K.panel("ashlar", west(1.96), 0, 6.0, 1.95, 2.22, 0, BLACK, "fort"); K.panel("ashlar", east(2.20), -6, 0, 2.0, 2.22, 0, BLACK, "fort", .5); merlons(K, west(1.96), .1, 5.95, 2.22, 0, .44, .32, .34, .24, "fort"); K.box("trim", (2.08, 2.225, 3.0), (.26, .05, 6.0), PALE, None, .01, g="fort", cut=.5)
    for z in (.9, 3.2, 5.55): buttress(K, wall_w, z, -.9, 1.3, .60, .46, None, 2)
    for z in (2.0, 4.4): slit(K, wall_w, z, .84, .6, None, 0, .5)
    K.panel("ashlar", frS(6.0), 1.96, 3.0, -.8, 2.22, 0, BLACK); merlons(K, frS(6.0), 2.0, 3.0, 2.22, 0, .40, .2, .34, .24, "fort"); flat(K, 2.0, 3.0, 5, 6, 2.0, "pave", .95, 3); K.panel("block", frS(6.02), 1.9, 3.0, -.9, .6, 0, BLACK * .96, batter=.1); K.ledge("trim", [(1.96, 6.0), (3.0, 6.0)], .58, STRING, (.08, .12), PALE, caps=False); ivy(K, wall_w, 3.4, 5.4, -.4, 1.4, 26); ivy(K, wall_w, .6, 2.0, .2, 1.6, 14); ivy(K, frS(6.0), 2.0, 3.0, .0, 1.9, 14)
    for a in (3, 2): flat(K, a, a + 1, 0, 1, 2.0, "pave", .95, 3)
    # east: a stout parapet before the crag
    K.panel("ashlar", west(15.10), 1.0, 5.0, 2.0, 2.92, 0, BLACK, "keep"); merlons(K, west(15.10), 1.05, 5.0, 2.92, 0, .46, .30, .42, .30, "keep"); K.ledge("trim", [(15.10, 1), (15.10, 5.0)], 2.84, STRING, (.06, .10), PALE, "keep", caps=False); K.ledge("trim", [(15.10, 1), (15.10, 5.0)], 2.0, PLINTH, (.06, .10), PALE, "keep", caps=False); [flat(K, 15, 17.4, z, z + 1, 2.0, "dirt", 1.0, 3, ("moor", lambda X, Z: 0 * X + .8)) for z in range(1, 5)]; K.panel("ashlar", frS(5.0), 15.0, 17.6, 1.0, 2.92, 0, BLACK, "keep"); merlons(K, frS(5.0), 15.1, 17.4, 2.92, 0, .46, .30, .42, .30, "keep"); K.panel("ashlar", frS(6.0), 15.0, 15.02, 1, 2, 0, BLACK); K.panel("ashlar", west(15.0), 5.0, 6.0, 1.0, 2.0, 0, BLACK); K.panel("ashlar", east(15.0), -6.0, -5.0, 1.0, 2.0, 0, BLACK); ivy(K, frS(5.0), 15.4, 17.2, 1.0, 3.0, 26); ivy(K, west(15.10), 3.0, 4.9, 2.0, 3.1, 14)
    # signal fire on its plinth, tile (6, 2)
    x0, x1, z0, z1 = 6.14, 6.86, 2.14, 2.86; shaft(K, x0, x1, z0, z1, 2.0, 2.52, "ashlar", "fort", BLACK, None, .25); K.ledge("trim", rect(x0, x1, z0, z1), 2.0, PLINTH, (.06, .12), PALE, "fort", True); K.box("trim", (6.5, 2.56, 2.5), (.86, .10, .86), PALE, None, .03, g="fort"); model(K, "iron_brazier_01", (6.5, 2.60, 2.5), 20, w=.62); flame((6.5, 3.06, 2.5), .44, .78); fire((6.5, 3.5, 2.5), 2.6, 8.5); BODIES.append(["fort", x0, x1, 2.0, 2.6, z0, z1])
    # throne, tile (10, 1): a stone seat under a red cloth, with a runner towards the gate
    K.box("trim", (10.5, 2.05, 1.18), (1.06, .10, .50), PALE, None, .025); K.box("trim", (10.5, 2.27, 1.16), (.62, .36, .36), PALE, None, .025); K.box("trim", (10.5, 2.72, 1.03), (.62, 1.0, .12), PALE, None, .03); K.plate("trim", frS(1.09), [(10.19, 3.20), (10.81, 3.20), (10.5, 3.48)], .10, PALE, -.10, bevel=.02); K.plate("cloth", frS(1.095), [(10.27, 2.46), (10.73, 2.46), (10.73, 3.12), (10.27, 3.12)], .02, rgb(CLOTHRED) * CLOTH, 0); K.box("cloth", (10.5, 2.47, 1.18), (.50, .05, .34), rgb(CLOTHRED) * CLOTH, None, .02)
    for s in (-1, 1): K.box("trim", (10.5 + s * .29, 2.52, 1.18), (.10, .18, .34), PALE, None, .02); model(K, "lantern_post_01", (10.5 + s * .86, 2.0, .88), 0 if s < 0 else 180, h=1.5); fire((10.5 + s * .66, 3.1, .98), .6, 4.2, .05)
    X, Z = np.meshgrid(np.linspace(10.16, 10.84, 7), np.linspace(1.42, 3.96, 20)); e = np.abs(X - 10.5) > .27; K.grid("cloth", np.stack([X, 2.012 + .004 * np.sin(Z * 9 + X * 5), Z], -1), np.stack([X, Z], -1), np.where(e[..., None], rgb("#b88f45") * CLOTH, rgb(CLOTHRED) * CLOTH * .95), 0, "world", n=np.broadcast_to(UP, X.shape + (3,)))
    # stores along the north wall
    for nm, x, z, yw, k in (("weapon_rack_01", 3.62, .82, 0, dict(h=.92)), ("barrel_cluster_01", 4.72, .74, 0, dict(w=.80)), ("saddle_bundle_01", 5.7, .80, 30, dict(w=.50)), ("textile_stack_01", 8.55, .78, 0, dict(w=.50)), ("crate_sack_stack_01", 12.6, .78, -12, dict(h=.80)), ("grindstone_01", 13.5, .80, 20, dict(h=.70)), ("pannier_pair_01", 14.35, .76, 0, dict(w=.60)), ("cloth_jar_01", 12.0, .78, 0, dict(h=.36)), ("cheese_board_01", 6.35, .80, 0, dict(w=.36))): model(K, nm, (x, 2.0, z), yw, **k)
    model(K, "treasure_chest_01_hd", PIVOTS["chest"], 0, w=.70, tint=np.array([1.2, 1.05, .9]), g="chest")
    for x in range(3, 15): flat(K, x, x + 1, 0.2, 1, 2.0, "pave", .95, 3) if x > 3 else None


# --- behind the board: hall, towers, chapel -----------------------------------------------------------------------------------------------------------------
def keep(K):
    K.g = "keep"; fr = frS(.50)
    def win(f, xs, y, w, h, light=.0, head="round", power=.8): return [lancet(K, f, s, y, w, h, power, None, .26, order=.12, head=head, light=light) for s in xs]
    # north curtain wall between the towers
    for a, b in ((5.0, 7.0), (13.6, 15.4)): K.wall("ashlar", fr, a, b, 2.0, 5.0, win(fr, [(a + b) / 2], 3.1, .5, 1.0, .4), 0, BLACK); corbels(K, fr, a, b, 4.66, .18, .34, .42, .14); K.panel("ashlar", fr, a, b, 5.0, 5.34, .18, BLACK); merlons(K, fr, a + .05, b - .05, 5.34, .18, h=.44); K.ledge("trim", [(a, .5), (b, .5)], 2.0, PLINTH, (.08, .16), PALE, caps=False)
    # the hall over the throne: porch with the Tripo gate, tall windows, buttresses, steep roof
    x0, x1, z0, z1, h = 7.0, 13.6, -6.6, .30, 8.2; f = frS(z1); dr = Hole(10.5, 2.0, 1.5, 2.5, "round"); hs = win(f, (7.95, 12.75), 3.4, .72, 2.5, .7) + win(f, (9.1, 10.5, 11.9), 5.75, .66, 1.45, .3) + [dr]; hw = win(west(x0), (-5.4, -3.6, -1.8), 4.6, .66, 2.2)
    K.wall("ashlar", f, x0, x1, 2.0, h, [q for q in hs if q.y < 5 or q is dr], 0, BLACK) if False else tiers(K, "ashlar", f, x0, x1, [(2.0, 5.55, [q for q in hs if q.y < 5]), (5.55, h, [q for q in hs if q.y > 5])]); K.wall("ashlar", west(x0), z0, z1, 2.0, h, hw, 0, BLACK); K.panel("ashlar", east(x1), -z1, -z0, 2, h, 0, BLACK, None, .9)
    K.reveal("trim", f, dr, 0, -.5, PALE); K.turn = True; K.fill("timber", f, dr, -.34, np.array([.92, .80, .66])); K.turn = False; [K.beam("iron", (9.8, y, z1 - .32), (11.2, y, z1 - .32), .07, .04, 1.1) for y in (2.5, 3.3)]; K.sweep("trim", *K.around(dr, f, 0, 9), ORDER, (.22, .12), PALE); K.ledge("trim", [(x0, z1), (x1, z1)], 2.0, PLINTH, (.09, .18), PALE, caps=False); K.ledge("trim", [(x0, z1), (x1, z1)], 5.40, STRING, (.09, .14), PALE, caps=False)
    for s in (7.12, 8.62, 12.38, 13.48): buttress(K, f, s, 2.0, h - .7, .42, .34, None, 3)
    K.ledge("trim", rect(x0, x1, z0, z1), h - .3, CORNICE, (.28, .32), PALE, closed=True); gable(K, x0, x1, z0, z1, h, 4.6, "x", .36, None, 1.0); [banner(K, f, s, 5.2, .62, 1.9, .06) for s in (9.35, 11.65)]
    for x in (8.4, 10.3, 12.2):                                                          # dormers
        gable(K, x - .42, x + .42, -1.35, -.30, h + 1.05, .62, "z", .12); K.panel("timber", frS(-.30), x - .42, x + .42, h + .45, h + 1.05, 0, .8); K.box("glow", (x, h + .86, -.285), (.36, .42, .01), AMBER, None, .001, mask=.7); K.panel("ashlar", west(x - .42), -1.3, -.3, h + .5, h + 1.05, 0, BLACK)
    for x, z in ((8.0, -4.6), (13.0, -2.6)): shaft(K, x - .34, x + .34, z - .34, z + .34, h + 1.4, h + 5.9, "ashlar"); K.ledge("trim", rect(x - .34, x + .34, z - .34, z + .34), h + 5.6, CORNICE, (.10, .16), PALE, None, True); SMOKES.append((np.array([x, h + 6.2, z]), .85, .75))
    # great tower in the east, round tower in the west, bell turret
    x0, x1, z0, z1, top = 14.6, 18.4, -4.2, .60, 11.6; f = frS(z1); hs = win(f, (15.7, 17.2), 4.4, .56, 1.6, .5, "pointed") + win(f, (16.5,), 8.4, .86, 1.9, .5, "pointed"); hw = win(west(x0), (-2.9, -.9), 6.0, .56, 1.7, .0, "pointed"); tiers(K, "ashlar", f, x0, x1, [(1.0, 7.4, [q for q in hs if q.y < 7]), (7.4, top, [q for q in hs if q.y > 7])]); K.wall("ashlar", west(x0), z0, z1, 2, top, hw, 0, BLACK); K.panel("ashlar", east(x1), -z1, -z0, 1, top, 0, BLACK, None, .9); K.panel("ashlar", north(z0), -x1, -x0, 1, top, 0, BLACK, None, .9); [quoins(K, x, z1, s, -1, 1.2, top - .1, h=.34, a=.55, b=.36) for x, s in ((x0, 1), (x1, -1))]; K.ledge("trim", rect(x0, x1, z0, z1), 7.3, STRING, (.10, .15), PALE, closed=True); K.ledge("trim", rect(x0, x1, z0, z1), 2.0, PLINTH, (.10, .2), PALE, closed=True); crown(K, x0, x1, z0, z1, top, .34, .7, None, .45, .52); hip(K, x0 + .5, x1 - .5, z0 + .5, z1 - .5, top + 1.5, 3.4, .2); shaft(K, x0 + .5, x1 - .5, z0 + .5, z1 - .5, top + .7, top + 1.5); finial(K, ((x0 + x1) / 2, top + 4.9, (z0 + z1) / 2), 1.2, None, True); banner(K, f, 15.0 + 1.45, 8.0, .74, 2.4, .08)
    x, z, r, h = 3.6, -1.5, 1.72, 7.2; drum(K, x, z, [(-1.6, r + .55), (.4, r + .20), (.6, r), (h, r)], 28); ringed(K, x, z, r, h, .28, .56, .40); K.lathe("slate", (x, h + 1.0, z), [(0, r * .95), (.4, r * .82), (1.7, r * .42), (3.6, .03)], 1.0, 22, cap=(True, False)); finial(K, (x, h + 4.5, z), 1.1, None, True); K.lathe("trim", (x, 2.0, z), [(0, r + .02), (.02, r + .10), (.10, r + .12), (.18, r)], PALE, 28, cap=(False, False)); K.lathe("trim", (x, 4.7, z), [(0, r), (.05, r + .08), (.12, r + .09), (.16, r)], PALE, 28, cap=(False, False))
    for a, y in ((62, 3.0), (118, 5.2), (52, 5.4), (165, 2.8)): o = np.array([np.cos(np.radians(a)), 0, np.sin(np.radians(a))]); lancet(K, Frame(np.array([x, 0, z]) + o * (r + .045), np.cross(UP, o)), 0, y, .38, 1.0, .85, depth=.02, d=.03, order=.09, bars=False, head="round")
    x0, x1, z0, z1, h = 5.0, 7.0, -4.2, -1.6, 9.4; K.g = "keep"; shaft(K, x0, x1, z0, z1, 2.0, h, holes=dict(S=win(frS(z1), (6.0,), h - 2.0, .8, 1.5, 0, "round", .25))); K.ledge("trim", rect(x0, x1, z0, z1), h - .2, CORNICE, (.2, .24), PALE, None, True); hip(K, x0, x1, z0, z1, h, 2.6, .2); finial(K, (6.0, h + 2.6, -2.9), .9); model(K, "bronze_bell_01", (6.0, h - 1.8, z1 + .05), 0, h=.62, tint=1.1)
    ivy(K, frS(.32), 7.2, 8.5, 2.0, 5.2, 34, hang=False); ivy(K, frS(.52), 13.6, 15.2, 2.0, 4.6, 26, hang=False); ivy(K, frS(.62), 16.8, 18.2, 1.4, 6.6, 46, hang=False)
    # yard behind, so that no gap shows between the roofs
    X, Z = np.meshgrid(np.arange(-1, 26, 1.0), np.arange(-22, 1.1, 1.0)); K.grid("dirt", np.stack([X, 1.9 + 0 * X, Z], -1), np.stack([X, Z], -1), 1.0, 0, "land", lock=True, n=np.broadcast_to(UP, X.shape + (3,)), keep=np.ones((X.shape[0] - 1, X.shape[1] - 1), bool) & ((X[1:, 1:] < 18) & (X[1:, 1:] > 1.9)), blend=("moor", 0 * X + .7)); K.g = "world"


def tiers(K, mat, fr, s0, s1, rows):
    o = np.round(R.random(2) * 1024) / 256
    for y0, y1, holes in rows: K.wall(mat, fr, s0, s1, y0, y1, holes, 0, BLACK, uvo=o)


# --- growth -------------------------------------------------------------------------------------------------------------------------------------------
def growth(K):
    warm, fire_, fade = (GOLD, ORANGE), (ORANGE, RUST, RED), (GOLD, OLIVE, ORANGE); sy = lambda x, z: float(south(x, z))
    for x, z, h, t, w in ((15.75, 6.30, 3.6, fire_, .30), (14.55, 8.75, 2.2, warm, .30), (15.62, 11.66, 3.5, warm, .33), (14.72, 12.86, 3.0, fire_, .32), (2.2, 6.2, 1.5, fade, .30), (2.16, 11.5, 1.6, fade, .30)): tree(K, (x, 1.0 if z < 9 else 0.0, z), h, t, w)
    for x, z, h, t in ((18.4, 12.6, 5.2, warm), (20.5, 14.6, 5.6, fire_), (17.6, 15.6, 4.2, fade), (22.6, 12.4, 5.6, fade), (24.0, 16.5, 6, warm), (20.0, 18.0, 5, warm), (15.4, 21.5, 3.6, fire_), (17.6, 24.5, 4.2, warm), (-.2, 21.0, 3.0, warm), (2.0, 24.0, 3.4, fire_), (12.6, 26.6, 4.2, fade), (4.4, 28.0, 4.4, warm), (-2.6, 25.0, 3.6, fade)): tree(K, (x, sy(x, z) - .05, z), h, t, .36, .9)
    for x, z, h in ((19.4, 7.4, 5.6), (18.9, 5.2, 5.0), (20.8, 4.2, 6.6), (19.2, 2.6, 5.6), (21.6, 6.4, 7), (22.8, 2.6, 7.6), (24.4, 7.6, 7.2), (25, 4.6, 8)): y = crag_top(x, z); fir(K, (x, y - .2, z), h, 1.05) if (x * 10) % 3 > 1 else tree(K, (x, y - .1, z), h * .62, warm if x < 21 else fire_, .36, .8)
    n = 0
    while n < 520:                                                                        # woods on the slopes east and south-east
        x, z = Q.uniform(21, 58), Q.uniform(-36, 40)
        if 8.4 < z < 11.6 or z > 11 and x < 24 or z < 9 and x < 23: continue
        n += 1; y = crag_top(x, z) if z < 9 else sy(x, z); fir(K, (x, y - .3, z), Q.uniform(4.5, 8.5), Q.uniform(.8, 1.1), True, "farleaf") if Q.random() < .45 else far_tree(K, (x, y - .2, z), Q.uniform(3.4, 6), (GOLD, ORANGE, RUST, OLIVE)[Q.integers(4)])
    for _ in range(620): x, z = Q.uniform(-60, -9), Q.uniform(-50, 50); y = DEEP + .0045 * max(0, -x - 12) ** 2; fir(K, (x, y - .3, z), Q.uniform(4, 8), Q.uniform(.75, 1.05), True, "farleaf") if Q.random() < .55 else far_tree(K, (x, y - .2, z), Q.uniform(3, 6), (GOLD, ORANGE, RUST, OLIVE)[Q.integers(4)])
    for x, z, s in ((2.62, 7.22, .62), (2.3, 7.8, .5), (15.3, 6.75, .5), (4.28, 8.30, .50), (4.7, 8.62, .42), (3.9, 8.28, .36), (13.35, 8.34, .52), (13.8, 8.66, .46), (14.2, 8.30, .46)): bush(K, (x, 1.0, z), s, Q.choice([0, 1]) and (OLIVE, GREEN, GOLD) or (RUST, ORANGE, OLIVE))
    for x, z, s in ((2.72, 11.30, .52), (3.35, 11.28, .52), (3.76, 11.5, .4), (3.25, 12.25, .5), (3.72, 12.34, .42), (14.3, 11.25, .62), (14.8, 11.4, .5), (13.3, 12.24, .5), (13.76, 12.4, .46), (14.2, 12.3, .5), (5.24, 13.26, .48), (5.7, 13.3, .42), (12.28, 13.28, .5), (12.76, 13.4, .42), (1.6, 12.2, .6), (.6, 12.0, .6), (1.8, 13.4, .6), (4.4, 13.6, .5), (3.4, 14.0, .6), (15.7, 13.3, .8), (16.8, 14.2, 1.0), (-.6, 13.4, .8), (.8, 15.2, .8), (5.0, 15.4, .6), (12.8, 15.4, .7), (2.4, 16.4, .8), (14.8, 16.6, 1.0)): bush(K, (x, sy(x, z), z), s, [(OLIVE, GREEN), (GOLD, ORANGE), (RUST, ORANGE, OLIVE)][Q.integers(3)])
    for x, z, s in ((.8, 7.4, .8), (1.5, 6.6, .7), (.2, 5.0, .9), (1.2, 3.8, .7), (-.6, 3.0, .8), (.9, 1.6, .7), (-.2, .4, .9), (1.6, .8, .6), (-1.4, 6.6, .8), (-1.5, 1.4, .8)): bush(K, (x, -.35, z), s, (OLIVE, GREEN, GOLD))
    for x, z in ((16.6, 8.2), (17.0, 6.7), (15.4, 7.0), (15.2, 8.5)): bush(K, (x, 1, z), .5)
    # grass: along every wall foot, in the joints, thick on open ground; it moves with the wind
    for x, z, y in [(R.uniform(3, 6), 6.05 + R.uniform(0, .08), 1.0) for _ in range(9)] + [(R.uniform(10, 13), 6.06, 1.0) for _ in range(8)] + [(R.uniform(3, 7), 8.72, 1.0) for _ in range(9)] + [(R.uniform(10, 13), 8.72, 1.0) for _ in range(8)] + [(R.uniform(3, 15), 1.05, 2.0) for _ in range(12)] + [(2.4 + R.uniform(-.1, .2), R.uniform(1, 5), 2.0) for _ in range(9)] + [(14.9, R.uniform(1, 5), 2.0) for _ in range(6)]: plant(K, (x, y, z), "grass", R.uniform(.34, .62), .9)
    for z in range(H):
        for x in range(W):
            if sym(x, z) in "mM": y = lev(x, z)[0]; [plant(K, (x + Q.uniform(.06, .94), y, z + (Q.uniform(.04, .34) if k < 6 else Q.uniform(.80, .97))), ("fern", "grass", "grass", "stalk", "fern", "flower", "grass", "grass")[k], Q.uniform(.55, .85) if k < 6 else Q.uniform(.35, .5)) for k in range(8)]
    n = 0
    while n < 900:
        x, z = Q.uniform(-4, 30), 11.2 + abs(Q.normal(0, 8))
        if x < float(rim(np.array(z))) + .2 or z > 40 or float(track(np.array(x), np.array(z))) < .75 or 2 < x < 16 and z < 14 and sym(int(x), int(z)) in "0": continue
        n += 1; plant(K, (x, sy(x, z), z), ("grass", "grass", "grass", "stalk", "fern", "flower")[Q.integers(6)], Q.uniform(.5, 1.1), 1.0, 2)
    for _ in range(150): x, z = Q.uniform(-2.2, 1.9), Q.uniform(-4, 8.6); plant(K, (x, -.28 + .1 * x, z), ("grass", "stalk", "fern")[Q.integers(3)], Q.uniform(.5, 1.0), .95) if x > float(rim(np.array(z))) + .3 else None
    for _ in range(90): x, z = Q.uniform(17.6, 24), Q.uniform(-2, 8.6); plant(K, (x, crag_top(x, z) - .05, z), ("grass", "stalk", "fern")[Q.integers(3)], Q.uniform(.6, 1.2), .95)
    for x in np.r_[R.uniform(-1, 6.6, 9), R.uniform(10.8, 17, 9)]: plant(K, (x, WATER + .04, R.choice([9.28, 10.82])), "grass", R.uniform(.4, .7), .85)


def crag_top(x, z): x, z = np.array(float(x)), np.array(float(z)); c = 4.6 + 2.6 * nz(x, z, .22, 3, 33) + np.clip(8 - z, 0, 20) * .30; u = 5.6 + 2.0 * (nz(x, z, .16, 4, 34) - .5) + .52 * np.clip(x - 17, 0, 60) ** 1.02 + np.clip(8 - z, 0, 30) * .22; return float(np.minimum(u, c + .02 + 1.2 * np.clip(x - 17.5, 0, 50)))


def mountains(K):
    """Ranges behind everything, coarse and sunk in haze by the shader."""
    K.g = "far"; a, r = np.meshgrid(np.radians(np.linspace(-200, 60, 200)), np.array([62, 68, 75, 82, 90, 99, 110, 122, 136, 152, 170, 190, 215, 245])); X, Z = 8 + r * np.cos(a), r * np.sin(a); p = np.stack([X, 0 * X, Z], -1); h = 0; w = 1.0
    for k in range(5): n = 1 - np.abs(fbm(p * .015 * 2 ** k + 3.1 * k, 2, 40 + k) * 2 - 1) ** .8; h = h + w * n; w *= .5
    e = ease(-10, 40, X); h = (h - .70) * 60 * np.clip((r - 60) / 80, 0, 1) ** .9 + 16 * e - 12 * (1 - e); K.grid("rock", np.stack([X, h, Z], -1), np.stack([X, Z], -1) * .25, 1.0, 0, "far", flip=True, blend=("moor", np.clip(1.1 - h / 26, 0, 1))); K.g = "world"


def weather(K, parts):
    """Age: broad stains, streaks under ledges, moss at the water, in the north and at the foot of walls."""
    for k, p in parts.items():
        if k in ("props", "fence", "chest", "leaf", "farleaf", "sprig", "far"): continue
        V, T, M, L, up = p[0], p[3], p[4], p[5], p[1][:, 1]; s = np.isin(L, STONE); v = V[s]
        if not len(v): continue
        u = up[s]; a = .86 + .28 * fbm(v * .42 + 3, 3, 60); b = fbm(v * [2.6, .22, 2.6] + 9, 3, 61); a = a * np.where(u < .5, 1 - .30 * np.clip((b - .52) * 4, 0, 1), 1.0); t = T[s] * a[:, None]; t *= 1 + (fbm(v * .30 + 20, 2, 62)[:, None] - .5) * np.array([.18, .02, -.18])
        wet = np.clip((WATER + .75 - v[:, 1]) / .8 + (fbm(v * 1.4, 3, 63) - .5) * 1.3, 0, 1) * (v[:, 1] > -4) * (v[:, 2] > 8.2) * (v[:, 2] < 11.9); n = fbm(v * 1.1 + 5, 3, 64); foot = np.minimum(np.abs(v[:, 1] - 1.0), np.abs(v[:, 1] - 2.0)); green = np.clip((n - .50) * 5, 0, 1) * np.where(u > .6, np.where(k in ("world",), .25, .85), np.clip(1.0 - foot / .7, .12, 1)); green = np.maximum(green * (.75 if k != "keep" else .5), wet * .9)
        t = t * (1 - green[:, None]) + t * MOSS * green[:, None]; T[s] = np.clip(t, .02, 1.98); M[s] = np.maximum(M[s], wet * .7)


def build():
    K = Kit(); floors(K); rocks(K); gorge_wall(K); court(K); gate(K); terrace(K); keep(K); growth(K); mountains(K); return K


frS = lambda z, x=0.0: Frame((x, 0, z), (1, 0, 0))                                     # a wall that looks south (the name south is the near bank here)


if __name__ == "__main__":
    import time; t = time.time(); K = build(); P = K.merged(); print({k: (len(v[0]), len(v[8])) for k, v in P.items()}, round(time.time() - t, 1)); print(len(CROWNS), "crowns", len(FIRES), "fires", MODELS)
    for k, v in P.items(): assert np.isfinite(v[0]).all() and np.isfinite(v[2]).all(), k
