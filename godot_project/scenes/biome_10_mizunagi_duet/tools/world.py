"""潮待ちの鳥居道: the whole bay in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m."""
import numpy as np
from mason import *
from props import *
from board import *
from shore import bed, deck_west, deck_east, foot, seat, coast_w, coast_e

SAND, WETSAND, GRAVEL = rgb("#9c8663"), rgb("#806b50"), rgb("#8f8671")
WALL = rgb("#8E877A"); PAVE = rgb("#a59d8f"); SEASTONE = rgb("#6f6a62"); LOOSE = rgb("#7d776c")
H1, H2 = E, 2 * E

FIRES = []      # kind, position, energy, reach: lanterns, baked into the warm channel
LAMPS = []      # the ones the sea can mirror: position, strength
SLOTS = {}
BOXES = []      # tall things a figure can stand behind: x0, y0, z0, x1, y1, z1
ROUND = []      # what the water washes round: x, z, radius
STANDS = {}     # tile -> where the feet go inside it (dx, dz), when something shares the tile


def slot(name, origin, note, floats=False): SLOTS[name] = dict(origin=[float(a) for a in origin], note=note, floats=floats); return "slot_" + name


def lamp(p, e=1.0, reach=3.8, sea=True):
    FIRES.append(("lamp", p, e, reach))
    if sea: LAMPS.append((np.asarray(p, float), e))


def stony(s, y):
    r = R.random(); return WALL * (1.0 if r < .55 else (rgb("#fff3e2") if r < .75 else rgb("#d9e2e6")))


# --- ground --------------------------------------------------------------------------------------------------------------------
def sheet(M, xs, zs, fy, ft, g, skip=None, kind="sand", mask=.3):
    X, Z = np.meshgrid(xs, zs); Y = fy(X, Z); P = np.stack([X, Y, Z], -1); c = len(xs); n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel()
    if skip is not None: a = a[~skip((X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2)]
    f = np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]); used, inv = np.unique(f, return_inverse=True); t = np.clip(ft(X, Y, Z), 0, 1).reshape(-1, 3)
    M.add(kind, P.reshape(-1, 3)[used], n.reshape(-1, 3)[used], P[..., [0, 2]].reshape(-1, 2)[used], inv.reshape(-1, 3), t[used], mask, g)


def sand_tint(X, Y, Z):
    P = np.stack([X, 0 * X, Z], -1); n1, n2 = fbm(P * .5, 3, 31), fbm(P * 2.6, 2, 32); low = np.clip((-.10 - Y) / .45, 0, 1)[..., None]; t = SAND * (1 - low) + WETSAND * .98 * low; deep = np.clip((-.95 - Y) / .8, 0, 1)[..., None]; t = t * (1 - deep) + rgb("#7c8068") * deep
    n3 = fbm(P * .23, 3, 77); t = t * (.80 + .34 * n1 + .12 * (n2 - .5))[..., None]; t = t * (1 - np.clip((n3 - .50) * 6, 0, 1)[..., None] * (1 - low) * [.16, .20, .24]); out = np.maximum(np.maximum(-X - 1.5, X - 29), np.maximum(-Z - 3, Z - 19)); gr = np.clip((fbm(P * .30, 3, 8) - .47) * 7 + out * .10, 0, 1) * np.clip((Y - .02) / .10, 0, 1) * np.clip(out + .4, 0, 1); gr = gr[..., None]
    return t * (1 - gr) + rgb("#66733f") * (.72 + .55 * n2[..., None]) * gr


def hill(x, z):
    """Wooded slope behind the shrine: it leaves each terrace at the height of that terrace and runs out to the beach north and south."""
    x, z = np.asarray(x, float), np.asarray(z, float); P = np.stack([x, 0 * x, z], -1); st = lambda a: a * a * (3 - 2 * a); k = np.clip((x - 28.5) / 9, 0, 1); up = st(np.clip((z - 2.6) / .5, 0, 1)) * st(np.clip((11.5 - z) / .5, 0, 1)); base = H1 + (H2 - H1) * np.maximum(up, np.clip((x - 28.6) / 2.4, 0, 1))
    core = base * .98 + k ** 1.1 * 5.2 + (fbm(P * .25, 3, 41) - .5) * 1.6 * np.clip(k * 4, 0, 1) + (fbm(P * 1.1, 2, 43) - .5) * .22 * np.clip((x - 28.6) * 2, 0, 1)
    w = st(np.clip((z + 1.5) / 2.6, 0, 1)) * st(np.clip((17.0 - z) / 3.0, 0, 1)); land = bed(x, z) + np.clip(x - coast_e(z) - 3.4, 0, 9) * .55
    return core * w + np.minimum(core, land) * (1 - w)


def skirt(M):
    """The rim of the fine ground hangs down a little, so that no gap opens to the coarser land round it."""
    ring = [(a, -3.0) for a in np.arange(-2, 30, .2)] + [(30.0, a) for a in np.arange(-3, 19.4, .2)] + [(a, 19.4) for a in np.arange(30, -2, -.2)] + [(-2.0, a) for a in np.arange(19.4, -3, -.2)]; P = np.array(ring + ring[:1]); c = np.array([14, 8.2]); y = bed(P[:, 0], P[:, 1]); o = P + unit(P - c) * .22
    A, B = np.stack([P[:, 0], y, P[:, 1]], 1), np.stack([o[:, 0], y - .16, o[:, 1]], 1); n = len(P); i = np.arange(n - 1); t = np.concatenate([sand_tint(A[:, 0], A[:, 1], A[:, 2])] * 2)
    M.add("sand", np.concatenate([A, B]), np.repeat([UP], 2 * n, 0), np.concatenate([P, o]), np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]), np.clip(t, 0, 1), .3, "far")


def ground(M):
    under = lambda x, z: (x > 22.25) & (z > 1.25) & (z < 13.75) | (x > 12.3) & (x < 14.7) & (z > 1.3) & (z < 4.7) | (x > 28.0) & (z > .2) & (z < 14.4)
    fine = lambda x, z: (x > -2) & (x < 30) & (z > -3) & (z < 19)
    sheet(M, np.arange(-2, 30.01, .2), np.arange(-3, 19.41, .2), bed, sand_tint, "world", under); skirt(M)
    sheet(M, np.arange(-34, 62.1, 1.6 if M.calm else .8), np.arange(-35, 48.1, 1.6 if M.calm else .8), bed, sand_tint, "far", lambda x, z: (x > -2) & (x < 30) & (z > -3) & (z < 19.4))
    # level 1: pale gravel under the trees; level 2 is paved, with gravel only where the paving ends
    def g1(X, Y, Z):
        P = np.stack([X, 0 * X, Z], -1); n1, n2 = fbm(P * .8, 3, 51), fbm(P * 3, 2, 52); mo = np.clip((n1 - .47) * 7, 0, 1)[..., None]; return GRAVEL * (.86 + .24 * n2[..., None]) * (1 - mo * .7) + MOSS * (.80 + .45 * n2[..., None]) * mo * .7
    rough = lambda h: (lambda X, Z: h + .010 + .030 * (fbm(np.stack([X, 0 * X, Z], -1) * 1.6, 2, 53) - .5))
    sheet(M, np.arange(22.1, 28.51, .4), np.arange(1.1, 14.01, .4), rough(H1), g1, "world", lambda x, z: (x > 24.3) & (z > 3.3) & (z < 10.7)); sheet(M, np.arange(12.08, 14.93, .4), np.arange(1.08, 4.95, .4), rough(H1), g1, "world")
    sheet(M, np.arange(24.1, 28.51, .4), np.arange(3.1, 11.0, .4), rough(H2 - .03), g1, "world")
    def forest(X, Y, Z):
        P = np.stack([X, 0 * X, Z], -1); n1, n2 = fbm(P * .4, 3, 61), fbm(P * 1.9, 2, 62); litter = np.clip((n1 - .47) * 9 + (n2 - .5) * 2, 0, 1)[..., None]; edge = np.clip(1 - (X - 28) / 1.4, 0, 1)[..., None] * .5; return (rgb("#4f5c36") * (1 - litter) + rgb("#6b5438") * litter) * (.80 + .40 * n1 + .45 * (n2 - .5))[..., None] * (1 - edge) + GRAVEL * .72 * edge
    sheet(M, np.arange(28, 62.1, 1.6 if M.calm else .8), np.arange(-14, 34.1, 1.6 if M.calm else .8), hill, forest, "far", lambda x, z: (x < 33.6) & (z > -2) & (z < 18)); sheet(M, np.arange(28, 33.81, .29), np.arange(-2.2, 18.41, .4 if M.calm else .3), hill, forest, "far")


def walls(M):
    """Dry stone walls with cap stones, the stairs and the stones the sea piled up below the island."""
    w = lambda P: np.clip(.62 + .38 * (P[:, 1] + .05) / .30, .62, 1.0)
    cap = tone(GRANITE * 1.08, .02)
    M.ishigaki(west(22, 0, 1), 0, 13, -.25, H1 - .02, stony, batter=.09); M.coping(west(22, 0, 1), 0, 7, H1 - .06, cap, w=.30, over=.04); M.coping(west(22, 0, 1), 9, 13, H1 - .06, cap, w=.30, over=.04)
    M.ishigaki(south(22, 0, 14), 0, 8.4, -.25, H1 - .02, stony, batter=.09); M.coping(south(22, 0, 14), 2, 8.4, H1 - .06, cap, w=.30, over=.04)
    M.ishigaki(west(24, 0, 3), 0, 8, H1 - .10, H2 - .02, stony, batter=.09, seed=3); M.coping(west(24, 0, 3), 0, 3, H2 - .06, cap, w=.30, over=.04); M.coping(west(24, 0, 3), 5, 8, H2 - .06, cap, w=.30, over=.04)
    M.ishigaki(south(24, 0, 11), 0, 6, H1 - .10, H2 - .02, stony, batter=.09, seed=5); M.coping(south(24, 0, 11), 0, 1, H2 - .06, cap, w=.30, over=.04); M.coping(south(24, 0, 11), 2, 6, H2 - .06, cap, w=.30, over=.04)
    sea = lambda s, y: (stony(s, y) if y > -.02 else SEASTONE * rgb("#e2ecd8"))
    M.ishigaki(west(12, 0, 1), 0, 4, -1.7, H1 - .02, sea, batter=.10, size=(.44, .34), mask=1.0, wet=w); M.coping(west(12, 0, 1), 0, 1, H1 - .06, cap, w=.30, over=.04); M.coping(west(12, 0, 1), 2, 4, H1 - .06, cap, w=.30, over=.04)
    M.ishigaki(south(12, 0, 5), 0, 3, -1.7, H1 - .02, sea, batter=.10, size=(.44, .34), mask=1.0, wet=w, seed=2); M.coping(south(12, 0, 5), 0, 1, H1 - .06, cap, w=.30, over=.04); M.coping(south(12, 0, 5), 2, 3, H1 - .06, cap, w=.30, over=.04)
    M.ishigaki(east(15, 0, 5), 0, 4, -1.7, H1 - .02, sea, batter=.10, size=(.6, .5), mask=1.0); M.coping(east(15, 0, 5), 2.0, 4, H1 - .06, cap, w=.30, over=.04); M.coping(east(15, 0, 5), 0, 1, H1 - .06, cap, w=.30, over=.04); M.coping(north(15, 0, 1), 0, 3, H1 - .06, cap, w=.30, over=.04)
    M.coping(north(28.4, 0, 1), 0, 6.4, H1 - .06, cap, w=.30, over=.04); M.coping(north(28.4, 0, 3), 0, 4.4, H2 - .06, cap, w=.30, over=.04)
    for x, z, sx, sz in ((12, 5, -1, 1), (15, 5, 1, 1), (12, 1, -1, -1)): M.corner(x, z, sx, sz, -1.7, H1 - .02, sea, batter=.10, mask=1.0)
    for x, z, sx, sz, a, b in ((22, 14, -1, 1, -.25, H1), (22, 1, -1, -1, -.25, H1), (24, 11, -1, 1, H1 - .10, H2), (24, 3, -1, -1, H1 - .10, H2)): M.corner(x, z, sx, sz, a, b - .02, stony, batter=.09)
    ROUND.append(("box", 11.85, .85, 15.15, 5.15))
    for x, z, s in ((11.75, 5.15, .7), (11.7, 3.7, .55), (15.2, 5.2, .75), (12.6, 5.4, .45), (14.6, 5.45, .5), (15.35, 4.4, .5), (11.6, 1.3, .6), (11.95, 5.75, .4), (15.15, 5.95, .38)):
        M.rock((x, -1.0, z), (s * 1.5, 1.5 + s * .5, s * 1.4), tone(SEASTONE, .10), sub=1, mask=1.0); ROUND.append(("disc", x, z, s * .62))


def stairs(M):
    def flight(i, j, lo, hi, dx, dz, n=5, extra=0, wet=0.0, sides=True):
        c = np.array([i + .5, 0, j + .5]); d = np.array([dx, 0, dz], float); s = np.array([-dz, 0, dx], float); rot = np.stack([s, UP, np.cross(s, UP)], 1)
        for k in range(-extra, n):
            y = lo + (hi - lo) * (k + 1) / n; p = c + d * ((k + .5) / n - .5); m = 2; cut = np.array([-.5, .16 if k % 2 else -.18, .5])
            for q in range(m): a, b = cut[q], cut[q + 1]; M.box("stone", p + s * (a + b) / 2 + UP * (y - .24), (b - a - .012, .48, 1 / n + .03), tone(GRANITE * (.90 if y > .1 else .70), .05), rot, bevel=.022, jit=.003, drop="D", chip=.16, mask=1.0 if y < .05 else .2)
    for j in (3, 8, 9): flight(21, j, 0, H1, 1, 0)
    for j in (6, 7): flight(23, j, H1, H2, 1, 0)
    flight(25, 11, H1, H2, 0, -1)
    for i in (22, 23): flight(i, 14, 0, H1, 0, -1)
    flight(13, 5, 0, H1, 0, -1, extra=4)
    M.box("rock", (13.5, -.85, 5.5), (.96, 1.6, .98), SEASTONE * .8, bevel=.05, mask=1.0); ROUND.append(("box", 12.95, 5.0, 14.05, 6.35))
    for s, z0, z1 in ((21.0, 2.94, 3), (21.0, 4, 4.06), (21.0, 7.94, 8), (21.0, 10, 10.06)):       # low cheek walls beside the western stairs
        for k in range(3): M.box("stone", (21.18 + .33 * k, .17 + .17 * k, (z0 + z1) / 2), (.33, .42 + .34 * k, .16), tone(GRANITE * .95, .08), bevel=.03, jit=.006, chip=.2)


def paving(M):
    """Level 2: grey-beige flags. Level 1 and the island: stepping stones along the way to the shrine."""
    for z in range(3, 11):
        for x in range(24, 28):
            s = sym(x, z)
            if s == "S": continue
            M.flags(x, z, H2 + .02, PAVE * (1.0 if s != "E" else .9), spread=.08, hue=.02, mask=.35)
    for x, z in ((22, 8), (22, 9), (23, 8), (22, 7), (22, 6), (23, 9), (23, 10), (24, 11), (24, 12), (25, 12), (23, 13), (22, 13), (23, 12), (22, 3), (22, 4)): steps(M, x, z, H1 + .03)
    for x, z in ((12, 2), (13, 2), (14, 3), (13, 3), (13, 4), (13, 1)): steps(M, x, z, H1 + .03, 2)
    for x, z in ((4, 9), (5, 9), (6, 9), (5, 8), (3, 9), (2, 9), (1, 8), (0, 8), (20, 9), (20, 3)): steps(M, x, z, float(bed(x + .5, z + .5)) + .035, 2, .92)


def steps(M, x, z, y, n=3, k=1.0):
    """飛び石: a few worn, rounded stones in one tile."""
    spots = {2: [(.32, .36, .44), (.70, .68, .40)], 3: [(.30, .30, .42), (.72, .44, .36), (.38, .76, .36)]}[n]
    for dx, dz, r in spots:
        if R.random() < .5: dx = 1 - dx
        a = np.sort(R.uniform(0, 6.28, 9)); a = np.linspace(0, 2 * np.pi, 10)[:-1] + R.uniform(-.18, .18, 9); q = np.stack([np.cos(a), np.sin(a)], 1) * r * .52 * R.uniform(.86, 1.12, (9, 1)); c = np.array([x + dx, y - .05, z + dz]); t = tone(GRANITE * .98 * k, .08); m = 9
        o, i2 = np.stack([c[0] + q[:, 0], np.full(m, c[1]), c[2] + q[:, 1]], 1), np.stack([c[0] + q[:, 0] * .84, np.full(m, c[1] + .055), c[2] + q[:, 1] * .84], 1); V = np.concatenate([o, i2, [c + UP * .062]]); d = np.stack([q[:, 0], 0 * a, q[:, 1]], 1); d = unit(d); N = np.concatenate([unit(d + UP * .25), unit(d * .30 + UP), [UP]]); F = []
        for j in range(m): b = (j + 1) % m; F += [[j, b, m + b], [j, m + b, m + j], [m + j, m + b, 2 * m]]
        M.add("stone", V, N, V[:, [0, 2]], F, np.concatenate([np.repeat(t[None] * .7, m, 0), np.repeat(t[None], m + 1, 0)]), .25)


# --- what stands on the board -----------------------------------------------------------------------------------------------------
def furniture(M):
    for p in torii(M, (13.5, BAR, 9.5), slot("great_torii", (13.5, BAR, 9.5), "海の大鳥居（幅5.1×高さ4.5m・脚の控え柱の奥行き2.1m。南が正面。原点は砂州の面で、脚は0.2m埋めてある。提灯2つ付き）")): lamp(p, 1.5, 5.0)
    for s in (-1, 1):
        ROUND.append(("disc", 13.5 + s * 1.53, 9.5, .27)); [ROUND.append(("disc", 13.5 + s * 1.54, 9.5 + q * .78, .14)) for q in (-1, 1)]
    bridge(M, 7.0, 12.0, 2.5, deck_west, BED, slot("bridge_west", (9.5, 0, 2.5), "西の反橋（長さ5.0×幅1.1m・板の高さは西端0.05、中央1.36、東端1.03m。欄干は板から0.55m）")); bridge(M, 15.0, 20.0, 3.5, deck_east, BED, slot("bridge_east", (17.5, 0, 3.5), "東の反橋（長さ5.0×幅1.1m・板の高さは西端1.03、中央1.36、東端0.05m。欄干は板から0.55m）"))
    for x0, zc in ((7.0, 2.5), (15.0, 3.5)): [ROUND.append(("disc", x0 + 5 * f, zc + s * .40, .10)) for f in (.32, .68) for s in (-1, 1)]
    for p in shrine(M, (27, H2, 6.5), slot("shrine", (27, H2, 6.5), "常葉の社（床2.0×3.0m・屋根3.0×3.7m・棟の高さ2.7m、千木まで3.2m。西が正面）")): lamp(p, 1.0, 3.6, False)
    FIRES.append(("window", np.array([26.3, H2 + .9, 6.5]), .9, 3.0)); BOXES.append((25.7, H2, 4.7, 28.4, H2 + 2.9, 8.35))
    for p in gate(M, (22.98, H1 + .02, 7), 2.0, slot("gate", (22.98, H1 + .02, 7), "神門（柱の間2.0m・南北の幅2.9×奥行1.1×高さ2.6m。西が正面、下を人が通る。石段の下に立つ）")): lamp(p, .9, 3.4, False)
    BOXES.append((22.5, H1 + 1.55, 5.6, 23.55, H1 + 2.6, 8.4))
    drum(M, (3.52, 0, 8.32), slot("tide_drum", (3.52, 0, 8.32), "潮見の太鼓と櫓（幅1.2×奥行1.1×高さ2.55m。皮の面は南）")); STANDS[(3, 8)] = (.44, .86); BOXES.append((2.95, .6, 7.85, 4.1, 2.5, 8.7))
    kagura(M, (25.5, H2, 4.5), slot("kagura_stage", (25.5, H2, 4.5), "神楽の舞台（1.0×1.0m・床の高さ0.135m・四隅の青竹1.6m）"))
    for n, x, z, s in (("terrace_north", 22, 5, 1), ("terrace_south", 22, 10, 1), ("court_west", 24, 9, 2), ("court_east", 26, 9, 2)):
        o = np.array([x + .70, s * E + .02, z + .26]); lamp(stone_lantern(M, o, g=slot("lantern_" + n, o, "石灯籠（直径0.7×高さ1.32m・向きなし）")), .85, 3.2, False); STANDS[(x, z)] = (.42, .72)
    for n, z in (("north", 4), ("south", 12)): kura(M, 2, z, g=slot("storehouse_" + n, (2, 0, z), "白壁の蔵（1.9×1.9m・屋根2.4×2.4m・高さ2.2m。南が正面）")); BOXES.append((.95, 0, z - 1.1, 3.05, 2.0, z + 1.1))
    # boats
    boat(M, (4.62, .02, 5.42), 1.55, 62, 14, slot("boat_beach_west", (4.62, .02, 5.42), "浜に上げた小舟（長さ1.6m）"), cargo=False); STANDS[(4, 5)] = (.30, .82); boat(M, (20.66, .02, 6.40), 1.55, -64, -14, slot("boat_beach_east", (20.66, .02, 6.40), "浜に上げた小舟（長さ1.6m）"), cargo=True); STANDS[(20, 6)] = (.32, .80)
    lamp_ = boat(M, (7.5, 0, 14.5), 2.3, 90, 0, slot("boat_moored", (7.5, 0, 14.5), "係留した小舟（長さ2.3×幅0.8m・舳先は北。潮と一緒に上下する。原点は船底）", True), cargo=True, lamp=True); LAMPS.append((lamp_, .7)); FIRES.append(("lamp", lamp_, .7, 2.6))
    boat(M, (18.75, 0, 5.05), 2.0, 78, 0, slot("boat_sea", (18.75, 0, 5.05), "沖の小舟（長さ2.0m・舳先は北。綱で浜につながれ、潮と一緒に上下する。原点は船底）", True), cargo=True)
    for x, z in ((.62, .24), ): nets(M, (5.52, 0, 11.30), 6); STANDS[(5, 11)] = (.45, .80)
    for (x, z), s in (((6, 2), -1), ((6, 7), 1), ((6, 10), 1), ((20, 8), -1), ((20, 10), -1)):
        o = (x + (.26 if s > 0 else .74), float(bed(x + .5, z + .3)), z + .24); lamp(lantern_post(M, o, s), 1.15, 4.0); STANDS[(x, z)] = (.5, .74)
    # ropes with small lanterns at both ends of the crossing
    for x, za, zb in ((6.28, 7.24, 10.24), (20.72, 8.24, 10.24)):
        ya, yb = float(bed(x, za)) + 1.86, float(bed(x, zb)) + 1.86; n = int(round((zb - za) / .62)); t = np.linspace(0, 1, 15); f = lambda q: np.stack([np.full_like(q, x), ya + (yb - ya) * q - .26 * np.sin(np.pi * q), za + (zb - za) * q], -1); M.tube("cloth", f(t), .013, SUGI * .7, 4)
        for i in range(1, n): p = f(np.array(i / n)); q = chochin(M, p, .085, .20, g="world"); FIRES.append(("lamp", q, .42, 2.6))
        LAMPS.append((f(np.array(.5)) - [0, .2, 0], .8))
    # chests, pier, mooring post
    chest(M, (13.62, H1 + .05, 2.34), -8); STANDS[(13, 2)] = (.42, .80); chest(M, (27.62, H1 + .02, 13.34), 12); STANDS[(27, 13)] = (.40, .80)
    for i in range(9): M.box("wood", (5.72 + .155 * i, .005, 14.5), (.145, .06, .98), tone(OLD * 1.05, .12), bevel=.012, jit=.004, drop="D", mask=.3)
    for x in (5.75, 6.95):
        for z in (14.06, 14.94): h = .42 if x > 6 else .20; M.lathe("wood", (x, -1.3, z), [(0, .07), (1.3 + h, .062)], tone(OLD * .9, .08), 8, mask=1.0, cap=(False, True)); ROUND.append(("disc", x, z, .09))
    for z in (14.02, 14.98): M.beam("wood", (5.7, -.07, z), (7.0, -.07, z), .07, .09, SUGI * 1.3)
    c = np.array([20.62, 0, 4.30]); M.lathe("wood", c - UP * .2, [(0, .105), (.72, .095), (.76, .06)], tone(OLD * .85, .05), 9); STANDS[(20, 4)] = (.40, .80)
    M.tube("cloth", [c + [.12 * np.cos(u), .30 + .012 * u, .12 * np.sin(u)] for u in np.linspace(0, 18, 34)], .022, ROPE, 5); M.tube("cloth", [c + [.27 + .16 * np.cos(u), .03 + .004 * u, .30 + .16 * np.sin(u)] for u in np.linspace(0, 15, 30)], .024, ROPE * .95, 5)
    t = np.linspace(0, 1, 10); a, b = c + [-.08, .36, 0], np.array([18.95, -.30, 4.25]); M.tube("cloth", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * .16, UP), .018, ROPE, 4)
    # rocks that never sink
    for k, (x, z) in enumerate(((9, 7), (16, 8), (11, 11), (17, 11), (10, 13))):
        b = BAR if z == 8 else FLAT; c = np.array([x + .5, 0, z + .5]); M.rock((c[0], -.62, c[2]), (1.16, 1.75, 1.10), tone(SEASTONE * 1.12, .05), sub=2, rough=.30, mask=1.0, top=.03); ROUND.append(("disc", c[0], c[2], .52))
        for q in range(4): a = q * 1.6 + k; s = R.uniform(.24, .46); p = c + np.array([np.cos(a), 0, np.sin(a)]) * R.uniform(.50, .64); M.rock((p[0], b - .02, p[2]), (s, s * .8, s), tone(SEASTONE, .14), sub=1, mask=1.0); ROUND.append(("disc", p[0], p[2], s * .42))
    # stakes along the edge of the sandbar: they stay in sight when it is flooded
    for x, z in ((8.0, 8.0), (10.0, 11.0), (17.0, 11.0), (19.02, 8.0), (19.0, 11.0), (8.0, 11.0), (10.98, 8.0)): stake(M, (x, BAR - .05, z), .86); ROUND.append(("disc", x, z, .07))


def growth(M):
    """Pines, two cherry trees, grass on the wall tops, weed at the water line."""
    trees = [(0, 0), (1, 0), (5, 0), (20, 0), (0, 14), (1, 15), (21, 15), (20, 13), (12, 1), (14, 1), (23, 2), (24, 12), (26, 12)]
    for k, (x, z) in enumerate(trees):
        s = sym(x, z); assert s in "fe", (x, z, s); y = level(x, z) if s == "e" else float(bed(x + .5, z + .3)); south_ = z >= 12; h = 1.85 if south_ else 2.25; pine(M, (x + .66, y, z + .26), h * R.uniform(.92, 1.08), (R.uniform(-.3, .5), R.uniform(-.35, .1)), seed=k); STANDS[(x, z)] = (.38, .76); BOXES.append((x - .05, y + .8, z - .35, x + 1.3, y + 2.5, z + .85))
        for _ in range(9): grass(M, (x + .66 + R.normal(0, .42), y, z + .22 + R.normal(0, .24)), R.uniform(.18, .30), R.choice(["#7f8a4a", "#8f8f50", "#66793f"]))
    for k, (x, z, h) in enumerate(((27, 3, 2.6), (24, 10, 2.0))): sakura(M, (x + .62, H2 + .02, z + .34), h, seed=k * 3 + 1); STANDS[(x, z)] = (.36, .80); BOXES.append((x - .3, H2 + .9, z - .7, x + 1.6, H2 + 3.1, z + 1.2))
    for _ in range(46):                                                                   # tufts on beach and terraces, never in the middle of a tile
        x, z = R.uniform(0, 28), R.uniform(0, 16); s = sym(int(x), int(z))
        if s in "~utAdpbjsvSH" or (int(x) == 6 and s != "f"): continue
        x, z = int(x) + R.choice([.08, .92]) + R.uniform(-.06, .06), int(z) + R.uniform(0, 1); grass(M, (x, level(int(np.clip(x, 0, 27)), int(np.clip(z, 0, 15))) + .01, z), R.uniform(.16, .26), R.choice(["#7f8a4a", "#93955a", "#66793f"]))
    for x0, x1, z0, z1, y in ((22.05, 28, 13.95, 14.0, H1), (24.05, 28, 10.95, 11.0, H2), (22.0, 22.05, 1, 14, H1), (24.0, 24.05, 3, 11, H2), (12, 15, 4.95, 5.0, H1), (12, 12.05, 1, 5, H1)):
        for _ in range(int((x1 - x0 + z1 - z0) * 1.1)): grass(M, (R.uniform(x0, x1), y - R.uniform(.02, .7), R.uniform(z0, z1)), .20, R.choice(["#7f8a4a", "#5f7a45"]), n=6)
    for _ in range(60):                                                                    # pebbles and shells along the tide lines
        x, z = R.uniform(6.2, 20.6), R.uniform(5.8, 15); y = float(bed(x, z))
        if y < -.85: continue
        M.rock((x, y + .01, z), R.uniform(.05, .13, 3) * [1, .7, 1], tone(rgb(R.choice(["#d9cfbd", "#8d8478", "#b9a58c", "#6e6a62"])), .1), sub=0, g="detail", mask=.6)
    for _ in range(26):                                                                    # bladder wrack left on the flats
        x, z = R.uniform(7.2, 19.8), R.uniform(6, 15); y = float(bed(x, z))
        if not -.86 < y < -.5: continue
        for _ in range(4): a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]) * .035; p = np.array([x, y + .025, z]); M.add("leaf", [p - q, p + q, p + d * .24 + q * .5, p + d * .24 - q * .5], np.repeat([UP], 4, 0), [[0, 0], [.05, 0], [.05, .2], [0, .2]], [[0, 1, 2], [0, 2, 3]], rgb("#4d4a26") * R.uniform(.8, 1.2), .1, "detail")


# --- round the board ------------------------------------------------------------------------------------------------------------------
def house(M, x, z, w, d, h, axis="x", g="far", wall=None, seed=0):
    """A fisherman's house or a warehouse: cedar below, plaster above, one large roof, warm windows to the south and the west."""
    y = float(bed(x, z)) - .1; M.box("plaster", (x, y + h * .72, z), (w - .06, h * .56, d - .06), PLASTER * .96, bevel=.03, g=g); M.box("wood", (x, y + h * .24, z), (w, h * .5, d), SUGI * 1.15 if wall is None else wall, bevel=.03, g=g, drop="D")
    for f, L in ((south(x - w / 2, y, z + d / 2), w), (west(x - w / 2, y, z - d / 2), d)):
        n = max(2, int(L / .9))
        for i in range(n + 1): M.beam("wood", f(L * i / n, 0, .02), f(L * i / n, h, .02), .10, .08, SUGI * .95, up=f.out, g=g, step=2, caps=False)
        for i in range(n):
            if (i + seed) % 3 == 1: a, b = L * i / n + .16, L * (i + 1) / n - .16; M.plate("glow", f, [(a, h * .40), (b, h * .40), (b, h * .74), (a, h * .74)], .01, rgb("#ffcf8e"), d0=.02, mask=.55, g=g); M.beam("wood", f((a + b) / 2, h * .40, .04), f((a + b) / 2, h * .74, .04), .04, .03, SUGI, up=f.out, g=g, step=2, caps=False); M.beam("wood", f(a, h * .57, .04), f(b, h * .57, .04), .04, .03, SUGI, up=f.out, g=g, step=2, caps=False)
    o = .45; top = h + (d if axis == "x" else w) * .30; e = h - .08
    if axis == "x":
        for s in (1, -1): M.kawara((x - s * (w / 2 + o), y + e, z + s * (d / 2 + o)), (x + s * (w / 2 + o), y + e, z + s * (d / 2 + o)), (x + s * (w / 2 + o), y + top, z), (x - s * (w / 2 + o), y + top, z), KAWARA * .97, sag=.08, lift=.05, g=g, nu=8, nv=5, thick=.09, discs=s > 0)
        M.ridge((x - w / 2 - o, y + top - .03, z), (x + w / 2 + o, y + top - .03, z), KAWARA, .26, .22, g=g); M.plate("plaster", west(x - w / 2, y, z - d / 2), [(0, h - .04), (d, h - .04), (d / 2, top - .14)], .0, PLASTER * .95, g=g)
    else:
        for s in (1, -1): M.kawara((x - s * (w / 2 + o), y + e, z - s * (d / 2 + o)), (x - s * (w / 2 + o), y + e, z + s * (d / 2 + o)), (x, y + top, z + s * (d / 2 + o)), (x, y + top, z - s * (d / 2 + o)), KAWARA * .97, sag=.08, lift=.05, g=g, nu=8, nv=5, thick=.09, discs=s > 0)
        M.ridge((x, y + top - .03, z - d / 2 - o), (x, y + top - .03, z + d / 2 + o), KAWARA, .26, .22, g=g); M.plate("plaster", south(x - w / 2, y, z + d / 2), [(0, h - .04), (w, h - .04), (w / 2, top - .14)], .0, PLASTER * .95, g=g)


def islet(M, x, z, r, h, trees=2, seed=0):
    for k in range(5): a = k * 1.26 + seed; q = r * .45 * (k > 0); M.rock((x + np.cos(a) * q, -.9, z + np.sin(a) * q), (r * R.uniform(1.0, 1.5), 1.8 + h * R.uniform(1.0, 2.1) * (1.25 if k == 0 else .8), r * R.uniform(1.0, 1.4)), tone(SEASTONE * 1.1, .08), sub=2, rough=.36, g="far", mask=1.0); ROUND.append(("disc", x + np.cos(a) * q, z + np.sin(a) * q, r * .58))
    for k in range(trees): pine(M, (x + R.uniform(-.3, .3) * r, h * .72, z + R.uniform(-.3, .3) * r), R.uniform(1.9, 2.6), (R.uniform(-.6, .6), R.uniform(-.3, .3)), g="far", seed=seed * 7 + k)


def beyond(M):
    house(M, -3.6, -1.6, 4.2, 3.0, 1.9, "x", seed=1); house(M, -8.6, 1.8, 3.6, 3.2, 2.1, "z", seed=2); house(M, -4.6, -6.6, 4.6, 3.2, 2.2, "x", seed=0); house(M, -9.6, -4.4, 3.4, 3.6, 2.0, "z", seed=1); house(M, .4, -4.4, 2.6, 2.4, 1.7, "z", seed=1); house(M, -11, -10, 5, 3.4, 2.2, "x", seed=2); house(M, -13.5, 5.5, 4, 3.6, 2.0, "x", seed=0)
    k = 0
    for x, z in ((-1.2, 1.4), (-6.2, 1.6), (-6.8, -3.6), (2.6, -2.2), (-1.8, -8.6), (-12.5, -1.0), (-6.4, 5.4), (-3.0, 17.6), (-7.2, 13.8), (24.6, -1.6), (27.0, -2.6), (22.8, 17.4), (26.4, 16.4)): pine(M, (x, float(bed(x, z)), z), R.uniform(2.0, 2.8) * (.8 if z > 10 else 1), (R.uniform(-.4, .5), R.uniform(-.3, .2)), g="far", seed=40 + k); k += 1
    r = np.random.default_rng(12)                                                          # the cedar wood behind the shrine
    for x, z in [(29.4, 1.0), (29.8, 3.4), (30.4, 5.6), (29.9, 8.4), (30.8, 10.2), (29.6, 12.4), (31.4, 13.6), (30.6, -.4)] + [(r.uniform(31, 50), r.uniform(-5, 20)) for _ in range(58)]:
        y = float(hill(x, z))
        if y < .4: continue
        cedar(M, (x, y, z), r.uniform(3.4, 4.8) if x < 32 else r.uniform(4.6, 7.0), seed=k, col=CEDAR * r.uniform(.85, 1.2) * (1, r.uniform(.94, 1.10), 1)); k += 1
    tamagaki(M, (28.16, H2, 3.1), (28.16, H2, 11.0)); tamagaki(M, (28.16, H1, 11.4), (28.16, H1, 13.9)); tamagaki(M, (28.16, H1, 1.1), (28.16, H1, 2.7))
    for q in range(26):                                                                    # undergrowth: azaleas in clumps, ferns, mossy boulders
        x, z = r.uniform(28.9, 33.5), r.uniform(-1.5, 16.5); y = float(hill(x, z)); c = rgb("#566b3c") * r.uniform(.8, 1.15) * (r.uniform(.9, 1.15), 1, .9)
        if q % 3 == 0: M.rock((x, y + .02, z), (r.uniform(.5, 1.0), r.uniform(.4, .8), r.uniform(.5, .9)), tone(SEASTONE, .1), sub=2, rough=.36, g="far", mask=.9)
        else: [puff(M, (x + dx * .42, y + .14 + .05 * k_, z + dz * .42), np.array([.80, .52, .74]) * r.uniform(.8, 1.15), c * r.uniform(.92, 1.08), g="far", n=80, s=.058, under=.45) for k_, (dx, dz) in enumerate(((0, 0), (1, .5), (-.6, .9)))]
    for q in range(150): x, z = r.uniform(28.5, 34.5), r.uniform(-2, 17); grass(M, (x, float(hill(x, z)) - .02, z), r.uniform(.30, .52), R.choice(["#5b7a3e", "#6f8446", "#4c6a3a", "#8a8148"]), g="far", n=7)
    islet(M, 5.0, -13.5, 1.6, 1.1, 2, 1); islet(M, 13.6, -9.0, 1.1, .7, 1, 2); islet(M, 19.5, -17.5, 2.4, 1.8, 3, 3); islet(M, 30.5, -13, 2.0, 1.4, 2, 4); islet(M, 10.0, 24.0, 1.3, .5, 1, 5); islet(M, 17.0, -30, 4.5, 3.2, 4, 6)
    for x, z, s in ((9.6, -3.2, .6), (16.8, -4.6, .7), (11.6, 18.6, .7), (16.4, 20.6, .9), (5.0, 21.4, .8), (18.4, 17.6, .5), (8.4, 17.4, .45), (20.8, 22.6, 1.0)): M.rock((x, -.7, z), (s * 1.6, 1.4 + s * .7, s * 1.5), tone(SEASTONE, .1), sub=2, rough=.34, g="far", mask=1.0); ROUND.append(("disc", x, z, s * .68))
    for n in np.arange(4.5, 30, 1.7):                                                       # boulders where the wood meets the sea
        z = -n + r.uniform(-.5, .5); x = float(coast_e(z)) + r.uniform(-.7, .9); s = r.uniform(.45, 1.15); M.rock((x, -.35, z), (s * 1.7, 1.3 + s * .9, s * 1.6), tone(SEASTONE * 1.05, .1), sub=2, rough=.36, g="far", mask=1.0); ROUND.append(("disc", x, z, s * .66))
    for x, z, yaw, L in ((15.4, -13.0, 20, 2.6), (11.0, -20, -35, 2.8)): boat(M, (x, -.62, z), L, yaw, 0, "far", cargo=True)
    for x, z, y in ((-2.2, 8.4, 0), (-2.9, 8.7, 20), (-2.4, 9.2, -10)): barrel(M, (x, float(bed(x, z)), z), .20, .40, "far")
    boat(M, (-3.4, float(bed(-3.4, 11.4)), 11.4), 2.4, 24, 8, "far", cargo=False); nets(M, (-1.9, float(bed(-1.9, 13.0)), 12.6), 14, "far")
    for z in (1.6, 6.2, 10.4): p = lantern_post(M, (-1.3, float(bed(-1.3, z)), z), 1, g="far"); lamp(p, .9, 3.6, False)
    for i in range(7): x = -7 + 1.1 * i; M.lathe("wood", (x, -1.6, 19.6 + .3 * i), [(0, .07), (2.0, .06)], tone(OLD * .8, .1), 7, g="far", mask=1.0) if i % 2 == 0 else None


def dress(M):
    """What people and the sea leave on the beach. It stands against walls, at tile corners or beside the board, never in the way."""
    y = lambda x, z: float(bed(x, z))
    for x, z, r, h in ((.72, 5.22, .15, .34), (.40, 5.12, .13, .28), (3.20, 12.80, .15, .34), (3.22, 13.14, .13, .30), (22.22, 11.10, .15, .36)): barrel(M, (x, y(x, z) if x < 20 else H1 + .02, z), r, h)
    for x, z, s, q in ((3.24, 3.42, .34, 8), (3.20, 3.86, .30, -10), (.70, 12.92, .34, 5), (20.24, 13.80, .34, 12), (20.62, 13.88, .28, -20)): crate(M, (x, y(x, z), z), s, q)
    crate(M, (3.23, y(3.23, 3.55) + .27, 3.60), .28, 24); crate(M, (20.42, y(20.4, 13.8) + .25, 13.84), .26, -6)
    for x, z, L, q in ((6.62, 5.72, .95, 74), (6.70, 12.62, 1.0, 96), (20.42, 11.86, .9, 60), (4.30, 15.70, 1.1, 12), (1.2, 7.05, .7, 160)): driftwood(M, (x, y(x, z), z), L, q)
    for x, z, h, n in ((6.98, .42, .66, 26), (7.10, 1.02, .56, 18), (7.02, 12.40, .60, 20), (7.10, 13.10, .70, 26), (7.02, 15.40, .72, 28), (6.60, 16.10, .66, 24), (19.98, 13.10, .70, 26), (19.90, 14.05, .62, 22), (20.10, 15.10, .72, 26), (20.00, 1.00, .66, 24), (20.10, 1.80, .55, 16), (20.6, 16.4, .7, 26), (5.4, 17.4, .7, 24), (22.4, 18.2, .7, 26), (3.2, 19.0, .75, 26)): reeds(M, (x, max(y(x, z), -.9) - .03, z), h, n, .42)
    fence(M, (-.16, y(-.16, 1.9), 1.9), (-.16, y(-.16, 7.3), 7.3)); fence(M, (-.16, y(-.16, 10.9), 10.9), (-.16, y(-.16, 15.7), 15.7))
    fence(M, (22.3, y(22.3, 15.95), 16.1), (27.9, y(27.9, 15.95), 16.1))
    seaweed(M, (-3.6, y(-3.0, 14.8), 14.9), 0, "far", 4); seaweed(M, (-3.6, y(-3.0, 16.6), 16.7), 0, "far", 3)
    house(M, -5.6, 11.6, 3.6, 3.2, 1.9, "z", seed=1); house(M, -6.6, 16.4, 3.4, 3.0, 1.8, "x", seed=2)
    for x, z in ((-1.1, 4.6), (-1.5, 4.9), (-2.6, 10.0)): crate(M, (x, y(x, z), z), .40, x * 40, "far")
    for k in range(120):                                                                   # stones and shells on the dry beach, along tile lines
        x, z = R.uniform(-2, 28.4), R.uniform(-1, 17); a = R.random() < .5; x, z = (np.round(x) + R.normal(0, .07), z) if a else (x, np.round(z) + R.normal(0, .07)); q = y(x, z)
        if q < -.10 or (22 < x < 28.6 and 1 < z < 14): continue
        s = R.uniform(.05, .13); M.rock((x, q + s * .1, z), (s * 1.3, s * .8, s), tone(rgb(R.choice(["#8d8478", "#a3937c", "#6e6a62", "#c4b59c"])), .1), sub=0)
    for k in range(90):                                                                    # dune grass where nobody walks: along the fence, the walls and behind the board
        x, z = [(R.normal(-.25, .16), R.uniform(1.5, 15.8)), (R.uniform(21.2, 28.2), 14.12 + abs(R.normal(0, .10)) + (15.7 - 14.12) * (R.random() < .6)), (R.uniform(0, 6.4), -.2 - abs(R.normal(0, .5))), (R.uniform(20.6, 28), -.1 - abs(R.normal(0, .4)))][k % 4]
        if (22 <= x < 24 and z < 15.2): continue
        grass(M, (x, y(x, z), z), R.uniform(.20, .36), R.choice(["#7f8a4a", "#93955a", "#66793f"]), g="world")


def build(calm=False):
    M = Mason(calm); ground(M); walls(M); stairs(M); paving(M); furniture(M); growth(M); beyond(M); dress(M)
    return M
