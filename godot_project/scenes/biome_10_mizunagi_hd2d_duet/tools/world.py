"""潮待ちの鳥居道 (HD-2D): the whole bay in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Everything on the board stands on tiles nobody can enter, on the corners between tiles, or above the heads. Beyond the board the
land, the harbour, the islands and the sea run on until the air swallows them."""
import numpy as np
from kit import *
from things import *
from plants import *
from board import *
from shore import bed, hill, deck_west, deck_east, foot, seat, coast_w, coast_e
import things

SAND, WETSAND, GRAVEL = rgb("#bda47c"), rgb("#8f785a"), rgb("#9c927b")
WALL, PAVE, SEASTONE, MOSS = rgb("#8a8478"), rgb("#a19a8d"), rgb("#6c675f"), rgb("#5f6c3a")
H1, H2 = E, 2 * E

FIRES, LAMPS, SLOTS, BOXES, ROUND, STANDS = [], [], {}, [], [], {}
# FIRES  position, energy, reach, size: baked into the warm channel      LAMPS  position, strength, radius: what the sea mirrors and what glows
# BOXES  tall things a figure can stand behind: x0 y0 z0 x1 y1 z1          ROUND  what the water washes round
# STANDS tile -> where the feet go inside it (dx, dz), when something shares the tile


def slot(name, origin, note, floats=False): SLOTS[name] = dict(origin=[float(a) for a in origin], note=note, floats=floats); return "slot_" + name


def lamp(p, e=1.0, reach=3.8, size=.06, halo=True, sea=True):
    FIRES.append((np.asarray(p, float), e, reach, size))
    if halo: LAMPS.append((np.asarray(p, float), e, size, sea))


def stony(s, y): r = R.random(); return WALL * (1.0 if r < .5 else (rgb("#ffefd9") if r < .75 else rgb("#d3dfe6")))
def beach(x, z): return float(bed(x, z))


# --- ground --------------------------------------------------------------------------------------------------------------------------------
def ground_sheet(M, xs, zs, fy, ft, g, skip=None, kind="sand", mask=.3):
    X, Z = np.meshgrid(xs, zs); Y = fy(X, Z); P = np.stack([X, Y, Z], -1); c = len(xs); n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel()
    if skip is not None: a = a[~skip((X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2)]
    f = np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]); used, inv = np.unique(f, return_inverse=True); t = np.clip(ft(X, Y, Z), 0, 1).reshape(-1, 3)
    m = np.broadcast_to(np.asarray(mask(X, Y, Z) if callable(mask) else mask, float), X.shape).reshape(-1)[used]; M.add(kind, P.reshape(-1, 3)[used], n.reshape(-1, 3)[used], P[..., [0, 2]].reshape(-1, 2)[used], inv.reshape(-1, 3), t[used], m, g)


def green(X, Y, Z): return np.clip((fbm(flat(X, Z) * .26, 3, 8) - .46) * 7 + np.maximum(np.maximum(-X - 1.5, X - 29), np.maximum(-Z - 3, Z - 19)) * .08, 0, 1) * np.clip((Y - .04) / .16, 0, 1) * np.clip(np.maximum(np.maximum(-X - 1.5, X - 29), np.maximum(-Z - 3, Z - 19)) + .4, 0, 1)


def sand_tint(X, Y, Z):
    P = flat(X, Z); n1, n2 = fbm(P * .5, 3, 31), fbm(P * 2.6, 2, 32); low = np.clip((-.10 - Y) / .45, 0, 1)[..., None]; t = SAND * (1 - low) + WETSAND * .98 * low; deep = np.clip((-.95 - Y) / .8, 0, 1)[..., None]; t = t * (1 - deep) + rgb("#6f7862") * deep; n3 = fbm(P * .23, 3, 77)
    t = t * (.78 + .36 * n1 + .14 * (n2 - .5))[..., None]; t = t * (1 - np.clip((n3 - .50) * 6, 0, 1)[..., None] * (1 - low) * [.15, .18, .21]); gr = green(X, Y, Z)[..., None]; return t * (1 - gr) + rgb("#66733f") * (.62 + .75 * n2[..., None]) * gr


def forest_tint(X, Y, Z):
    P = flat(X, Z); n1, n2 = fbm(P * .35, 3, 61), fbm(P * 1.7, 2, 62); moss = np.clip((n1 - .5) * 6 + (n2 - .5) * 3, 0, 1)[..., None]; low = np.clip(1 - (Y - .1) / .9, 0, 1)[..., None]; t = rgb("#7a6848") * (1 - moss) + rgb("#60703c") * moss; return (t * (1 - low) + SAND * .9 * low) * (.70 + .62 * n1)[..., None]


def ground(M):
    under = lambda x, z: (x > 22.25) & (z > 1.25) & (z < 13.75) | (x > 12.3) & (x < 14.7) & (z > 1.3) & (z < 4.7) | (x > 28.15)
    ground_sheet(M, np.arange(-2, 28.41, .2), np.arange(-3, 19.41, .2), bed, sand_tint, "flat", under)
    far_ = lambda x, z: (x > -1.5) & (x < 27.9) & (z > -2.5) & (z < 18.9) | (x > 28.6)
    ground_sheet(M, np.arange(-10, 28.41, .4), np.arange(-15, 27.41, .4), lambda x, z: bed(x, z) - .006, sand_tint, "flat", far_); ground_sheet(M, np.arange(-60, 90, 1.6), np.arange(-88.6, 58, 1.6), lambda x, z: bed(x, z) - .05, sand_tint, "far", lambda x, z: (x > -8) & (x < 27) & (z > -13) & (z < 25.4) | (x > 30) & (hill(x, z) > .5))
    # level 1 under trees and gravel; level 2 is paved, with gravel only where the paving ends
    def gravel(X, Y, Z): P = flat(X, Z); n1, n2 = fbm(P * .8, 3, 51), fbm(P * 3, 2, 52); return GRAVEL * (.84 + .28 * n2[..., None])
    rough = lambda h: (lambda X, Z: h + .008 + .035 * (fbm(flat(X, Z) * 1.6, 2, 53) - .5))
    ground_sheet(M, np.arange(22.1, 28.51, .4), np.arange(1.1, 14.01, .4), rough(H1), gravel, "flat", lambda x, z: (x > 24.3) & (z > 3.3) & (z < 10.7)); ground_sheet(M, np.arange(12.08, 14.93, .4), np.arange(1.08, 4.95, .4), rough(H1), gravel, "flat")
    ground_sheet(M, np.arange(24.1, 28.51, .4), np.arange(3.1, 11.0, .4), rough(H2 - .03), gravel, "flat")
    # court round the hall and the wooded mountain
    ground_sheet(M, np.arange(28.2, 37.01, .4), np.arange(-15, 27.41, .4), hill, forest_tint, "flat", None, "earth"); ground_sheet(M, np.arange(36.0, 90, 1.6), np.arange(-15, 47, 1.6), lambda x, z: hill(x, z) - .03, forest_tint, "far", None, "earth"); ground_sheet(M, np.arange(28.2, 90, 1.6), np.arange(-88.6, -12.6, 1.6), lambda x, z: hill(x, z) - .03, forest_tint, "far", None, "earth"); ground_sheet(M, np.arange(28.2, 38, 1.6), np.arange(25.8, 47, 1.6), lambda x, z: hill(x, z) - .03, forest_tint, "far", None, "earth")


def walls(M):
    """Dry stone walls with cap stones, the stairs, and the stones the sea piled up below the island."""
    cap_ = tone(GRANITE * 1.04, .02); W1 = dict(batter=.09, size=.33)
    M.ishigaki(west(22, 0, 1), 0, 13, -.28, H1 - .02, stony, **W1); M.coping(west(22, 0, 1), 0, 7, H1 - .07, cap_); M.coping(west(22, 0, 1), 9, 13, H1 - .07, cap_)
    M.ishigaki(south(22, 0, 14), 0, 9.6, -.28, H1 - .02, stony, **W1); M.coping(south(22, 0, 14), 2, 9.6, H1 - .07, cap_)
    M.ishigaki(west(24, 0, 3), 0, 8, H1 - .10, H2 - .02, stony, seed=3, **W1); M.coping(west(24, 0, 3), 0, 3, H2 - .07, cap_); M.coping(west(24, 0, 3), 5, 8, H2 - .07, cap_)
    M.ishigaki(south(24, 0, 11), 0, 8.0, H1 - .10, H2 - .02, stony, seed=5, **W1); M.coping(south(24, 0, 11), 0, 1, H2 - .07, cap_); M.coping(south(24, 0, 11), 2, 8.0, H2 - .07, cap_)
    sea = lambda s, y: (stony(s, y) if y > -.02 else SEASTONE * rgb("#dfe9d6")); W2 = dict(batter=.10, size=.44, mask=1.0)
    M.ishigaki(west(12, 0, 1), 0, 4, -1.7, H1 - .02, sea, **W2); M.coping(west(12, 0, 1), 0, 1, H1 - .07, cap_); M.coping(west(12, 0, 1), 2, 4, H1 - .07, cap_)
    M.ishigaki(south(12, 0, 5), 0, 3, -1.7, H1 - .02, sea, seed=2, **W2); M.coping(south(12, 0, 5), 0, 1, H1 - .07, cap_); M.coping(south(12, 0, 5), 2, 3, H1 - .07, cap_)
    M.ishigaki(east(15, 0, 5), 0, 4, -1.7, H1 - .02, sea, **{**W2, "size": .7}); M.coping(east(15, 0, 5), 2, 4, H1 - .07, cap_); M.coping(east(15, 0, 5), 0, 1, H1 - .07, cap_); M.coping(north(15, 0, 1), 0, 3, H1 - .07, cap_); M.coping(north(28.4, 0, 1), 0, 6.4, H1 - .07, cap_); M.coping(north(28.4, 0, 3), 0, 4.4, H2 - .07, cap_)
    for x, z, sx, sz in ((12, 5, -1, 1), (15, 5, 1, 1), (12, 1, -1, -1)): M.corner(x, z, sx, sz, -1.7, H1 - .02, sea, batter=.10, mask=1.0, h=.34)
    for x, z, sx, sz, a, b in ((22, 14, -1, 1, -.28, H1), (22, 1, -1, -1, -.28, H1), (24, 11, -1, 1, H1 - .10, H2), (24, 3, -1, -1, H1 - .10, H2)): M.corner(x, z, sx, sz, a, b - .02, stony, batter=.09)
    ROUND.append(("box", 11.85, .85, 15.15, 5.15))
    for x, z, s in ((11.75, 5.15, .7), (11.7, 3.7, .55), (15.2, 5.2, .75), (12.6, 5.4, .45), (14.6, 5.45, .5), (15.35, 4.4, .5), (11.6, 1.3, .6), (11.95, 5.75, .4), (15.15, 5.95, .38), (11.2, 4.6, .34), (15.8, 5.5, .34), (10.95, 5.35, .3), (12.35, 5.9, .26), (14.75, 6.0, .28)):
        M.rock((x, -1.0, z), (s * 1.5, 1.5 + s * .5, s * 1.4), tone(SEASTONE, .10), sub=3, mask=1.0); ROUND.append(("disc", x, z, s * .62))


def stairs(M):
    def flight(i, j, lo, hi, dx, dz, n=5, extra=0):
        c = np.array([i + .5, 0, j + .5]); d = np.array([dx, 0, dz], float); s = np.array([-dz, 0, dx], float); rot = np.stack([s, UP, np.cross(s, UP)], 1)
        for k in range(-extra, n):
            y = lo + (hi - lo) * (k + 1) / n; p = c + d * ((k + .5) / n - .5); cut = np.array([-.5, .16 if k % 2 else -.18, .5])
            for q in range(2): a, b = cut[q], cut[q + 1]; M.box("stone", p + s * (a + b) / 2 + UP * (y - .24), (b - a - .010, .48, 1 / n + .03), tone(GRANITE * (.92 if y > .1 else .66), .07), rot, bevel=.016, jit=.004, drop="D", chip=.22, mask=1.0 if y < .05 else .2)
        for q in (-1, 1): M.box("stone", c + d * .60 + s * q * .25 + UP * (hi - .105), (.492, .24, .24), tone(GRANITE, .06), rot, bevel=.016, jit=.004, drop="D", chip=.2, mask=.25)      # the sill at the top
    for j in (3, 8, 9): flight(21, j, 0, H1, 1, 0)
    for j in (6, 7): flight(23, j, H1, H2, 1, 0)
    flight(25, 11, H1, H2, 0, -1); [flight(i, 14, 0, H1, 0, -1) for i in (22, 23)]; flight(13, 5, 0, H1, 0, -1, extra=4)
    M.box("rock", (13.5, -.85, 5.5), (.96, 1.6, .98), SEASTONE * .8, bevel=.05, mask=1.0); ROUND.append(("box", 12.95, 5.0, 14.05, 6.35))
    for z0, z1 in ((2.94, 3), (4, 4.06), (7.94, 8), (10, 10.06)):                                              # low cheek walls beside the western stairs
        for k in range(3): M.box("stone", (21.18 + .33 * k, .17 + .17 * k, (z0 + z1) / 2), (.33, .42 + .34 * k, .18), tone(GRANITE * .95, .08), bevel=.02, jit=.006, chip=.2)


def paving(M):
    """Level 2: grey-beige flags. Level 1, island and beach: stepping stones along the ways."""
    for z in range(3, 11):
        for x in range(24, 28):
            if sym(x, z) != "S": M.flags(x, z, H2 + .02, PAVE * (1.0 if sym(x, z) != "E" else .92), spread=.10, hue=.025, mask=.35)
            else: M.box("stone", (x + .5, H2 - .06, z + .5), (.99, .16, .99), tone(GRANITE * .9, .05), bevel=.01, g="flat", drop="D")
    for x, z in ((22, 8), (22, 9), (23, 8), (22, 7), (22, 6), (23, 9), (23, 10), (24, 11), (24, 12), (25, 12), (23, 13), (22, 13), (23, 12), (22, 3), (22, 4)): steps(M, x, z, H1 + .03)
    for x, z in ((12, 2), (13, 2), (14, 3), (13, 3), (13, 4), (13, 1)): steps(M, x, z, H1 + .03, 2)
    for x, z in ((4, 9), (5, 9), (6, 9), (5, 8), (3, 9), (2, 9), (1, 8), (0, 8), (-1, 8), (-2, 8), (20, 9), (20, 3)): steps(M, x, z, beach(x + .5, z + .5) + .035, 2, .92)


def steps(M, x, z, y, n=3, k=1.0):
    """飛び石: a few worn, rounded stones in one tile."""
    for dx, dz, r in {2: [(.32, .36, .44), (.70, .68, .40)], 3: [(.30, .30, .42), (.72, .44, .36), (.38, .76, .36)]}[n]:
        if R.random() < .5: dx = 1 - dx
        m = 14; a = np.linspace(0, 2 * np.pi, m + 1)[:-1] + R.uniform(-.12, .12, m); q = np.stack([np.cos(a), np.sin(a)], 1) * r * .52 * (1 + .18 * np.sin(a * 2 + R.uniform(0, 6)))[:, None] * R.uniform(.95, 1.05, (m, 1)); c = np.array([x + dx, y - .05, z + dz]); t = tone(GRANITE * .94 * k, .10); d = unit(np.stack([q[:, 0], 0 * a, q[:, 1]], 1))
        ring = lambda s, h: np.stack([c[0] + q[:, 0] * s, np.full(m, c[1] + h), c[2] + q[:, 1] * s], 1); V = np.concatenate([ring(1, 0), ring(.95, .045), ring(.80, .062), [c + UP * .068]]); N = np.concatenate([unit(d + UP * .2), unit(d * .8 + UP), unit(d * .12 + UP), [UP]]); F = []
        for j in range(m): b = (j + 1) % m; [F.extend([[o + j, o + b, o + m + b], [o + j, o + m + b, o + m + j]]) for o in (0, m)]; F.append([2 * m + j, 2 * m + b, 3 * m])
        M.add("stone", V, N, V[:, [0, 2]], F, np.concatenate([np.repeat(t[None] * .62, m, 0), np.repeat(t[None], 2 * m + 1, 0)]), .25, "flat")


# --- what stands on the board ----------------------------------------------------------------------------------------------------------------
def furniture(M):
    # The gate line of the great torii runs along z = 9, the border between two rows; its six posts stand on corners of tiles.
    for p, e, reach, size in torii(M, (13.5, BAR, 9.0), slot("great_torii", (13.5, BAR, 9.0), "海の大鳥居（高さ7.8m・笠木の端から端まで11.3m・柱の中心は左右±2.5m・控え柱は前後±1.0m。南が正面。原点は砂州の面で、柱は0.4m埋めてある。提灯6つ付き）")): lamp(p, e, reach, size)
    for s in (-1, 1): ROUND.append(("disc", 13.5 + s * 2.5, 9.0, .52)); [ROUND.append(("disc", 13.5 + s * 2.5, 9.0 + q, .19)) for q in (-1, 1)]          # its posts and beams never open up: whoever stands behind them shows as a silhouette
    bridge(M, 7.0, 12.0, 2.5, deck_west, BED, slot("bridge_west", (9.5, 0, 2.5), "西の反橋（長さ5.0×幅1.1m・板の高さは西端0.05、中央1.36、東端1.03m。欄干は板から0.55m）")); bridge(M, 15.0, 20.0, 3.5, deck_east, BED, slot("bridge_east", (17.5, 0, 3.5), "東の反橋（長さ5.0×幅1.1m・板の高さは西端1.03、中央1.36、東端0.05m。欄干は板から0.55m）"))
    for x0, zc in ((7.0, 2.5), (15.0, 3.5)): [ROUND.append(("disc", x0 + 5 * f, zc + s * .47, .11)) for f in (.20, .5, .80) for s in (-1, 1)]
    for p, e, reach, size in hall(M, (27.0, H2, 6.5), slot("shrine", (27.0, H2, 6.5), "常葉の社（向拝が盤面の2×3マスに立ち、間口7.2mの社殿は盤面の東の外。高さ6.4m、千木まで7.5m。西が正面。原点は向拝の床の中心）")): lamp(p, e, reach, size, sea=False)
    FIRES.append((np.array([28.2, H2 + 1.7, 6.5]), 1.3, 4.2, .3)); FIRES.append((np.array([31.0, H2 + 1.7, 10.7]), 1.0, 4.0, .4)); BOXES.append((26.0, H2, 5.0, 28.2, H2 + 4.2, 8.0)); BOXES.append((28.4, H2, 2.0, 35.0, H2 + 6.4, 11.4)); BOXES.append((27.2, H2 + 3.4, 1.6, 29.6, H2 + 4.8, 11.4))
    for p, e, reach, size in gate(M, (23.0, H1 + .02, 7), 2.0, slot("gate", (23.0, H1 + .02, 7), "神門（柱の間2.0m・屋根は南北4.2×東西2.8m・高さ4.7m。柱はマスの角に立つ。西が正面、下を人が通る）")): lamp(p, e, reach, size, sea=False)
    BOXES.append((21.6, H1 + 2.4, 4.8, 24.4, H1 + 4.7, 9.2))
    drum(M, (3.5, 0, 8.5), slot("tide_drum", (3.5, 0, 8.5), "潮見の櫓（高さ4.9m・脚はマスの四隅。太鼓は床2.35mの上で、皮の面は南。下に人が立てる）")); BOXES.append((2.5, 2.2, 7.5, 4.5, 4.9, 9.5))
    kagura(M, (25.5, H2, 4.5), slot("kagura_stage", (25.5, H2, 4.5), "神楽の舞台（1.0×1.0m・床の高さ0.135m・四隅の青竹2.35m）"))
    for n, x, z, s in (("terrace_north", 22, 5, 1), ("terrace_south", 22, 10, 1), ("court_west", 24, 9, 2), ("court_east", 26, 9, 2)):
        o = np.array([x + .74, s * E + .02, z + .24]); lamp(stone_lantern(M, o, 2.0, g=slot("lantern_" + n, o, "石灯籠（直径1.0×高さ2.1m・向きなし）")), .85, 3.4, .06, sea=False); STANDS[(x, z)] = (.38, .74)
    for n, z in (("north", 4), ("south", 12)): kura(M, 2, z, g=slot("storehouse_" + n, (2, 0, z), "白壁の蔵（1.9×1.9m・屋根2.9×2.9m・高さ4.7m。南が正面）")); BOXES.append((.95, 0, z - 1.05, 3.05, 3.3, z + 1.05)); BOXES.append((.5, 3.2, z - 1.5, 3.5, 4.6, z + 1.5))
    # boats
    boat(M, (4.66, .02, 5.38), 1.95, 62, 14, slot("boat_beach_west", (4.66, .02, 5.38), "浜に上げた小舟（長さ2.0m）"), cargo=False); STANDS[(4, 5)] = (.26, .84); boat(M, (20.70, .02, 6.36), 1.9, -64, -14, slot("boat_beach_east", (20.70, .02, 6.36), "浜に上げた小舟（長さ1.9m）"), cargo=True); STANDS[(20, 6)] = (.28, .82)
    lamp_ = boat(M, (7.5, 0, 14.6), 2.9, 90, 0, slot("boat_moored", (7.5, 0, 14.6), "係留した小舟（長さ2.9×幅1.05m・舳先は北。潮と一緒に上下する。原点は船底）", True), cargo=True, lamp=True); lamp(lamp_, .7, 3.0, .07); FIRES[-1] = FIRES[-1] + ("float",)
    boat(M, (18.4, 0, 1.55), 3.4, 70, 0, slot("boat_sea", (18.4, 0, 1.55), "沖の小舟（長さ3.4m・舳先は北。潮と一緒に上下する。原点は船底）", True), cargo=True)
    nets(M, (5.5, 0, 11.22), 6); STANDS[(5, 11)] = (.45, .80); BOXES.append((4.6, .6, 11.0, 6.4, 1.7, 11.5))
    for (x, z), s in (((6, 2), -1), ((6, 7), 1), ((6, 10), 1), ((20, 8), -1), ((20, 10), -1)):
        o = (x + (.20 if s > 0 else .80), beach(x + .5, z + .3), z + .20); lamp(lantern_post(M, o, s, sea=0.0), 1.15, 4.6, .11); STANDS[(x, z)] = (.5, .74)
    # ropes with small lanterns at both ends of the crossing
    for x, za, zb in ((6.30, 7.20, 10.20), (20.70, 8.20, 10.20)):
        ya, yb = beach(x, za) + 2.42, beach(x, zb) + 2.42; n = int(round((zb - za) / .60)); t = np.linspace(0, 1, 21); f = lambda q: np.stack([np.full_like(q, x), ya + (yb - ya) * q - .34 * np.sin(np.pi * q), za + (zb - za) * q], -1); M.tube("straw", f(t), .016, SUGI * .8, 5)
        for i in range(1, n): p = f(np.array(i / n)); q = chochin(M, p, .10, .24, g="world"); lamp(q, .42, 2.8, .05, sea=i % 2 == 1)
    chest(M, (13.68, H1 + .05, 2.28), -8); STANDS[(13, 2)] = (.40, .80); chest(M, (27.66, H1 + .02, 13.30), 12); STANDS[(27, 13)] = (.40, .80)
    for i in range(12): M.box("wood", (5.68 + .118 * i, .005, 14.5), (.110, .06, .98), tone(OLD * .95, .16), bevel=.008, jit=.004, drop="D", mask=.3, ga=2)
    for x in (5.75, 6.95):
        for z in (14.06, 14.94): h = .55 if x > 6 else .24; M.lathe("wood", (x, -1.3, z), [(0, .085), (1.3 + h, .075)], tone(OLD * .85, .08), 11, mask=1.0, cap=(False, True), wob=.05); ROUND.append(("disc", x, z, .10))
    for z in (14.02, 14.98): M.beam("wood", (5.7, -.07, z), (7.0, -.07, z), .07, .10, SUGI * 1.3)
    c = np.array([20.66, 0, 4.26]); M.lathe("wood", c - UP * .2, [(0, .125), (.85, .115), (.90, .08)], tone(OLD * .8, .05), 13, wob=.05); STANDS[(20, 4)] = (.38, .80)
    M.tube("straw", [c + [.145 * np.cos(u), .36 + .013 * u, .145 * np.sin(u)] for u in np.linspace(0, 20, 60)], .022, ROPE, 6); M.tube("straw", [c + [.29 + .18 * np.cos(u), .03 + .005 * u, .32 + .18 * np.sin(u)] for u in np.linspace(0, 18, 60)], .024, ROPE * .95, 6); t = np.linspace(0, 1, 14); a, b = c + [-.08, .42, 0], np.array([18.7, -.30, 3.0]); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * .16, UP), .018, ROPE, 5)
    # rocks that never sink
    for k, (x, z) in enumerate(((9, 7), (16, 8), (11, 11), (17, 11), (10, 13))):
        b = BAR if z == 8 else FLAT; c = np.array([x + .5, 0, z + .5]); M.rock((c[0], -.62, c[2]), (1.20, 1.75, 1.14), tone(SEASTONE * 1.12, .05), sub=4, rough=.34, mask=1.0, top=.03, cuts=9); ROUND.append(("disc", c[0], c[2], .54))
        for q in range(7): a = q * .93 + k; s = R.uniform(.16, .44); p = c + np.array([np.cos(a), 0, np.sin(a)]) * R.uniform(.52, .68); M.rock((p[0], b - .02, p[2]), (s, s * .8, s), tone(SEASTONE, .14), sub=2, mask=1.0); ROUND.append(("disc", p[0], p[2], s * .42))
    for x, z in ((8.0, 8.0), (10.0, 11.0), (17.0, 11.0), (19.02, 8.0), (19.0, 11.0), (8.0, 11.0), (12.98, 11.0)): stake(M, (x, BAR - .05, z), 1.15); ROUND.append(("disc", x, z, .07))


def growth(M):
    """Pines of 6 to 7.5 m, two cherry trees, grass on the wall tops, weed at the water line. The trunks stand at a corner of their tile,
    the crowns lean away from the board where they can."""
    trees = {(0, 0): (7.6, (-1.1, -1.0)), (1, 0): (6.6, (.2, -1.6)), (5, 0): (7.0, (-.6, -1.5)), (20, 0): (6.8, (.9, -1.6)), (0, 14): (6.2, (-1.5, 1.3)), (1, 15): (6.0, (-.6, 2.0)), (21, 15): (6.0, (.8, 2.3)), (20, 13): (5.8, (-1.4, 2.0)), (12, 1): (6.4, (-1.5, -1.1)), (14, 1): (6.0, (1.3, -1.4)), (23, 2): (6.4, (-1.0, -1.6)), (24, 12): (5.6, (-1.3, 2.1)), (26, 12): (5.8, (.5, 2.4))}
    for k, ((x, z), (h, lean)) in enumerate(trees.items()):
        s = sym(x, z); assert s in "fe", (x, z, s); y = level(x, z) if s == "e" else beach(x + .5, z + .3); o = np.array([x + .78, y, z + .20]); pine(M, o, h, lean, seed=k * 3 + 2, first=.50 if z > 10 else .42, pads=5 if z > 10 else 9, spread=.92); STANDS[(x, z)] = (.34, .78); t = np.array([lean[0], 0, lean[1]]) * h * .30; BOXES.append((o[0] + t[0] - h * .34, y + h * .46, o[2] + t[2] - h * .32, o[0] + t[0] + h * .34, y + h * 1.02, o[2] + t[2] + h * .32)); BOXES.append((o[0] - .2, y, o[2] - .2, o[0] + .2, y + h * .5, o[2] + .2))
        for _ in range(9): blades(M, (x + .72 + R.normal(0, .42), y, z + .20 + R.normal(0, .22)), R.uniform(.26, .44), col=rgb(R.choice(["#7f8a4a", "#8f8f50", "#66793f"])))
    for k, (x, z, h, lean) in enumerate(((27, 3, 4.6, 0), (24, 10, 4.0, 0))): o = np.array([x + .74, H2 + .02, z + .22]); sakura(M, o, h, seed=k * 3 + 1); STANDS[(x, z)] = (.34, .80); BOXES.append((o[0] - h * .42, H2 + h * .40, o[2] - h * .42, o[0] + h * .42, H2 + h * .98, o[2] + h * .42)); BOXES.append((o[0] - .2, H2, o[2] - .2, o[0] + .2, H2 + h * .5, o[2] + .2))
    for _ in range(90):                                                                                          # tufts on beach and terraces, never in the middle of a tile
        x, z = R.uniform(0, 28), R.uniform(0, 16); s = sym(int(x), int(z))
        if s in "~utAdpbjsvSH" or (int(x) == 6 and s != "f"): continue
        x, z = int(x) + R.choice([.07, .93]) + R.uniform(-.06, .06), int(z) + R.uniform(0, 1); blades(M, (x, level(int(np.clip(x, 0, 27)), int(np.clip(z, 0, 15))) + .01, z), R.uniform(.22, .40), col=rgb(R.choice(["#7f8a4a", "#93955a", "#66793f"])))
    for x0, x1, z0, z1, y in ((22.05, 28, 13.95, 14.0, H1), (24.05, 28, 10.95, 11.0, H2), (22.0, 22.05, 1, 14, H1), (24.0, 24.05, 3, 11, H2), (12, 15, 4.95, 5.0, H1), (12, 12.05, 1, 5, H1)):
        for _ in range(int((x1 - x0 + z1 - z0) * 2.0)): p = (R.uniform(x0, x1), y - R.uniform(.05, .75), R.uniform(z0, z1)); blades(M, p, R.uniform(.20, .34), R.choice(["grass", "fern", "fern"]), rgb(R.choice(["#7f8a4a", "#5f7a45"])), n=1)
        for _ in range(int((x1 - x0 + z1 - z0) * .8)): s = R.uniform(.35, .7); p = np.array([[R.uniform(x0, x1) - .10, y - s * .42, R.uniform(z0, z1) + .10]]); M.cards(p, np.array([[-.4, .5, .77]]), np.array([[.866, 0, .5]]), np.array([[0, 1.0, 0]]), [[s, s]], cell("ivy", R.integers(0, 2))[None], [rgb("#6f8a48")], [.15], "sprig")
    for _ in range(520):                                                                                         # pebbles and shells along the tide lines and on the flats
        x, z = R.uniform(6.2, 20.8), R.uniform(5.8, 15); y = beach(x, z)
        if y < -.88: continue
        s = R.uniform(.030, .10) * (1.5 if R.random() < .1 else 1); M.rock((x, y + s * .12, z), R.uniform(.75, 1.3, 3) * [s * 1.2, s * .7, s], tone(rgb(R.choice(["#d9cfbd", "#8d8478", "#b9a58c", "#6e6a62", "#57534e", "#c7b0a0"])), .12), sub=1, g="detail", mask=.6, cuts=2)
    for _ in range(46):                                                                                          # bladder wrack left on the flats, kelp in the shallows
        x, z = R.uniform(7.2, 19.8), R.uniform(6, 15); y = beach(x, z)
        if -.88 < y < -.45: s = R.uniform(.3, .6); a = R.uniform(0, 6.28); M.cards(np.array([[x, y + .022, z]]), np.array([UP]), np.array([[np.cos(a), 0, np.sin(a)]]), np.array([[-np.sin(a), 0, np.cos(a)]]), [[s, s]], cell("weed", R.integers(0, 2))[None], [rgb(R.choice(["#6a6636", "#5a4a2c", "#4f6236"]))], [0.0], "sprig")
    for _ in range(60):
        x, z = R.uniform(7, 20), R.choice([R.uniform(.2, 5.6), R.uniform(12.5, 17)]); y = beach(x, z)
        if -1.6 < y < -.95: blades(M, (x, y, z), R.uniform(.45, .85), "kelp", rgb("#6b6a34"), n=2, sway=1.0)


# --- round the board ----------------------------------------------------------------------------------------------------------------------------
def islet(M, x, z, r, h, trees=2, seed=0, g="farcast"):
    q_ = np.random.default_rng(seed + 9)
    for k in range(7): a = k * .95 + seed; q = r * .50 * (k > 0); s = 1.25 if k == 0 else q_.uniform(.55, .95); M.rock((x + np.cos(a) * q, -.9, z + np.sin(a) * q), (r * q_.uniform(1.0, 1.5) * (1 if k == 0 else .8), 1.8 + h * 2.0 * s, r * q_.uniform(1.0, 1.4) * (1 if k == 0 else .8)), tone(SEASTONE * 1.1, .08), sub=4 if k == 0 and r > 2.5 else 3, rough=.36, g=g, mask=1.0, cuts=10); ROUND.append(("disc", x + np.cos(a) * q, z + np.sin(a) * q, r * .58 * (1 if k == 0 else .75)))
    for k in range(trees): pine(M, (x + q_.uniform(-.35, .35) * r, h * .72, z + q_.uniform(-.35, .35) * r), q_.uniform(3.4, 5.4) * min(1, .5 + r * .2), (q_.uniform(-1.4, 1.4), q_.uniform(-.8, .8)), g="farleaf", w=g, seed=seed * 7 + k, root=False, density=.8)
    for k in range(int(6 * r)): a, q = q_.uniform(0, 6.28), r * q_.uniform(0, .75); shrub(M, (x + np.cos(a) * q, h * .70 * (1 - (q / r) ** 2 * .6), z + np.sin(a) * q), q_.uniform(.5, 1.0), seed=k + seed * 50, col=rgb("#66793f") * q_.uniform(.8, 1.1), n=9)


def big_island(M, x, z, rx_, rz_, h, seed, trees=60, village=True):
    """An island far out: cliffs, a wooded back, a few lights. Seen through the haze it tells how wide the sea is."""
    q = np.random.default_rng(seed); n = 34; u = np.linspace(-1.12, 1.12, n); X, Z = np.meshgrid(x + u * rx_, z + u * rz_); r = np.hypot((X - x) / rx_, (Z - z) / rz_); P = flat(X, Z); shape = np.clip(1 - r * (1.0 + .45 * (fbm(P * .11, 3, seed) - .5) * 2), 0, 1); Y = -2.2 + (h + 2.2) * np.minimum(shape * 5.0, .34 + shape * .75) * np.clip(shape * 9, 0, 1) + (fbm(P * .22, 3, seed + 1) - .5) * h * .5 * np.clip(shape * 4, 0, 1); V = np.stack([X, Y, Z], -1); nr = unit(np.cross(np.gradient(V, axis=0), np.gradient(V, axis=1))); steep = np.clip((.80 - nr[..., 1]) * 5, 0, 1)[..., None]
    M.sheet("rock", V, SEASTONE * 1.15 * steep + rgb("#5d6b3e") * (1 - steep), .4, "far", flip=np.cross(V[0, 1] - V[0, 0], V[1, 0] - V[0, 0])[1] < 0); at = lambda a, b: float(np.interp(b, u * rz_ + z, [np.interp(a, u * rx_ + x, Y[i]) for i in range(n)]))
    for k in range(trees):
        a, b = x + q.uniform(-.8, .8) * rx_, z + q.uniform(-.8, .8) * rz_; y = at(a, b)
        if y > .8: (cedar(M, (a, y, b), q.uniform(5, 9), seed=seed + k, col=CEDAR * q.uniform(.85, 1.2), density=.55) if k % 3 else broadleaf(M, (a, y, b), q.uniform(4, 6.5), seed=seed + k, density=.45))
    for k in range(18): a = q.uniform(0, 6.28); s = q.uniform(1.0, 2.6); c = np.array([x + np.cos(a) * rx_ * .93, -.6, z + np.sin(a) * rz_ * .93]); M.rock(c, (s * 1.7, 1.6 + s * 1.3, s * 1.5), tone(SEASTONE * 1.05, .1), sub=3, rough=.36, g="far", mask=1.0); ROUND.append(("disc", c[0], c[2], s * .66))


def beyond(M):
    Y = lambda x, z: beach(x, z); q = np.random.default_rng(12)
    # the harbour in the west: real houses, the nearest with real tiles
    for x, z, w, d, h, ax, sd, real in ((-5.6, -3.4, 7.0, 5.0, 3.7, "x", 1, True), (-6.2, 3.8, 5.2, 7.0, 3.9, "z", 2, True), (-4.6, -11.8, 8.0, 5.4, 4.0, "x", 0, False), (-13.6, -7.4, 6.4, 6.0, 4.2, "x", 3, False), (-14.4, 1.2, 6.4, 6.0, 3.8, "z", 1, False), (-15.4, 9.8, 7.4, 5.6, 4.0, "x", 2, False), (-6.6, 12.4, 5.2, 6.6, 3.7, "z", 0, True), (-15.2, -16.2, 8.2, 6.0, 4.2, "x", 1, False), (-24.0, -6.0, 8.0, 6.4, 4.2, "x", 2, False), (-24.5, 5.0, 7.0, 7.4, 4.2, "z", 0, False), (-8.8, -20.8, 7.4, 5.4, 3.9, "x", 2, False), (-19.5, -25.0, 8.0, 6.0, 4.2, "x", 3, False), (-7.6, 20.6, 7.0, 5.2, 3.7, "x", 1, False)): house(M, x, z, w, d, h, Y(x, z), ax, seed=sd, real=real); FIRES.append((np.array([x - w * .1, Y(x, z) + 1.4, z + d / 2 + .5]), .9, 4.4, .4)); FIRES.append((np.array([x - w / 2 - .5, Y(x, z) + 1.4, z]), .9, 4.4, .4))
    # quay of the harbour with a stone edge, landing stage and nets
    for z in (-5.0, -9.0, -13.0): M.beam("wood", (4.2, .10, z), (8.6, .10, z), .9, .08, OLD * .9, g="farcast"); [M.lathe("wood", (x, -2, z + s * .38), [(0, .1), (2.35, .09)], OLD * .8, 8, g="farcast", mask=1.0) for x in (5.2, 6.8, 8.3) for s in (-1, 1)]; boat(M, (7.6, -.62, z + 1.2), 3.6, 4 + z, 0, "farcast", cargo=True)
    ships = ship(M, (14.6, -.60, -27.5), 13.5, 162); [lamp(p, .8, 6, .14) for p in ships]; ROUND.append(("disc", 14.6, -27.5, 1.8))
    for p, L, yaw in (((9.4, -.62, -27.0), 4.0, 30), ((24.0, -.62, -8.0), 3.6, -40), ((3.4, -.62, 21.0), 3.6, 64), ((14.6, -.62, 20.4), 3.8, 150)): boat(M, p, L, yaw, 0, "farcast", cargo=True)
    # trees of the harbour and of both shores
    for k, (x, z, h) in enumerate(((-2.0, 1.4, 7.4), (-1.6, -6.8, 7.8), (1.8, -4.4, 7.0), (-9.6, -.6, 8.0), (-10.2, 7.8, 7.6), (-2.6, 16.8, 6.4), (-9.8, 16.6, 7.0), (24.4, -3.0, 7.4), (27.4, -4.4, 8.0), (30.4, -5.0, 7.6), (1.0, -9.2, 7.4), (-1.0, -15.4, 7.8), (24.6, 18.4, 6.0), (28.6, 18.0, 6.2), (32.4, 20.4, 6.6), (-19.0, -1.0, 8), (-20.6, 12.2, 8), (-10.6, -13.0, 7.6), (26.5, -8.6, 7.2), (-3.4, 22.6, 6.2), (-12.8, 21.0, 7.0))): pine(M, (x, Y(x, z) if x < 28 else float(hill(x, z)), z), h, (q.uniform(-1.4, .6), q.uniform(-1.0, .8)), g="farleaf", w="farcast", seed=60 + k, density=.85)
    # the wood behind the shrine
    k = 0; spots = [(36.6, 1.2, 12), (37.4, 4.6, 14), (37.0, 8.4, 13), (37.6, 12.0, 12.5), (32.6, -1.4, 10.5), (35.4, -2.4, 12), (31.6, 14.2, 7.0), (34.6, 15.2, 8.0), (38.6, 15.6, 11), (39.6, 6.6, 15), (40.4, 2.6, 14), (40.6, 10.2, 14)] + [(q.uniform(38, 78), q.uniform(-14, 30), q.uniform(10, 15)) for _ in range(150)] + [(q.uniform(30, 80), q.uniform(-60, -8), q.uniform(8, 13)) for _ in range(110)] + [(q.uniform(42, 66), q.uniform(12, 32), q.uniform(9, 13)) for _ in range(26)] + [(43 + 3.1 * (i % 4) + q.uniform(-.8, .8), 8 + 3.4 * (i // 4) + q.uniform(-.9, .9), q.uniform(9, 12.5)) for i in range(16)]
    for x, z, h in spots:
        y = float(hill(x, z)); k += 1
        if y < 1.0 or (z > 14 and x < 42 and h > 9): continue
        h = 6.0 + (h - 7.0) * .5                                                                                 # the giants of this wood are 6 to 10 m
        if k % 6 == 0: broadleaf(M, (x, y, z), h * .62, seed=k, col=BROAD * q.uniform(.75, 1.15), density=.8 if x < 45 else .55)
        else: cedar(M, (x, y, z), h, seed=k, col=CEDAR * q.uniform(.80, 1.2) * (1, q.uniform(.94, 1.10), 1), density=1.0 if x < 45 else .6)
    tamagaki(M, (28.4, H1 + .0, 14.0), (36.0, float(hill(36.0, 14.0)), 14.0), g="farcast"); tamagaki(M, (28.4, H1, 1.0), (35.6, float(hill(35.6, 1.0)) - .1, 1.0), g="farcast")
    for x, z in ((29.4, 12.4), (31.8, 12.6), (34.2, 12.8), (29.6, 1.9), (32.4, 1.6), (30.6, 13.2), (33.0, 13.4)): shrub(M, (x, float(hill(x, z)), z), q.uniform(1.0, 1.5), g="leaf", seed=int(x * 7), n=26)
    for k in range(70):                                                                                          # azaleas, ferns and mossy boulders on the slope
        x, z = q.uniform(28.6, 40), q.uniform(-6, 24); y = float(hill(x, z)); hall_ = 27.6 < x < 36 and 1.8 < z < 11.6
        if y < .35 or hall_: continue
        if k % 4 == 0: M.rock((x, y + .02, z), (q.uniform(.6, 1.5), q.uniform(.5, 1.1), q.uniform(.6, 1.3)), tone(SEASTONE, .1), sub=3, rough=.36, g="farcast", mask=.9)
        else: shrub(M, (x, y - .05, z), q.uniform(.8, 1.5), seed=k + 300, col=rgb("#5d7040") * q.uniform(.8, 1.15) * (q.uniform(.9, 1.15), 1, .9))
    for k in range(150):                                                                                         # undergrowth further up
        x, z = q.uniform(37, 66), q.uniform(-10, 32); y = float(hill(x, z))
        if y > 1.2: shrub(M, (x, y - .05, z), q.uniform(1.0, 2.1), seed=k + 700, col=rgb(q.choice(["#4f6a3c", "#5d7040", "#6b7a44", "#476242"])) * q.uniform(.8, 1.1), n=11, name=q.choice(["azalea", "broad"]))
    for k in range(260): x, z = q.uniform(28.5, 38), q.uniform(-4, 24); y = float(hill(x, z)); (blades(M, (x, y - .02, z), q.uniform(.4, .8), q.choice(["grass", "fern"]), rgb(q.choice(["#5b7a3e", "#6f8446", "#4c6a3a", "#8a8148"])), g="sprig", n=2) if y > .3 and not (27.6 < x < 36 and 1.8 < z < 11.6) else None)
    for k in range(240): x, z = q.uniform(-22, -1.2), q.uniform(-24, 24); y = Y(x, z); (blades(M, (x, y - .02, z), q.uniform(.4, .8), "grass", rgb(q.choice(["#7f8a4a", "#93955a", "#66793f"])), g="sprig", n=2) if green(np.array(x), np.array(y), np.array(z)) > .35 else None)
    # the south-east corner: a coppice that comes down to the sea, boulders at its foot
    for k in range(34):
        x, z = 33.5 + 23 * ((k * .618) % 1), 14.6 + 11 * ((k * .755) % 1); y = float(hill(x, z))
        if y < .7: continue
        if k % 3 == 0: pine(M, (x, y - .1, z), q.uniform(5.0, 6.6), (q.uniform(-.8, .8), q.uniform(-.4, .8)), g="farleaf", w="far", seed=k + 60, density=.6)
        else: broadleaf(M, (x, y - .1, z), q.uniform(4.4, 6.4), seed=k + 520, col=(BROAD if k % 3 == 1 else rgb("#5d7a3c")) * q.uniform(.8, 1.1), density=.75)
    zz = np.linspace(14, 40, 261)
    for x in np.arange(29.6, 62, 1.5):
        h_ = np.array([float(hill(x, z)) for z in zz]); c_ = np.nonzero(h_ < -.35)[0]
        if len(c_) == 0: continue
        if q.random() < .42: continue
        for j in range(int(q.integers(1, 4))):
            s = q.uniform(.7, 1.5) if j == 0 else q.uniform(.22, .55); a, z = x + q.uniform(-.5, .5) + j * 1.0, zz[c_[0]] + q.uniform(-1.3, 1.0) * (1 if j else .7); M.rock((a, -.45, z), (s * q.uniform(1.4, 2.2), 1.0 + s * q.uniform(.4, 1.0), s * q.uniform(1.2, 1.7)), tone(SEASTONE * 1.05, .12), sub=2, rough=.36, g="farcast", mask=1.0); ROUND.append(("disc", a, z, s * .62))
    for k in range(16):                                                                                          # and shrubs under the pines of the south-west shore
        x, z = q.uniform(-12, -.8), q.uniform(16.5, 25); y = float(Y(x, z))
        if y > .1: shrub(M, (x, y - .05, z), q.uniform(.8, 1.5), seed=k + 900, col=rgb(q.choice(["#5d7040", "#6b7a44", "#7a8a4a"])) * q.uniform(.85, 1.1), n=12, name=q.choice(["azalea", "broad"]))
    # rocks, islets and the islands of the open sea
    for x, z, r, h, t, s in ((3.2, -22.5, 1.9, 1.4, 2, 1), (17.6, -9.6, 1.5, 1.0, 2, 2), (23.6, -19.5, 2.8, 2.4, 3, 3), (8.4, 25.0, 1.4, .6, 1, 5), (24.0, -31.0, 4.2, 3.6, 4, 6), (6.0, -34.5, 3.4, 2.8, 3, 7)): islet(M, x, z, r, h, t, s)
    big_island(M, 15.0, -47.0, 15, 7.5, 10, 21, 26)
    for x, z, s in ((9.6, -3.2, .6), (16.8, -4.6, .8), (11.6, 18.6, .7), (16.4, 20.6, .9), (5.0, 21.4, .8), (18.4, 17.6, .5), (8.4, 17.4, .45), (20.8, 22.6, 1.0), (10.6, -6.4, .5), (15.4, -7.6, .45), (21.6, -5.2, .7), (13.0, 23.2, .6)):
        M.rock((x, -.7, z), (s * 1.6, 1.4 + s * .7, s * 1.5), tone(SEASTONE, .1), sub=3, rough=.34, g="farcast", mask=1.0, cuts=9); ROUND.append(("disc", x, z, s * .68))
        for j in range(3): a = q.uniform(0, 6.28); w = s * q.uniform(.3, .6); M.rock((x + np.cos(a) * s * .95, -.7, z + np.sin(a) * s * .95), (w * 1.6, 1.2 + w * .5, w * 1.5), tone(SEASTONE, .1), sub=2, rough=.34, g="farcast", mask=1.0)
    for n in np.arange(3.2, 60, 1.35):                                                                             # boulders where the wood meets the sea
        z = -n + q.uniform(-.5, .5); x = float(coast_e(z)) + q.uniform(-.7, 1.4); s = q.uniform(.45, 1.35); M.rock((x, -.35, z), (s * 1.7, 1.3 + s * .9, s * 1.6), tone(SEASTONE * 1.05, .1), sub=3 if n < 24 else 2, rough=.36, g="farcast", mask=1.0); ROUND.append(("disc", x, z, s * .66))
        if n % 2 < 1: z = -n; x = float(coast_w(z)) + q.uniform(-1.0, .5); s = q.uniform(.3, .8); M.rock((x, -.35, z), (s * 1.7, 1.0 + s * .9, s * 1.6), tone(SEASTONE * 1.05, .1), sub=2, rough=.36, g="farcast", mask=1.0)
    for x, z in ((-2.4, 7.2), (-3.0, 7.6), (-2.5, 8.3), (-1.0, -1.6), (-1.5, -1.3)): barrel(M, (x, Y(x, z), z), .30, .62, "farcast")
    boat(M, (-2.6, Y(-2.6, 10.6), 10.6), 3.4, 24, 8, "farcast", cargo=False); nets(M, (-2.2, Y(-2.2, 13.8), 13.8), 14, "farcast", w=2.6, h=2.0); nets(M, (-1.8, Y(-1.8, -3.4), -3.4), -8, "farcast", w=2.6, h=2.0)
    for x, z in ((-1.4, .6), (-1.4, 6.0), (-1.4, 11.6), (2.4, -6.6), (-1.0, -10.0)): lamp(lantern_post(M, (x, Y(x, z), z), 1, 3.0, g="farcast"), 1.0, 5.0, .12)
    for i in range(9): x = -6 + 1.5 * i; M.lathe("wood", (x, -1.8, 23.6 + .3 * i), [(0, .09), (2.4, .08)], tone(OLD * .8, .1), 8, g="farcast", mask=1.0) if i % 2 == 0 else None


def dress(M):
    """What people and the sea leave on the beach. It stands against walls, at tile corners or beside the board, never in the way."""
    y = beach
    for x, z, r, h in ((.76, 5.26, .19, .42), (.38, 5.14, .16, .36), (3.24, 12.86, .18, .42), (3.24, 13.26, .15, .36), (22.24, 11.10, .16, .38)): barrel(M, (x, y(x, z) if x < 20 else H1 + .02, z), r, h)
    for x, z, s, a in ((3.27, 3.42, .38, 8), (3.24, 3.90, .34, -10), (.70, 12.96, .38, 5), (20.20, 13.84, .36, 12), (20.62, 13.90, .30, -20)): crate(M, (x, y(x, z), z), s, a)
    crate(M, (3.26, y(3.23, 3.55) + .33, 3.62), .30, 24); crate(M, (20.40, y(20.4, 13.8) + .30, 13.86), .28, -6)
    for x, z, L, a in ((6.62, 5.72, .95, 74), (6.70, 12.62, 1.1, 96), (20.42, 11.86, .9, 60), (4.30, 15.70, 1.2, 12), (1.2, 7.05, .8, 160), (10.4, 12.2, .7, 30), (15.2, 6.4, .6, 110)): driftwood(M, (x, y(x, z), z), L, a)
    for x, z, h in ((6.98, .42, .95), (7.10, 1.02, .85), (7.3, .1, 1.05), (7.02, 12.40, .9), (7.10, 13.10, 1.0), (7.02, 15.40, 1.05), (6.60, 16.10, 1.0), (7.5, 16.3, .95), (19.98, 13.10, 1.0), (19.90, 14.05, .9), (20.10, 15.10, 1.05), (20.00, 1.00, .95), (20.10, 1.80, .85), (19.8, .3, 1.0), (20.6, 16.4, 1.05), (5.4, 17.4, 1.0), (22.4, 18.2, 1.05), (3.2, 19.0, 1.1), (21.4, 17.2, 1.0), (4.4, 18.4, 1.05)):
        for _ in range(3): a, b = x + R.normal(0, .20), z + R.normal(0, .20); blades(M, (a, max(y(a, b), -.95) - .03, b), h * .62, "reed", rgb(R.choice(["#8f9654", "#a09a58", "#7d8a4c"])), g="leaf", n=2, sway=.7, aspect=2.0)
    fence(M, (-.16, y(-.16, 1.9), 1.9), (-.16, y(-.16, 7.3), 7.3)); fence(M, (-.16, y(-.16, 10.9), 10.9), (-.16, y(-.16, 15.7), 15.7)); fence(M, (22.3, y(22.3, 15.95), 16.1), (27.9, y(27.9, 15.95), 16.1))
    for k in range(330):                                                                                         # stones on the dry beach, along tile lines
        x, z = R.uniform(-2, 28.4), R.uniform(-1, 17); a = R.random() < .5; x, z = (np.round(x) + R.normal(0, .07), z) if a else (x, np.round(z) + R.normal(0, .07)); h = y(x, z)
        if h < -.10 or (22 < x < 28.6 and 1 < z < 14) or x > 28: continue
        s = R.uniform(.025, .10); M.rock((x, h + s * .1, z), (s * 1.3, s * .8, s), tone(rgb(R.choice(["#8d8478", "#a3937c", "#6e6a62", "#c4b59c"])), .1), sub=1, g="detail", cuts=2)
    for k in range(170):                                                                                         # dune grass where nobody walks
        x, z = [(R.normal(-.25, .16), R.uniform(1.5, 15.8)), (R.uniform(21.2, 28.0), 14.12 + abs(R.normal(0, .10)) + (15.7 - 14.12) * (R.random() < .6)), (R.uniform(0, 6.4), -.2 - abs(R.normal(0, .5))), (R.uniform(20.6, 28), -.1 - abs(R.normal(0, .4)))][k % 4]
        if (22 <= x < 24 and z < 15.2): continue
        blades(M, (x, y(x, z), z), R.uniform(.34, .62), R.choice(["grass", "grass", "grass", "flower"]), rgb(R.choice(["#7f8a4a", "#93955a", "#66793f"])))


def build():
    M = Kit(); ground(M); walls(M); stairs(M); paving(M); furniture(M); growth(M); beyond(M); dress(M); return M


if __name__ == "__main__":
    import time
    t = time.time(); M = build(); print("built", time.time() - t); m = M.merged(); print("merged", time.time() - t); tot = 0
    for k in sorted(m): print("%-28s %8d verts %8d tris" % (k, len(m[k][0]), len(m[k][5]))); tot += len(m[k][5])
    print("all", tot, "lamps", len(LAMPS), "fires", len(FIRES), "boxes", len(BOXES))
