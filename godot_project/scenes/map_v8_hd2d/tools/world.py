"""MAP_V8, the harbour: 24 x 15 tiles of 1 m, and the town round it. Everything on the board follows data/maps/map_v8.json.
Land ends at x = 20 and z = 14; the canal (x 10 to 12) runs from the stone bridge at z = 3 into the sea. The camera looks to the north-east, so the
pictures end in the town behind the north road and, over the harbour basin, in the other half of the town. The water is drawn at run time."""
import json, os
import arch, flora, props
from arch import *
from flora import *
from kit import *
from props import model, crate

MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../data/maps/map_v8.json"), encoding="utf-8")); ROWS = MAP["grid_rows"]; W, H = 24, 15
WATER = -.80; COAST, SOUTH = 20.0, 14.0; FAR = 35.0                                   # the quays of this side and the other shore
BODIES = arch.BODIES; PRISMS = arch.PRISMS
PIVOTS = dict(lever=[8.36, .10, 8.10], span_w=[10.0, .0, 8.0], span_e=[12.0, .0, 8.0], boat_a=[3.5, WATER, 14.72], boat_b=[8.3, WATER, 16.1], boat_c=[15.3, WATER, 16.0], boat_d=[11.42, WATER, 11.7], boat_e=[22.4, WATER, 3.2], boat_f=[21.0, WATER, 11.6], wagon_body=[0, 0, 0], wagon_cover=[0, 0, 0], wagon_wheel=[0, 0, 0])
CANAL = [(10.0, 12.0, 3.0, 14.0), (10.0, 12.0, -6.4, -.2)]


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def nz(x, z, f, o=3, s=0): x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return fbm(np.stack([x, 0 * x, z], -1) * f, o, s)
def ease(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rect(x, z, a, b, c, d): return np.hypot(np.maximum(np.maximum(a - x, x - b), 0), np.maximum(np.maximum(c - z, z - d), 0))
HOUSES = [(x, z) for z in range(H) for x in range(W) if sym(x, z) in "WH"]


def quads(K, X, Z, Y, sets, g="world"):
    """One net of points, its fields dealt out to several materials: sets of (which fields, base, tint, mask)."""
    P = np.stack([X, Y, Z], -1); n = np.broadcast_to(UP, P.shape)
    for keep, mat, tint, mask in sets:
        if keep.any(): K.grid(mat, P, np.stack([X, Z], -1), tint, mask, g, n=n, lock=True, keep=keep); p = K.parts[g].pop(); used = np.unique(p[8]); K.parts[g].append(tuple(a[used] for a in p[:8]) + (np.searchsorted(used, p[8]),))


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
def board(K):
    st = .2; x0, z0 = -8, -6.4; X, Z = np.meshgrid(np.linspace(x0, COAST, int((COAST - x0) / st + .5) + 1), np.linspace(z0, SOUTH, int((SOUTH - z0) / st + .5) + 1)); c = lambda a: (a[1:, 1:] + a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:]) / 4; cx, cz = c(X), c(Z)
    canal = (cx > 10) & (cx < 12) & ((cz > 3) | (cz < -.2)); street = (cz > 7) & (cz < 9); quay = (cx > 19) & ~canal; dh = np.full(X.shape, 9.0)
    for a, b in HOUSES: dh = np.minimum(dh, rect(X, Z, a, a + 1, b, b + 1))
    edge = np.minimum(np.abs(X - 10) + 9 * (Z < 3), np.abs(X - 12) + 9 * (Z < 3)); edge = np.minimum(np.minimum(edge, COAST - X), SOUTH - Z)
    wet = np.clip(.30 + 1.5 * (nz(X, Z, .42, 3, 7) - .47) + .22 * np.exp(-edge / .6) - .30 * np.exp(-dh / .30), .06, .92); foot = 1 - .14 * np.exp(-(dh / .16) ** 2); worn = 1 + .05 * np.exp(-((Z - 8) / .8) ** 2); tone = (foot * worn * (1 + .10 * (nz(X, Z, .30, 2, 10) - .5)))[..., None] * np.array([1.0, .995, .98])
    quads(K, X, Z, 0 * X, [(~canal & street, "pave", tone * 1.03, wet), (~canal & ~street & quay, "pave", tone * np.array([1.06, 1.03, .97]), wet), (~canal & ~street & ~quay, "cobble", tone * .98, wet)])
    for z in (7.0, 9.0):                                                                # the gutters of the street, a hand wide and flat
        for a, b in ((-8, 10 - .36), (12 + .36, 19)): n = int((b - a) / .5); [K.box("trim", (a + (b - a) * (i + .5) / n, -.028, z + (-.07 if z < 8 else .07)), ((b - a) / n - .012, .074, .13), vary(.90, .05), bevel=.012, g="world", mask=.4) for i in range(n)]
    X, Z = np.meshgrid(np.linspace(-30, -8, 23), np.linspace(-6.4, 14, 21)); quads(K, X, Z, 0 * X, [(np.ones((20, 22), bool), "cobble", .96, .3)], "land")


def waterside(K):
    e, w = frE, frW
    quay_wall(K, frE(10), -SOUTH, -3); quay_wall(K, frW(12), 3, SOUTH, res=.20)         # canal; the east bank is the one that is seen
    quay_wall(K, frS(3), 10, 12, res=.2, coping=False); quay_wall(K, frS(SOUTH), -30, 10, res=.24); quay_wall(K, frS(SOUTH), 12, COAST, res=.24); quay_wall(K, frE(COAST), -SOUTH, 40)
    for x, z in ((9.80, 13.80), (12.20, 13.80), (19.80, 13.80)): K.box("quay", (x, -1.0, z), (.42, 1.80, .42), .98, bevel=.02, g="world", cut=.3)      # the walls lean: their corners are one stone
    quay_wall(K, frE(10), .2, 6.4); quay_wall(K, frW(12), -6.4, -.2)
    vault = Hole(11.0, -1.9, 1.5, 1.68, "round"); K.fill("iron", frS(3.0), vault, .012, .10, g="world"); P, A, B = K.around(vault, frS(3.0), .01, 13); K.sweep("trim", P, A, B, ROLL, (.17, .05), .95, "world")
    for z, y in ((2.90, 0), (-.10, 0)):                                                # low parapets of the stone bridge
        K.box("quay", (11, .14, z), (2.10, .30, .17), 1.02, bevel=.03, g="world", cut=.3); K.box("trim", (11, .31, z), (2.24, .07, .23), 1.0, bevel=.02, g="world", cut=.3)
        for x in (9.90, 12.10): K.box("trim", (x, .20, z), (.24, .44, .24), 1.0, bevel=.03, g="world"); K.box("trim", (x, .44, z), (.29, .06, .29), 1.0, bevel=.02, g="world")
    stairs(K, frE(10), -13.4, -12.0, 5); stairs(K, frW(12), 4.0, 5.3, 5); stairs(K, frS(SOUTH), 13.2, 14.7, 5, wide=.5); stairs(K, frS(SOUTH), -1.6, -.2, 5, wide=.5, back=True)
    for z in (4.6, 9.5, 12.6): bollard(K, (12.20, 0, z), h=.20); ring(K, frW(12), z, -.34)
    for x in (1.0, 4.9, 9.2, 13.0, 16.6): bollard(K, (x, 0, 13.80), h=.22); ring(K, frS(SOUTH), x + .3, -.36)
    for z in (9.9, 11.6, 13.4): bollard(K, (19.80, 0, z))
    for z in (.8, 2.8): bollard(K, (19.80, 0, z))
    pier(K, COAST, 24.0, 7.0, 9.0); K.box("trim", (19.90, .0, 8.0), (.22, .07, 2.0), 1.02, bevel=.015, g="world", cut=.4)
    for x, z in ((9.83, 13.83), (12.17, 13.83), (19.83, 13.83)): K.box("trim", (x, -.054, z), (.37, .156, .37), .98, bevel=.03, g="world")
    for x, z in ((9.90, 6.90), (9.90, 9.10), (12.10, 6.90), (12.10, 9.10)): bridge_post(K, (x, 0, z))
    for s, x in ((1, 10.0), (-1, 12.0)): leaf(K, "span_w" if s > 0 else "span_e", s, x, 7.0, 9.0); K.box("trim", (x - s * .07, -.02, 8.0), (.14, .07, 2.0), 1.0, bevel=.01, g="world", cut=.4); K.box("timber", (x + s * .06, -.30, 8.0), (.13, .22, 1.9), .55, bevel=.015, g="world", cut=.5)
    winch(K, (8.78, 0, 8.09)); K.box("trim", (8.36, .035, 8.10), (.22, .09, .20), 1.0, bevel=.02, g="world"); lever(K, PIVOTS["lever"]); rope(K, (8.93, .30, 8.09), (9.88, .52, 9.04), .10, .012, "world")


# --- the houses of the board ------------------------------------------------------------------------------------------------------------------------
def blocks(K):
    house(K, 2, 5, 0, 2, 2.95, .95, "x", S=(("gate", .26, .92, 1.60), ("win", .60, .95, .34, .50), ("win", .84, .95, .34, .50), ("win", .22, 2.18, .34, .48), ("win", .52, 2.18, .34, .48), ("win", .82, 2.18, .34, .48)), W=(("win", .30, 2.10, .32, .48), ("win", .72, 2.10, .32, .48)), color="green", string=1.90, stack=(4.3, .6))
    house(K, 2, 4, 3, 6, 2.20, .85, "z", S=(("gate", .50, 1.00, 1.55),), W=(("win", .18, 1.42, .32, .44), ("win", .50, 1.42, .32, .44), ("win", .82, 1.42, .32, .44)), E=(("door", .5, .66, 1.45),), color="blue", stack=(2.5, 3.7))
    K.beam("timber", (3, 2.56, 5.7), (3, 2.56, 6.42), .09, .10, .8, g="house"); K.tube("timber", [(3, 2.52, 6.36), (3, 2.02, 6.36)], .010, 1.25, 4, g="house"); K.box("cloth", (3, 1.90, 6.36), (.22, .26, .20), SAND * .9, bevel=.07, g="house")
    house(K, 6, 8, 3, 5, 2.30, .80, "x", S=(("door", .26, .62, 1.45, "red"), ("win", .70, .72, .40, .56, "box"), ("win", .26, 1.72, .30, .40), ("win", .70, 1.72, .30, .40)), W=(("win", .50, .80, .36, .52), ("win", .5, 1.72, .30, .40)), color="green", string=1.60, stack=(7.5, 3.6))
    house(K, 14, 16, 3, 6, 2.30, .85, "z", S=(("door", .24, .62, 1.45, "blue"), ("win", .70, .74, .44, .56, "box"), ("win", .30, 1.72, .30, .42), ("win", .70, 1.72, .30, .42)), W=(("door", .20, .62, 1.45, "green"), ("win", .52, .80, .36, .54, "box"), ("win", .82, .80, .36, .54), ("win", .20, 1.72, .30, .40), ("win", .52, 1.72, .30, .40), ("win", .82, 1.72, .30, .40)), color="teal", string=1.60, stack=(15.5, 3.8))
    house(K, 1, 4, 10, 12, 1.95, .75, "x", S=(("gate", .30, .96, 1.52), ("win", .64, .90, .34, .48), ("win", .86, .90, .34, .48)), W=(("win", .30, 1.20, .32, .44), ("win", .72, 1.20, .32, .44)), N=(("gate", .5, .95, 1.52),), color="blue", stack=(1.6, 10.5))
    house(K, 5, 7, 10, 14, 2.00, .78, "z", S=(("win", .30, .74, .36, .56, "box"), ("win", .70, .74, .36, .56, "box")), W=(("door", .16, .62, 1.45, "red"), ("win", .38, .76, .36, .54, "box"), ("win", .60, .76, .36, .54, "box"), ("win", .84, .76, .36, .54)), N=(("door", .5, .62, 1.45),), color="green", stack=(6.5, 10.6))
    house(K, 6.9, 8, 12, 14, 1.98, .78, "x", S=(("win", .5, .74, .40, .56, "box"),), E=(("door", .5, .62, 1.45),), color="green", sides="SEN", ends=(False, True), run=.90)
    house(K, 15, 17, 10, 12, 2.00, .76, "x", S=(("door", .72, .62, 1.45, "teal"), ("win", .28, .74, .42, .56, "box")), W=(("win", .30, .76, .34, .54), ("win", .72, .76, .34, .54)), N=(("door", .4, .62, 1.45),), color="blue", stack=(16.5, 10.6))
    awning(K, frS(4.95), 6.98, 7.86, 1.58, .34, RED, poles=False); awning(K, frS(5.95), 14.92, 15.90, 1.58, .36, SEA, poles=False); awning(K, frW(14.05), 4.10, 4.98, 1.58, .32, OCHRE, poles=False)
    for fr, s, y in ((frS(1.95), 3.33, 1.55), (frS(5.95), 2.22, 1.62), (frS(4.95), 6.92, 1.62), (frW(14.05), 3.36, 1.62)): props.lantern(K, fr(s, y - .10, .16), "house", .30); K.beam("iron", fr(s, y + .04, .0), fr(s, y + .04, .18), .024, .024, 1.0, g="house")


# --- what stands about; always against a wall or at the edge of the quay ----------------------------------------------------------------------------
def things(K):
    for n, x, z, yaw, kw in (("barrel_cluster", 1.72, 4.6, 20, dict(w=.46)), ("crate_sack_stack", 4.22, 3.28, 40, dict(h=.44)), ("barrel_cluster", 5.76, 3.32, 70, dict(w=.42)), ("produce_basket", 7.72, 5.17, 15, dict(w=.30)), ("produce_basket", 7.36, 5.15, 80, dict(w=.26)), ("cloth_jar", 6.16, 5.13, 0, dict(h=.30)),
                             ("textile_stack", 15.76, 6.18, 10, dict(w=.34)), ("produce_basket", 15.34, 6.16, 60, dict(w=.28)), ("copper_ewer", 13.86, 5.12, 0, dict(h=.28)), ("crate_sack_stack", 16.22, 5.60, -20, dict(h=.44)), ("barrel_cluster", 16.24, 3.35, 130, dict(w=.44)), ("wash_tub", 13.80, 5.76, 30, dict(w=.36)),
                             ("crate_sack_stack", .74, 10.36, 25, dict(h=.42)), ("barrel_cluster", 4.24, 11.62, 80, dict(w=.42)), ("net_bundle", .76, 11.7, 0, dict(w=.44)), ("cloth_jar", 4.80, 13.62, 0, dict(h=.30)), ("net_bundle", 8.36, 13.66, 40, dict(w=.44)), ("barrel_cluster", 17.24, 11.62, 10, dict(w=.42)), ("textile_stack", 14.80, 10.3, 0, dict(w=.34)), ("wash_tub", 8.28, 12.3, 0, dict(w=.34)),
                             ("lantern_post", 12.13, 6.02, -30, dict(h=1.10)), ("lantern_post", 9.86, 10.0, 150, dict(h=1.10)), ("lantern_post", 19.84, 13.84, -30, dict(h=1.15)), ("lantern_post", 19.84, 5.0, -30, dict(h=1.15)), ("lantern_post", -.16, 6.80, -30, dict(h=1.15)),
                             ("crate_sack_stack", 19.74, 10.55, 15, dict(h=.46)), ("net_bundle", 19.72, 12.4, 70, dict(w=.46)), ("tent_roll", 19.72, 4.0, 88, dict(w=.52)), ("barrel_cluster", 19.72, 1.7, 40, dict(w=.46)), ("net_bundle", 17.4, 13.72, 10, dict(w=.48)), ("tent_roll", 12.28, 13.5, 88, dict(w=.46)), ("barrel_cart", 4.74, 2.34, 62, dict(w=.56)), ("grain_sheaf", 5.22, 1.7, 0, dict(h=.40)),
                             ("crate_sack_stack", -.7, 3.4, 10, dict(h=.7)), ("barrel_cluster", -1.0, 11.6, 10, dict(w=.7)), ("barrel_cart", -1.6, 6.2, 20, dict(w=1.0)), ("wooden_hoist", 19.0, -2.2, 200, dict(h=1.5)), ("crate_sack_stack", 17.9, -1.0, 0, dict(h=.7)), ("net_bundle", 14.0, -.75, 0, dict(w=.7)), ("produce_basket", 6.4, -.72, 0, dict(w=.45)), ("barrel_cluster", -.8, -1.0, 0, dict(w=.7)), ("wash_tub", 8.7, -.8, 0, dict(w=.5)), ("pannier_pair", 1.0, -.8, 0, dict(w=.5))): model(K, n, (x, 0, z), yaw, **kw)
    for x, z, s, yaw in ((19.76, 9.35, .30, 12), (19.76, 11.02, .30, -8), (5.10, 2.28, .30, 20), (1.76, 3.30, .32, 5), (1.74, 5.60, .28, 30), (8.24, 3.4, .32, 8), (13.76, 3.30, .28, 15), (.72, 10.78, .30, 0), (12.30, 10.6, .32, 10), (12.28, 10.98, .26, 40), (17.26, 10.4, .30, 5), (18.2, 13.72, .32, 8), (18.55, 13.76, .26, 30), (19.70, 6.10, .28, 14)): crate(K, (x, 0, z), s, yaw)
    crate(K, (5.10, .30, 2.28), .22, 48); crate(K, (12.29, .32, 10.6), .22, 33)
    for x, z in ((19.70, 9.72), (12.34, 9.98), (19.70, .4), (2.3, 13.74), (14.95, 13.72), (23.80, 7.12), (20.24, 8.86)): coil(K, (x, .03 if x > 20 else 0, z), .11)
    crane(K, (20.58, 0, 6.42)); flagpole(K, (23.90, .0, 7.10)); K.box("timber", (24.55, .17, 8.5), (1.35, .05, .52), np.array([1.05, .96, .84]), rz(7), .01, g="wood"); [K.box("timber", (24.1 + i * .26, .150 + i * .034, 8.5), (.035, .03, .50), .8, rz(7), .004, g="wood") for i in range(5)]
    for x, z, n in ((1.90, 3.7, 3), (5.88, 4.4, 2), (13.92, 5.6, 2), (4.92, 12.8, 3), (4.94, 11.3, 2), (.90, 11.2, 2), (14.90, 11.6, 2), (8.1, 13.5, 1)): plant(K, (x, 0, z), "fern", .30, LUSH, n, spread=.06)
    for x, z in ((5.84, 4.82), (8.12, 4.86), (13.84, 4.70), (4.84, 10.72), (14.84, 11.2)): jar(K, (x, 0, z), .22); bush(K, (x, .18, z), .34, (GREEN, LUSH), 7)


def ships(K):
    ship(K, (25.65, WATER, 7.7), 90, 8.6, 2.5); rope(K, (19.80, .2, 9.9), (24.7, .25, 10.9), .30, .016, "wood"); rope(K, (23.86, .16, 7.1), (24.75, .28, 5.2), .08, .014, "wood")
    ship(K, (29.0, WATER, -7.5), 62, 7.6, 2.3, "land", (.86, .44, .36)); ship(K, (31.5, WATER, 18.5), 105, 8.0, 2.4, "land", (.42, .58, .80)); ship(K, (22.3, WATER, -14.0), 88, 7.0, 2.1, "land", (.50, .74, .58), masts=((.12, 5.2),))
    for n, yaw, L, w, col, m in (("boat_a", 3, 2.5, .84, (.46, .80, .76), 0), ("boat_b", 24, 2.9, .96, (1.0, .56, .44), 2.5), ("boat_c", -14, 2.6, .88, (.56, .70, .96), 0), ("boat_d", 88, 2.1, .70, (1.05, .80, .44), 0), ("boat_e", 70, 2.8, .94, (.94, .92, .84), 2.4), ("boat_f", 96, 2.4, .82, (.50, .78, .60), 0)): boat(K, PIVOTS[n], yaw, L, w, col, n, m, None)
    rope(K, (4.9, .16, 13.80), (4.55, -.42, 14.7), .05, .012); rope(K, (12.2, .15, 12.6), (11.6, -.42, 12.6), .05, .012)
    for x, z, yaw, col, m in ((27.5, -1.6, 40, (1.0, .6, .5), 0), (33.6, 2.0, 92, (.5, .8, .78), 2.6), (33.7, 6.4, 88, (.95, .9, .8), 0), (33.6, -9.5, 90, (.6, .74, .98), 2.7), (33.6, -14, 86, (1.0, .7, .44), 2.4), (21.1, -4.6, 92, (.6, .76, .95), 2.5), (24.0, -19.5, 10, (.9, .5, .42), 2.4), (28.0, -20.6, 0, (.5, .8, .7), 2.6), (33.5, 12.4, 92, (.9, .55, .45), 2.6), (-3.5, 16.8, 12, (.55, .74, .92), 2.4), (-7.0, 15.0, 0, (.95, .85, .6), 0), (20.8, 19.0, -30, (.9, .88, .8), 0), (26.6, 13.4, 60, (1.0, .7, .5), 0)): boat(K, (x, WATER, z), yaw, 3.0, .98, col, "land", m, None)
    for x, z, yaw, h, col, st in ((30.6, 3.2, 118, 3.6, LINEN, RED), (27.4, -13.2, 100, 3.4, OCHRE, LINEN), (30.8, 26.0, 140, 3.8, LINEN, SEA)):
        boat(K, (x, WATER, z), yaw, 3.8, 1.2, (.8, .7, .58), "land", h, None, False); m = ry(yaw); q = lambda *p: m @ np.array(p, float) + np.array([x, WATER, z]); lateen(K, q(1.3, h * .98, .06), q(-1.1, h * .38, .06), q(-1.4, .55, .30), col, stripe=st)


# --- the town --------------------------------------------------------------------------------------------------------------------------------------
def town(K):
    rng = np.random.default_rng(812); cols = ["green", "blue", "teal", "green", "red", "wood"]; pick = lambda: cols[rng.integers(6)]
    def front(x0, x1, z1, d, h, axis, color, **kw):
        n = max(1, int((x1 - x0) / 1.15)); S = [("door", (i + .5) / n, .72, 1.6) if i == n // 2 else ("win", (i + .5) / n, .76, .42, .68, "box") if i % 2 else ("win", (i + .5) / n, .76, .42, .68) for i in range(n)] + [("win", (i + .5) / n, 2.12, .38, .58) for i in range(n) if h > 2.8]
        house(K, x0, x1, z1 - d, z1, h, d * .30 if axis == "x" else (x1 - x0) * .32, axis, S=S, W=(("win", .3, .80, .40, .62), ("win", .7, .80, .40, .62)) + ((("win", .5, 2.12, .38, .56),) if h > 2.8 else ()), color=color, g="town", sides="SW", string=1.86 if h > 2.8 else None, body=False, over=.18, **kw)
    for i, (a, b, z, h, ax) in enumerate(((-7.2, -4.4, -1.5, 3.1, "x"), (-4.2, -1.9, -1.2, 2.6, "z"), (-1.2, 1.7, -1.5, 3.3, "x"), (1.9, 4.2, -1.2, 2.7, "z"), (4.4, 7.4, -1.5, 3.2, "x"), (7.6, 9.6, -1.3, 2.7, "z"), (12.5, 14.9, -1.4, 3.2, "z"), (15.1, 17.9, -1.7, 2.9, "x"))): front(a, b, z, 3.2, h, ax, cols[i % 6], stack=(b - .6, z - 2.2), awnS=(.55, .95, 1.62, .5, [RED, SEA, OCHRE][i % 3]) if i % 2 else None)
    for i, (x0, x1, z0, z1, h, ax) in enumerate(((-4.6, -2.0, 2.4, 6.0, 2.3, "z"), (-7.6, -5.0, 1.6, 6.2, 2.9, "z"), (-4.8, -2.2, 10.2, 13.6, 2.0, "x"), (-8.2, -5.4, 10.0, 13.4, 2.5, "z"))): L = z1 - z0; house(K, x0, x1, z0, z1, h, .9, ax, S=(("door", .32, .66, 1.5), ("win", .74, .76, .40, .60, "box")), W=tuple(("win", q, .78, .38, .58) for q in (.2, .5, .8)), color=cols[(i + 2) % 6], g="town", sides="SWE", body=False, over=.16, stack=(x1 - .6, z0 + .8))
    for y, z in ((.9, -6.4), (2.1, -12.4), (3.5, -18.6), (5.0, -25)):                    # the terraces of the town
        for a, b in ((-40, 10), (12, 19)) if y < 1 else ((-40, 19),): quay_wall(K, frS(z), a, b, -.2, y, "land", 1.2, False, .03); K.box("trim", ((a + b) / 2, y + .02, z - .14), (b - a, .12, .34), 1, bevel=0, g="land")
        X, Z = np.meshgrid(np.linspace(-40, 19, 30), np.linspace(z - 6.6, z, 6)); K.grid("cobble", np.stack([X, 0 * X + y, Z], -1), np.stack([X, Z], -1), .95, .2, "land", n=np.broadcast_to(UP, X.shape + (3,)), lock=True)
        x = -30.0
        while x < 16.4:
            w = rng.uniform(2.5, 4.0); d = rng.uniform(3.2, 4.4); 
            if not (y < 1 and 8.4 < x + w and x < 13): far_house(K, x, min(x + w, 18.6), z - 1.3 - d, z - 1.3, rng.uniform(2.7, 4.4), rng.uniform(.8, 1.2), "x" if rng.random() < .6 else "z", pick(), y, tint=np.array([1, .985, .95]) if rng.random() < .3 else 1.0)
            x += w + (rng.uniform(.1, .3) if rng.random() < .7 else rng.uniform(1.1, 2.0))
    quay_wall(K, frE(19), 6.4, 40, -1, 5, "land", 2.5, False, .02); vault = Hole(11.0, -1.9, 1.7, 2.1, "round"); K.fill("iron", frS(-6.4), vault, .05, .10, g="land"); quay_wall(K, frS(-6.4), 10, 12, -1.9, .9, "land", .5, False)
    tower(K, 6.2, -17.0, 2.0, 10.5, 2.1); tower(K, 44.0, -9.0, 2.2, 12.0, 1.4)
    # over the water
    quay_wall(K, frW(FAR), -26, 60, -1.6, 0, "land", 1.6, False, .03); quay_wall(K, frS(-26), 20, FAR, -1.6, 0, "land", 1.6, False, .03); K.box("trim", (FAR + .2, .0, 17), (.5, .14, 86), 1, bevel=0, g="land"); K.box("trim", (27.5, 0, -26.2), (15, .14, .5), 1, bevel=0, g="land")
    for y, x0, x1 in ((0, 35, 41.5), (1.4, 41.5, 48.5), (3.0, 48.5, 56), (4.8, 56, 64)):
        X, Z = np.meshgrid(np.linspace(x0, x1, 4), np.linspace(-60, 60, 40)); K.grid("cobble", np.stack([X, 0 * X + y, Z], -1), np.stack([X, Z], -1), .95, .2, "land", n=np.broadcast_to(UP, X.shape + (3,)), lock=True)
        if y: quay_wall(K, frW(x0), -60, 60, y - 2, y, "land", 2.4, False, .03)
        z = -52.0 if y else -24.0
        while z < 34:
            w = rng.uniform(2.6, 4.4); d = rng.uniform(3.2, 4.2); far_house(K, x0 + 1.4, x0 + 1.4 + d, z, z + w, rng.uniform(2.7, 4.8), rng.uniform(.8, 1.3), "z" if rng.random() < .55 else "x", pick(), y, tint=np.array([1, .97, .92]) if rng.random() < .3 else 1.0); z += w + (rng.uniform(.1, .3) if rng.random() < .72 else rng.uniform(1.2, 2.6))
    for y, z in ((0, -26), (1.5, -33), (3.2, -40.5), (5.0, -48)):
        X, Z = np.meshgrid(np.linspace(19, 36 + (y > 0) * 30, 10), np.linspace(z - 7.5, z, 4)); K.grid("cobble", np.stack([X, 0 * X + y, Z], -1), np.stack([X, Z], -1), .95, .2, "land", n=np.broadcast_to(UP, X.shape + (3,)), lock=True)
        if y: quay_wall(K, frS(z), 19, 60, y - 2, y, "land", 2.4, False, .03)
        x = 19.5
        while x < 36: w = rng.uniform(2.6, 4.2); d = rng.uniform(3.2, 4.2); far_house(K, x, x + w, z - 1.4 - d, z - 1.4, rng.uniform(2.7, 4.6), rng.uniform(.8, 1.3), "x" if rng.random() < .6 else "z", pick(), y); x += w + (rng.uniform(.1, .3) if rng.random() < .7 else rng.uniform(1.1, 2.4))
    X, Z = np.meshgrid(np.linspace(-90, 150, 81), np.linspace(-150, 60, 71)); d = np.maximum(np.maximum(X - 62, -30 - Z), -99); d = np.where(X < 20, -31 - Z, d); h = ease(0, 60, d) * (6 + 22 * nz(X, Z, .022, 4, 31)) + 4.6; h = np.where(d < 0, -4.0, h); keep = d > -3; P = np.stack([X, h, Z], -1); c = lambda a: a[1:, 1:] & a[:-1, :-1]; K.grid("loam", P, np.stack([X, Z], -1) * .5, np.array([.80, 1.0, .72]) * 1.1, 0, "far", lock=True, keep=c(keep)); arch_d = d
    for i in range(70):
        a = rng.uniform(-40, 110); b = rng.uniform(-110, 40); q = max(a - 63, -33 - b) if a >= 20 else -33 - b
        if q < 1 or q > 45: continue
        y = float(ease(0, 60, q) * (6 + 22 * nz(a, b, .022, 4, 31)) + 4.6); s = rng.uniform(2.6, 5.0); canopy(K, (a, y + s * .5, b), (s, s * .8, s), (GREEN, OLIVE), 20, 3.2, .1); K.parts["farleaf"] = K.parts.get("farleaf", []) + [K.parts["leaf"].pop()]; flora.CROWNS.pop()


def growth(K):
    for x, y, z, h in ((-1.3, 0, 1.0, 2.8), (18.9, 0, -3.4, 2.6), (-1.4, 0, 9.6, 2.2), (-9.4, 0, 8.0, 3.4), (8.9, .9, -8.2, 3.4), (13.6, .9, -8.0, 3.2), (37.0, 0, -16.6, 3.2), (36.6, 0, 4.0, 3.0), (43, 1.4, 6, 3.6), (24.8, 0, -28, 3.4)): tree(K, (x, y, z), h, g="town")
    for x, z, s in ((-2.0, 1.4, .7), (-.7, 9.9, .6), (18.4, -3.0, .7), (9.7, -5.8, .7), (12.4, -5.9, .7), (-3.2, 6.6, .6), (-3.6, 9.6, .6)): bush(K, (x, 0, z), s, (GREEN, LUSH))
    ivy(K, frW(2.05), 3.1, 3.9, .3, 2.0, 22); ivy(K, frS(1.95), 4.45, 4.95, .5, 2.8, 18); ivy(K, frW(5.05), 13.1, 13.9, .3, 1.9, 20); ivy(K, frW(12.0), 9.7, 11.6, -.62, .02, 34, d=.03); ivy(K, frS(14.0), 1.6, 3.0, -.6, .02, 24, d=.03); ivy(K, frS(14.0), 16.9, 18.2, -.6, .02, 22, d=.03); ivy(K, frW(12.0), 5.6, 6.5, -.55, .02, 16, d=.03)
    clothes = lambda n, seed: [(.35 + i * .46, .30, .40 + .12 * ((i * 7 + seed) % 3), [LINEN, SEA, RED, LINEN, OCHRE, NAVY][(i + seed) % 6]) for i in range(n)]
    for a, b, n, s in (((-1.9, 2.35, -1.45), (-1.2, 2.35, -1.55), 1, 0), ((9.55, 2.1, -1.7), (12.6, 2.1, -1.8), 6, 1), ((-2.1, 1.9, 4.6), (-.3, 1.9, 5.6), 4, 3), ((-2.2, 1.75, 10.6), (.95, 1.75, 10.9), 6, 2), ((-5.1, 2.1, 4.0), (-4.5, 2.1, 4.2), 1, 4), ((14.9, 2.5, -1.7), (15.2, 2.5, -1.9), 0, 0)):
        if n: line(K, a, b, .10, clothes(n, s), "town")
    K.beam("timber", (-.3, 0, 5.6), (-.3, 1.95, 5.6), .06, .06, .8, g="town")
    for i, z in enumerate((-20.5, -11, -2.4, 5.2, 14.0)): line(K, (36.4, 2.9, z), (36.3, 2.9, z + 3.0), .12, clothes(6, i), "land")


def wagon(K):
    """The covered cart, +x ahead, wheels apart (they turn). mask 1 on the cover = the coloured band."""
    o = np.array([.92, .78, .62]); g = "wagon_body"
    K.box("timber", (0, .215, 0), (.74, .035, .42), o, bevel=.008, g=g, ga=0)
    for s in (-1, 1): K.box("timber", (0, .305, s * .215), (.76, .145, .026), o * 1.08, bevel=.007, g=g, ga=0); K.beam("timber", (-.40, .385, s * .222), (.40, .385, s * .222), .034, .030, o * .82, g=g); K.beam("timber", (-.34, .175, s * .12), (.36, .175, s * .12), .036, .042, o * .7, g=g); [K.box("timber", (x, .305, s * .234), (.032, .17, .020), o * .75, bevel=.004, g=g, ga=1) for x in (-.33, 0, .33)]
    for x in (-.375, .375): K.box("timber", (x, .285, 0), (.026, .110, .42), o * 1.02, bevel=.007, g=g, ga=2)
    for x in (-.245, .245): K.beam("iron", (x, .158, -.27), (x, .158, .27), .030, .030, 1.1, g=g)
    for s in (-1, 1): K.beam("timber", (.36, .200, s * .15), (.505, .125, s * .13), .026, .026, o * .9, g=g)
    K.beam("timber", (.50, .128, -.17), (.50, .128, .17), .026, .026, o * .8, g=g); K.box("cloth", (-.30, .31, .06), (.16, .16, .20), SAND * .95, ry(12), .05, g=g); K.box("cloth", (-.28, .30, -.11), (.15, .13, .15), OCHRE * .9, ry(-14), .045, g=g); K.box("timber", (.27, .30, .05), (.18, .15, .22), o * 1.2, bevel=.008, g=g)
    a = np.linspace(-1, 1, 15); xs = np.linspace(-.43, .43, 15); X, A = np.meshgrid(xs, a); th = A * np.pi / 2; hoop = 1 - .045 * np.abs(np.sin((X + .43) / .86 * np.pi * 4)); lip = .02 * (np.abs(X) / .43) ** 6; Y = .37 + (.40 * hoop + lip) * np.cos(th) ** .72; Z = (.236 * hoop + lip) * np.sign(A) * np.abs(np.sin(th)) ** .80; Y = np.where(np.abs(A) > .99, .335, Y); band = (np.abs(X) < .10) * 1.0; P = np.stack([X, Y, Z], -1); n = unit(np.stack([0 * X, (Y - .40) + .06, Z * 1.6], -1)); K.grid("cloth", P, np.stack([X * 1.5, A * .7], -1), np.where(band[..., None] > 0, 1.25, LINEN * 1.02), band, "wagon_cover", n=n, double=True)
    for x in (-.43, .43): q = np.array([[x * 1.004, .37 + .425 * np.cos(t) ** .72, .252 * np.sign(t) * np.abs(np.sin(t)) ** .80] for t in np.linspace(-1.5, 1.5, 17)]); K.tube("timber", q, .013, o * .95, 6, g=g)
    r = .150; an = np.linspace(0, 2 * np.pi, 21); g = "wagon_wheel"; K.sweep("timber", np.stack([r * np.cos(an[:-1]), r * np.sin(an[:-1]), 0 * an[:-1]], 1), np.stack([np.cos(an[:-1]), np.sin(an[:-1]), 0 * an[:-1]], 1), np.tile([0, 0, 1.0], (20, 1)), np.array([(-.026, -.018), (.004, -.018), (.004, .018), (-.026, .018), (-.026, -.018)]), 1.0, o * .95, g, closed=True); K.sweep("iron", np.stack([r * np.cos(an[:-1]), r * np.sin(an[:-1]), 0 * an[:-1]], 1), np.stack([np.cos(an[:-1]), np.sin(an[:-1]), 0 * an[:-1]], 1), np.tile([0, 0, 1.0], (20, 1)), np.array([(.003, -.019), (.010, -.019), (.010, .019), (.003, .019), (.003, -.019)]), 1.0, 1.0, g, closed=True)
    for i in range(8): t = i * np.pi / 4; K.beam("timber", (0, 0, 0), (r * .86 * np.cos(t), r * .86 * np.sin(t), 0), .018, .018, o * 1.05, up=(0, 0, 1), g=g)
    K.lathe("timber", (0, 0, -.034), [(0, .034), (.068, .034)], o * .8, 10, rot=rx(90), g=g); K.lathe("iron", (0, 0, .028), [(0, .020), (.016, .016)], 1.3, 8, rot=rx(90), g=g)


def weather(K, parts):
    """Age: broad stains, streaks under the eaves, damp feet of the walls. Tide marks and moss are drawn by the shader."""
    for k, p in parts.items():
        if k in ("props", "leaf", "farleaf", "sprig", "far") or k.startswith("wagon"): continue
        V, T, L, up = p[0], p[3], p[5], p[1][:, 1]; s = np.isin(L, STONE); v = V[s]
        if not len(v): continue
        wall = up[s] < .5; a = .92 + .16 * fbm(v * .42 + 3, 3, 60); b = fbm(v * [2.8, .24, 2.8] + 9, 3, 61); a = a * np.where(wall & (v[:, 1] > .02), 1 - .20 * np.clip((b - .54) * 4, 0, 1), 1.0); t = T[s] * a[:, None]
        d = (np.clip(1 - v[:, 1] / .55, 0, 1) * (wall & (v[:, 1] > .0)) * (.4 + .6 * fbm(v * 2.0, 2, 62)))[:, None]; t = t * (1 - .45 * d) + t * np.array([.70, .74, .62]) * .45 * d; T[s] = np.clip(t, .02, 1.98)


def build():
    K = Kit(); board(K); waterside(K); blocks(K); things(K); ships(K); town(K); growth(K); wagon(K); return K
