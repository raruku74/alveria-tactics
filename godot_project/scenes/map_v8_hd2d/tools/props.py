"""Things that stand about: lamps, banners, crates, grass, and the Tripo models of assets/props (read only). From biome_02_valgant_hd2d_claude."""
import os
from kit import *

ASSETS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/props"))
MODELS = []                                                  # filled by model() in the order of use
BRASS = np.array([1.62, 1.34, .86])                        # tint on iron
RED, GOLD, HOT, AMBER = rgb("#8a1c26"), rgb("#c79a45"), rgb("#ff7a1e"), rgb("#ffae52")
CLOTH = 1 / .78; FIRES, FLAMES, SMOKES = [], [], []          # kind of light, place, energy, reach, size | place, width, height | place, size, strength
_glb = {}


def fire(p, e, reach, size=.08): FIRES.append((np.asarray(p, float), e, reach, size, 2))
def flame(p, w, h): FLAMES.append((np.asarray(p, float), w, h))
def at(K, c, yaw=0, s=1.0): K.at = (ry(yaw) * s, np.asarray(c, float))


def model(K, name, c, yaw=0, h=None, w=None, tint=1.0, g="props", sink=0.0, size=None):
    """One of the project's Tripo models: h or w = height or length of its longer side in metres, size = all three."""
    if name not in MODELS: MODELS.append(name); _glb[name] = glb(os.path.join(ASSETS, "prop_" + name + "_01.glb"))
    i = MODELS.index(name); v, n, uv, f, _ = _glb[name]; lo, hi = v.min(0), v.max(0); s = np.asarray(size, float) / (hi - lo) if size is not None else np.ones(3) * (h / (hi[1] - lo[1]) if h else w / max(hi[0] - lo[0], hi[2] - lo[2]))
    v = (v - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * s; n = unit(n / s); m = ry(yaw); K.add(None, v @ m.T + np.asarray(c, float) - [0, sink, 0], n @ m.T, uv, f, tint, 0.0, g, True, i)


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


def banner(K, fr, c, y, w, L, d=.06, tint=1.0, g="cloth"):
    """Long flag; mask 0 at the rod to 1 at the hem lets the shader move it."""
    n, m = max(8, int(L / .14)), 9; t = np.linspace(0, 1, n + 1); u = np.linspace(-.5, .5, m); S, T = np.meshgrid(u, t); cut = np.where(T > .999, .5 * (.5 - np.abs(S)) * w, 0); wave = .022 * np.cos(S * 15) * (.3 + .7 * T); P = fr(c + S * w, y - T * L + cut, d + wave); col = RED * CLOTH * tint
    edge = np.abs(S) > .36; C = np.where(edge[..., None], GOLD * CLOTH * .8, col[None, None] * 1.0); C = C * (1 - .16 * T[..., None]); K.grid("cloth", P, np.stack([S * w, T * L], -1), C, T, g, double=True, flip=True)
    K.beam("iron", fr(c - w * .60, y + .015, d), fr(c + w * .60, y + .015, d), .035, .035, .9)
    for s in (-1, 1): K.beam("iron", fr(c + s * w * .42, y + .015, -.02), fr(c + s * w * .42, y + .015, d), .025, .025, .9); K.rock(fr(c + s * w * .62, y + .015, d), (.06, .06, .06), BRASS, "iron", 1, .02)


def crate(K, c, s=.42, yaw=0, h=None):
    h = h or s; at(K, c, yaw); t = vary(.95, .12); K.box("timber", (0, h / 2, 0), (s * .94, h * .96, s * .94), t * .95, bevel=.006, ga=0, cut=.09)
    for a in (-1, 1):
        for b in (-1, 1): K.box("timber", (a * s * .47, h / 2, b * s * .47), (.055, h, .055), t, bevel=.008, ga=1); K.box("iron", (a * s * .47, h * .06, b * s * .47), (.066, .07, .066), 1, bevel=.006); K.box("iron", (a * s * .47, h * .94, b * s * .47), (.066, .07, .066), 1, bevel=.006)
        for y in (.05, .95): K.box("timber", (0, h * y, a * s * .475), (s * .9, .05, .03), t, bevel=.006, ga=0); K.box("timber", (a * s * .475, h * y, 0), (.03, .05, s * .9), t, bevel=.006, ga=2)
    K.beam("timber", (-s * .42, h * .1, s * .478), (s * .42, h * .9, s * .478), .05, .02, t, up=(0, 0, 1)); K.at = None


def tuft(K, c, s=.22, tint=(.62, .55, .34), n=9, g="grass"):
    """Dry grass; mask = how far the wind moves a blade."""
    c = np.asarray(c, float); V, N, U, T, F, M = [], [], [], [], [], []
    for i in range(n):
        a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]) * s * .045; L = s * R.uniform(.6, 1.25); o = c + d * s * .25 * R.random(); k = len(V); hue = R.uniform(.8, 1.25)
        for t, w in ((0, 1.2), (.55, 1.0), (1, .1)): p = o + d * L * .5 * t ** 1.6 + UP * L * (t - .18 * t * t); V += [p - q * w, p + q * w]; N += [unit(UP + d * .35)] * 2; U += [[0, L * t], [.05, L * t]]; T += [np.clip(np.array(tint) * CLOTH * (.40 + .75 * t) * hue, 0, 1.9)] * 2; M += [t * .3] * 2
        F += [[k, k + 1, k + 3], [k, k + 3, k + 2], [k + 2, k + 3, k + 5]]
    K.add("cloth", V, N, U, F, np.array(T), np.array(M), g); K.add("cloth", V, np.array(N) * [-1, 1, -1], U, np.array(F)[:, ::-1], np.array(T), np.array(M), g)


def spear(K, a, b): a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); K.tube("timber", [a, b], .013, 1.1, 6); K.tube("iron", [b - d * .02, b + d * .05, b + d * .18], [.014, .032, .003], 1.6, 6)
