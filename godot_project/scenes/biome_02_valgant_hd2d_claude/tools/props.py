"""Things that stand about: braziers, ballistae, the emperor, banners, lamps, crates, carts, dead trees, and the project's Tripo models."""
import os
from kit import *

ASSETS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../assets_raw/tripo_3d"))
MODELS = ["barrel_cart_01", "barrel_cluster_01", "battle_debris_shields_01", "crate_sack_stack_01", "mossy_boulder_01", "weapon_rack_01", "wooden_barricade_01", "wooden_hoist_01", "treasure_chest_01_hd", "frame_dead_branch_01", "stone_rubble_pillar_01", "frame_ruin_corner_01"]
BRASS = np.array([1.62, 1.34, .86])                        # tint on iron
RED, GOLD, HOT, AMBER = rgb("#8a1c26"), rgb("#c79a45"), rgb("#ff7a1e"), rgb("#ffae52")
CLOTH = 1 / .78; FIRES, FLAMES, SMOKES = [], [], []          # kind of light, place, energy, reach, size | place, width, height | place, size, strength
_glb = {}


def fire(p, e, reach, size=.08): FIRES.append((np.asarray(p, float), e, reach, size, 2))
def flame(p, w, h): FLAMES.append((np.asarray(p, float), w, h))
def at(K, c, yaw=0, s=1.0): K.at = (ry(yaw) * s, np.asarray(c, float))


def model(K, name, c, yaw=0, h=None, w=None, tint=1.0, g="props", sink=0.0):
    """One of the project's Tripo models: h or w = height or length of its longer side in metres."""
    i = [k for k, m in enumerate(MODELS) if m.startswith(name)][0]
    if i not in _glb: _glb[i] = glb(os.path.join(ASSETS, "prop_" + MODELS[i] + ".glb"))
    v, n, uv, f, _ = _glb[i]; lo, hi = v.min(0), v.max(0); s = h / (hi[1] - lo[1]) if h else w / max(hi[0] - lo[0], hi[2] - lo[2]); v = (v - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * s; m = ry(yaw); K.add(None, v @ m.T + np.asarray(c, float) - [0, sink, 0], n @ m.T, uv, f, tint, 0.0, g, True, i)


def brazier(K, c, h=1.0, g=None, s=1.0):
    """Iron basket on a tripod; the flame is a runtime effect."""
    c = np.asarray(c, float)
    for k in range(3):
        a = np.radians(k * 120 + 30); d = np.array([np.cos(a), 0, np.sin(a)]) * s
        K.beam("iron", c + d * .25, c + d * .09 + UP * h * .70, .035, .035, .9, g=g); K.beam("iron", c + d * .09 + UP * h * .68, c + d * .25 + UP * h * .97, .03, .03, .9, g=g)
    K.lathe("iron", c + UP * h * .32, [(0, .15 * s), (.03, .15 * s)], .9, 14, g=g, cap=(False, False)); K.lathe("iron", c + UP * h * .68, [(0, .05 * s), (.03, .14 * s), (.10, .20 * s), (.13, .215 * s)], .8, 16, g=g)
    for y, r in ((.18, .23), (.29, .255)): K.lathe("iron", c + UP * (h * .68 + y), [(0, r * s), (.03, r * s)], .95, 16, g=g, cap=(False, False))
    for k in range(12): a = k * np.pi / 6; d = np.array([np.cos(a), 0, np.sin(a)]) * s; K.beam("iron", c + d * .205 + UP * (h * .68 + .10), c + d * .27 + UP * (h * .68 + .36), .018, .018, .9, g=g)
    for k in range(12): a, q = R.uniform(0, 6.28), R.uniform(0, .15) * s; K.rock(c + np.array([q * np.cos(a), h * .68 + .14 + R.uniform(0, .07), q * np.sin(a)]), R.uniform(.07, .12, 3) * s, HOT * R.uniform(.5, 1), "glow", 0, g=g, mask=R.uniform(.15, .5))
    return c + UP * (h * .68 + .17)


def lamp(K, fr, s, y, g=None, d=0.0, power=.85):
    """Wrought-iron wall lamp."""
    K.beam("iron", fr(s, y, d), fr(s, y, d + .26), .03, .03, .9, g=g); K.beam("iron", fr(s, y - .16, d), fr(s, y - .01, d + .20), .02, .02, .9, g=g); K.box("iron", fr(s, y - .05, d + .012), (.09, .26, .024), .9, fr.m, .006, g=g); p = fr(s, y - .20, d + .25); lantern(K, p, g, power); fire(p + fr.out * .12, .40, 3.4, .04)


def lantern(K, p, g=None, power=.85, s=1.0):
    p = np.asarray(p, float); K.lathe("glow", p, [(-.065 * s, .035 * s), (.05 * s, .045 * s)], AMBER, 6, g=g, mask=power)
    for k in range(6): a = k * np.pi / 3; d = np.array([np.cos(a), 0, np.sin(a)]) * s; K.beam("iron", p + d * .042 - UP * .075 * s, p + d * .055 + UP * .06 * s, .010, .010, .8, g=g)
    K.lathe("iron", p + UP * .055 * s, [(0, .075 * s), (.02 * s, .068 * s), (.075 * s, .012 * s), (.12 * s, .010 * s)], .9, 6, g=g); K.lathe("iron", p - UP * .10 * s, [(0, .02 * s), (.025 * s, .06 * s), (.035 * s, .06 * s)], .9, 6, g=g)


def post(K, c, h=1.15, yaw=0, g=None):
    """Stone foot, iron mast, hanging lantern."""
    c = np.asarray(c, float); d = ry(yaw) @ np.array([1.0, 0, 0]); K.box("trim", c + UP * .07, (.24, .14, .24), .8, ry(yaw), .02, g=g); K.lathe("iron", c + UP * .14, [(0, .06), (.06, .035), (h - .2, .024)], .95, 8, g=g); t = c + UP * (h - .06); K.tube("iron", [t, t + d * .06 + UP * .06, t + d * .17 + UP * .07, t + d * .24 + UP * .01, t + d * .24 - UP * .05], .012, .95, 6, g=g); p = t + d * .24 - UP * .17; lantern(K, p, g); fire(p - UP * .02, .55, 4.2, .04)


def banner(K, fr, c, y, w, L, d=.06, tint=1.0, crest=True, g="cloth"):
    """Long flag; mask 0 at the rod to 1 at the hem lets the shader move it."""
    n, m = max(8, int(L / .14)), 9; t = np.linspace(0, 1, n + 1); u = np.linspace(-.5, .5, m); S, T = np.meshgrid(u, t); cut = np.where(T > .999, .5 * (.5 - np.abs(S)) * w, 0); wave = .022 * np.cos(S * 15) * (.3 + .7 * T); P = fr(c + S * w, y - T * L + cut, d + wave); col = RED * CLOTH * tint
    edge = np.abs(S) > .36; C = np.where(edge[..., None], GOLD * CLOTH * .8, col[None, None] * 1.0); C = C * (1 - .16 * T[..., None]); K.grid("cloth", P, np.stack([S * w, T * L], -1), C, T, g, double=True, flip=True)
    if crest: emblem(K, fr, c, y - L * .40, w * .30, d + .026, g, lambda q: (y - q) / L)
    K.beam("iron", fr(c - w * .60, y + .015, d), fr(c + w * .60, y + .015, d), .035, .035, .9)
    for s in (-1, 1): K.beam("iron", fr(c + s * w * .42, y + .015, -.02), fr(c + s * w * .42, y + .015, d), .025, .025, .9); K.rock(fr(c + s * w * .62, y + .015, d), (.06, .06, .06), BRASS, "iron", 1, .02)


def emblem(K, fr, c, y, k, d, g, mask):
    A = np.array([(-.95, .10), (.62, .10), (1.0, .28), (1.0, -.05), (.36, -.32), (.30, -.72), (.58, -1.0), (-.58, -1.0), (-.30, -.72), (-.36, -.32), (-.70, -.24)]) * k + [c, y]; K.plate("cloth", fr, A, 0, GOLD * CLOTH, d, mask=mask(A[:, 1]), g=g)
    for x, h in ((-.5, .8), (0, 1.25), (.5, .8)): F = np.array([(0, .28), (.24, .6), (.12, .8), (0, .3 + h), (-.12, .75), (-.24, .55)]) * k + [c + x * k, y]; K.plate("cloth", fr, F, 0, GOLD * CLOTH, d, mask=mask(F[:, 1]), g=g)


def crest(K, fr, c, y, s, g=None, d=0.0):
    """The emblem of the gate: a kite shield with an anvil under three tongues of fire."""
    S = np.array([(-.5, .52), (-.18, .60), (0, .54), (.18, .60), (.5, .52), (.50, .02), (.34, -.36), (0, -.66), (-.34, -.36), (-.50, .02)]) * s; o = np.array([c, y]); K.plate("iron", fr, S + o, .10, .9, d, g=g, bevel=.03); K.plate("iron", fr, S * .90 + o, .05, BRASS, d + .09, g=g, bevel=.02); K.plate("cloth", fr, S * .77 + o, .014, RED * CLOTH, d + .135, g=g)
    A = np.array([(-.30, .02), (.20, .02), (.33, .07), (.33, -.03), (.12, -.10), (.09, -.22), (.18, -.32), (-.18, -.32), (-.09, -.22), (-.12, -.10), (-.22, -.09)]) * s; K.plate("iron", fr, A + o, .06, BRASS, d + .145, g=g, bevel=.02)
    for x, h in ((-.17, .24), (0, .36), (.17, .24)): K.plate("iron", fr, np.array([(0, .08), (.07, .16), (.045, .24), (0, .08 + h), (-.03, .26), (-.07, .17)]) * s + o + [x * s, 0], .05, BRASS, d + .145, g=g, bevel=.015)


def ruler(K, c, s=1.0, g=None, yaw=0, tint=.95, crown=True):
    """Helmed ruler leaning on a sword, 1.9 m at s = 1, no face."""
    at(K, c, yaw, s); t = np.asarray(tint); L = lambda *a, **k: K.lathe("trim", *a, g=g, **k)
    L((0, 0, 0), [(0, .27), (.25, .225), (.62, .17), (.86, .19), (1.10, .235), (1.24, .20), (1.30, .09)], t, 24, lobes=9, deep=.16, squash=.72, fine=.12); L((0, .02, -.06), [(0, .34), (.5, .28), (1.0, .27), (1.22, .20)], t * .86, 22, lobes=11, deep=.14, squash=.55, fine=.2)
    for e in (-1, 1): K.rock((e * .24, 1.14, 0), (.21, .19, .25), t, "trim", 2, .06, g); K.tube("trim", [(e * .26, 1.10, .02), (e * .26, .92, .10), (e * .16, .83, .19), (e * .05, .80, .25)], [.075, .07, .06, .05], t, 10, 0, g); K.lathe("trim", (e * .25, 1.17, 0), [(0, .13), (.05, .10), (.08, .02)], t, 12, g=g, squash=1.1)
    L((0, 1.28, 0), [(0, .085), (.05, .115), (.20, .125), (.28, .10), (.34, .03)], t * 1.03, 18, fine=.1); K.plate("trim", Frame((0, 1.34, .10), (1, 0, 0)), [(-.10, .10), (.10, .10), (.02, 0), (.02, -.06), (-.02, -.06), (-.02, 0)], .035, t * .55, g=g)
    if crown:
        for k in range(7): a = (k - 3) * .36; K.beam("iron", (.115 * np.sin(a), 1.53, .11 * np.cos(a)), (.145 * np.sin(a), 1.68 + (.07 if k == 3 else 0), .12 * np.cos(a)), .04, .025, BRASS, up=(np.sin(a), 0, np.cos(a)), g=g)
    K.beam("iron", (0, .84, .27), (0, .02, .28), .085, .028, 1.5, up=(0, 0, 1), g=g); K.beam("iron", (-.17, .85, .27), (.17, .85, .27), .05, .045, BRASS, g=g); K.beam("iron", (0, .86, .27), (0, 1.0, .27), .04, .04, BRASS, g=g); K.at = None


def emperor(K, c, g=None, s=1.0):
    c = np.asarray(c, float)
    for y, w, h in ((.13 * s, 1.15 * s, .26 * s), (.40 * s, .92 * s, .28 * s), (.60 * s, 1.0 * s, .12 * s)): K.box("trim", c + UP * y, (w, h, w * .74), vary(.82, .03), bevel=.03 * s, g=g, cut=.3)
    ruler(K, c + UP * .66 * s, s * 1.12, g)


def ballista(K, c, g=None, s=.78):
    """Heavy ballista, aims south."""
    at(K, c, 0, s); B = lambda *a, **k: K.beam("timber", *a, g=g, **k); I = lambda *a, **k: K.beam("iron", *a, g=g, **k); w = .95
    for e in (-1, 1):
        B((e * .30, .06, -.42), (e * .30, .06, .40), .11, .12, w); B((e * .30, .1, .30), (e * .10, .62, .06), .09, .09, w); B((e * .30, .1, -.34), (e * .10, .55, -.02), .08, .08, w); K.lathe("timber", (e * .42, .19, .22), [(-.035, .19), (.035, .19)], .85, 20, rot=rz(90), g=g); K.lathe("iron", (e * .42, .19, .22), [(-.03, .197), (.03, .197)], 1.1, 20, rot=rz(90), g=g, cap=(False, False)); K.lathe("iron", (e * .42, .19, .22), [(-.05, .05), (.05, .05)], 1, 10, rot=rz(90), g=g)
        K.lathe("iron", (e * .25, .66, .44), [(0, .08), (.04, .08), (.05, .06), (.31, .06), (.32, .08), (.36, .08)], 1, 14, g=g); a = np.array([(e * .25, .84, .44), (e * .52, .85, .50), (e * .78, .86, .40), (e * .90, .86, .24)]); K.tube("timber", a, [.055, .055, .045, .03], 1.05, 8, 0, g); K.tube("iron", a[1:3], [.062, .056], 1, 8, 0, g); K.tube("cloth", [(e * .90, .86, .24), (0, .90, -.34)], .010, rgb("#b9ab8c"), 5, 0, g); I((e * .24, .56, -.52), (e * .24, .84, -.52), .03, .03, 1)
    B((-.40, .06, .22), (.40, .06, .22), .08, .08, w); K.box("iron", (0, .60, .02), (.26, .16, .26), 1, bevel=.03, g=g); B((0, .78, -.60), (0, .84, .62), .17, .15, 1); I((0, .865, -.45), (0, .925, .60), .06, .03, 1.2); K.box("timber", (0, .84, .42), (.62, .34, .14), .85, bevel=.02, g=g); B((0, .93, -.38), (0, .965, .74), .035, .035, 1.2); K.tube("iron", [(0, .965, .72), (0, .97, .80), (0, .975, .98)], [.03, .055, .004], 1.6, 6, 0, g); K.lathe("iron", (0, .70, -.52), [(-.24, .045), (.24, .045)], 1.1, 12, rot=rz(90), g=g); K.at = None


def crate(K, c, s=.42, yaw=0, h=None):
    h = h or s; at(K, c, yaw); t = vary(.95, .12); K.box("timber", (0, h / 2, 0), (s * .94, h * .96, s * .94), t * .85, bevel=.006, ga=0)
    for a in (-1, 1):
        for b in (-1, 1): K.box("timber", (a * s * .47, h / 2, b * s * .47), (.055, h, .055), t, bevel=.008, ga=1); K.box("iron", (a * s * .47, h * .06, b * s * .47), (.066, .07, .066), 1, bevel=.006); K.box("iron", (a * s * .47, h * .94, b * s * .47), (.066, .07, .066), 1, bevel=.006)
        for y in (.05, .95): K.box("timber", (0, h * y, a * s * .475), (s * .9, .05, .03), t, bevel=.006, ga=0); K.box("timber", (a * s * .475, h * y, 0), (.03, .05, s * .9), t, bevel=.006, ga=2)
    K.beam("timber", (-s * .42, h * .1, s * .478), (s * .42, h * .9, s * .478), .05, .02, t, up=(0, 0, 1)); K.at = None


def ingots(K, c, n=(3, 3), yaw=0, hot=0.0):
    at(K, c, yaw)
    for lv in range(n[1]):
        for i in range(n[0] - (lv % 2)):
            p = np.array([(i - (n[0] - 1 - (lv % 2)) / 2) * .13, .04 + lv * .075, 0]); q = ry(90) if lv % 2 else np.eye(3); K.box("iron", q @ p if lv % 2 else p, (.105, .07, .36), vary(1.25, .1), q, .02)
    K.at = None


def cart(K, c, yaw=0, load="slag", tilt=0):
    """Iron-bound ore cart on rails."""
    K.at = (ry(yaw) @ rz(tilt) * .72, np.asarray(c, float)); a = np.array([(-.40, .22), (.40, .22), (.50, .66), (-.50, .66)])
    for z, s in ((-.27, -1), (.27, 1)): K.plate("plate", Frame((0, 0, z), (s, 0, 0)), a * [s, 1], .035, 1)
    for s in (-1, 1): K.beam("plate", (s * .42, .24, 0), (s * .52, .66, 0), .56, .035, 1, up=(s, 0, 0))
    for z in (-.29, .29): K.beam("iron", (-.53, .67, z), (.53, .67, z), .05, .06, 1.2)
    for x in (-.53, .53): K.beam("iron", (x, .67, -.31), (x, .67, .31), .05, .06, 1.2)
    K.box("timber", (0, .19, 0), (.9, .07, .40), .7)
    for x in (-.27, .27):
        for z in (-.24, .24): K.lathe("iron", (x, .12, z), [(-.03, .14), (-.02, .14), (-.02, .12), (.03, .12)], 1, 18, rot=rx(90))
    for _ in range(26): K.rock((R.uniform(-.42, .42), .64 + R.uniform(-.02, .10), R.uniform(-.22, .22)), R.uniform(.12, .22, 3), rgb("#a0705c") / .42 if load == "ore" else 1, "rock" if load == "ore" else "slag", 0)
    K.at = None


def heap(K, c, r=.6, h=.35, n=40, mat="slag", tint=1.0):
    c = np.asarray(c, float); K.lathe(mat, c, [(0, r), (h * .45, r * .72), (h * .8, r * .38), (h, .04)], tint, 20, cap=(False, False), lobes=5, deep=.16, phase=R.uniform(0, 6), fine=.2)
    for _ in range(n): q = np.sqrt(R.random()) * r * 1.15; a = R.uniform(0, 6.28); K.rock(c + [q * np.cos(a), max(0, h * (1 - q / r)) + .01, q * np.sin(a)], R.uniform(.05, .14, 3), tint, mat, 0)


def tree(K, c, h=3.0, g=None):
    """Dead tree of the ash plain."""
    def limb(p, d, L, r, k):
        n = 7; pts = [np.asarray(p, float)]; q = np.asarray(d, float)
        for i in range(n): q = unit(q + R.normal(0, .19, 3) + UP * .05); pts.append(pts[-1] + q * L / n)
        K.tube("timber", pts, np.linspace(r, r * .42, n + 1), vary(np.array([.86, .90, .98]), .08), [9, 7, 5, 4][k], 0, g)
        if k < 3:
            for i in range([4, 3, 3][k]): j = R.integers(2, n + 1); limb(pts[j], unit(q + R.normal(0, .8, 3) + UP * .1), L * .55, r * .45, k + 1)
    limb(c, unit(UP + R.normal(0, .12, 3)), h * .62, h * .045, 0)


def tuft(K, c, s=.22, tint=(.62, .55, .34), n=9, g="grass"):
    """Dry grass; mask = how far the wind moves a blade."""
    c = np.asarray(c, float); V, N, U, T, F, M = [], [], [], [], [], []
    for i in range(n):
        a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]) * s * .045; L = s * R.uniform(.6, 1.25); o = c + d * s * .25 * R.random(); k = len(V); hue = R.uniform(.8, 1.25)
        for t, w in ((0, 1.2), (.55, 1.0), (1, .1)): p = o + d * L * .5 * t ** 1.6 + UP * L * (t - .18 * t * t); V += [p - q * w, p + q * w]; N += [unit(UP + d * .35)] * 2; U += [[0, L * t], [.05, L * t]]; T += [np.clip(np.array(tint) * CLOTH * (.40 + .75 * t) * hue, 0, 1.9)] * 2; M += [t * .3] * 2
        F += [[k, k + 1, k + 3], [k, k + 3, k + 2], [k + 2, k + 3, k + 5]]
    K.add("cloth", V, N, U, F, np.array(T), np.array(M), g); K.add("cloth", V, np.array(N) * [-1, 1, -1], U, np.array(F)[:, ::-1], np.array(T), np.array(M), g)


def spear(K, a, b): a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); K.tube("timber", [a, b], .013, 1.1, 6); K.tube("iron", [b - d * .02, b + d * .05, b + d * .18], [.014, .032, .003], 1.6, 6)


def wheel(K, c, r, g, rot=None, spokes=8, teeth=0):
    rot = np.eye(3) if rot is None else rot; c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, 41); q = lambda v: c + np.asarray(v, float) @ rot.T; K.tube("iron", q(np.stack([r * np.cos(a), r * np.sin(a), 0 * a], 1)), r * .075, 1.1, 10, 0, g); K.lathe("iron", c, [(-.09, r * .2), (.09, r * .2), (.12, r * .1)], 1.2, 16, rot=rot @ rx(90), g=g)
    for k in range(spokes): b = 2 * k * np.pi / spokes; K.beam("iron", c, q((np.cos(b) * r, np.sin(b) * r, 0)), r * .10, r * .06, 1.1, up=rot @ np.array([0, 0, 1.0]), g=g)
    for k in range(teeth): b = 2 * k * np.pi / teeth; K.box("iron", q((np.cos(b) * r * 1.1, np.sin(b) * r * 1.1, 0)), (r * .12, r * .10, r * .12), 1.1, rot @ rz(np.degrees(b)), .01, g=g)
