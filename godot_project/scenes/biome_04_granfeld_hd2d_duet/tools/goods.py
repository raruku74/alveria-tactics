"""What stands about in the federation of the mountains: lanterns in iron cages, banners with the white ibex, stone for the masons, timber cut for
bridges, the marks that show the road when the snow lies high. All at the size it has beside a figure one metre tall. Small goods stay few."""
import numpy as np
from arch import *
from trees import *

GLASS = [rgb("#ffd79a"), rgb("#ffcf88"), rgb("#ffe0ac")]
ROPE = rgb("#b09a72")
AMBER, STEEL = GOLD, MOON
FIRES, LAMPS = [], []
JETS, POOLS, STREAMS = [], [], []             # shaders/jet and shaders/pool move them: [from, to, width], [middle, radius, corners, kind], [left bank, right bank]
# FIRES  position, energy, reach, size: baked into the lamp channel       LAMPS  position, strength, size: the glow one sees


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True): FIRES.append((np.asarray(p, float), e, reach, size)); LAMPS.append((np.asarray(p, float), e, size, "")) if halo else None
def lamps(ps, *a, **k): [lamp(p, *a, **k) for p in ps]


class Put:
    """with Put(M, c, yaw): everything inside is built round its own origin."""
    def __init__(self, M, c, yaw=0.0, s=1.0): self.M, self.R, self.t = M, ry(yaw) * s, np.asarray(c, float)
    def __enter__(self): self.was = self.M.at; self.M.at = (self.R, self.t) if self.was is None else (self.was[0] @ self.R, self.was[0] @ self.t + self.was[1]); return self
    def __exit__(self, *a): self.M.at = self.was


class Loose:
    """with Loose(M, "drum", pivot, axis, kind): what is built inside moves on its own. pivot and axis in the frame of the moment.
    kind: swing (turns from `start` to `turn` degrees while its gear is moved), wind (the same, many times round), rise (travels by `by` metres), roll
    (follows `path` = [[x, y, z], ...] from its pivot and tumbles by `turn` degrees), show / hide (seen only while its gear is moved / is not), dust (a
    cloud while the gear is moving). span = [a, b]: the part of the gear's way in which this piece moves."""
    def __init__(self, M, name, pivot=(0, 0, 0), axis=(0, 1, 0), kind="swing", **more):
        self.M, self.name = M, name; p, a = np.asarray(pivot, float), np.asarray(axis, float); T = lambda q: np.asarray(q, float) if M.at is None else M.at[0] @ np.asarray(q, float) + M.at[1]; V = lambda q: np.asarray(q, float) if M.at is None else M.at[0] @ np.asarray(q, float)
        if "path" in more: more["path"] = [[round(float(v), 3) for v in T(q)] for q in more["path"]]
        if "by" in more: more["by"] = [round(float(v), 4) for v in V(more["by"])]
        self.rec = dict(pivot=T(p), axis=V(a), kind=kind, **more)
    def __enter__(self): self.was = self.M.tag; self.M.tag = "@" + self.name + "."; MOVES[self.name] = self.rec; return self
    def __exit__(self, *a): self.M.tag = self.was


def here(M, p): p = np.asarray(p, float); return p if M.at is None else M.at[0] @ p + M.at[1]
def rope(M, a, b, sag=.05, r=.012, g=None, tint=None): t = np.linspace(0, 1, 9); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, ROPE if tint is None else tint, 5, g=g, shadow=False)
def chain(M, a, b, r=.013, link=.12):
    a, b = np.asarray(a, float), np.asarray(b, float); n = max(2, int(np.linalg.norm(b - a) / link)); d0 = unit(b - a); s0 = unit(np.cross(d0, [.3, .2, 1])); s1 = np.cross(d0, s0)
    for k in range(n): p, q = a + (b - a) * k / n, a + (b - a) * (k + 1) / n; d = (q - p) * .14; s = (s0 if k % 2 else s1) * r * 2.3; [M.tube("iron", [p - d, p + e * s + (q - p) * .25, p + e * s + (q - p) * .75, q + d], r, IRON * 1.2, 4, shadow=False) for e in (-1, 1)]


# --- the white ibex: the mark of the federation ----------------------------------------------------------------------------------------------------
def ibex(s=1.0):
    """The head of an ibex from the front, its two ribbed horns swept up and out: shapes [(points, tint)] round the middle, s = height in metres."""
    out = []; t = np.linspace(0, 1, 12)
    for sg in (-1, 1):
        mid = np.stack([sg * (.07 + .40 * np.sin(t * 2.05) ** 1.0), -.06 + .60 * t ** .82], 1); d = np.gradient(mid, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); nn_ = np.stack([-d[:, 1], d[:, 0]], 1); w = np.interp(t, [0, .25, 1], [.070, .066, .014]); out.append((np.concatenate([mid + nn_ * w[:, None], (mid - nn_ * w[:, None])[::-1]]), STEEL))
        out += [(np.array([mid[i] + nn_[i] * w[i] * 1.12 - d[i] * .013, mid[i] + nn_[i] * w[i] * 1.12 + d[i] * .013, mid[i] - nn_[i] * w[i] * 1.12 + d[i] * .013, mid[i] - nn_[i] * w[i] * 1.12 - d[i] * .013]), STEEL * .58) for i in (2, 4, 6, 8)]; out.append((np.array([(sg * .11, -.10), (sg * .30, -.05), (sg * .27, -.13), (sg * .13, -.18)]), STEEL * .86))
    face = np.array([(-.13, -.06), (.13, -.06), (.15, -.16), (.085, -.38), (.055, -.47), (-.055, -.47), (-.085, -.38), (-.15, -.16)]); out += [(face, STEEL), (np.array([(-.045, -.45), (.045, -.45), (0, -.62)]), STEEL * .80), *[(np.array([(sg * .055, -.17), (sg * .105, -.15), (sg * .095, -.20), (sg * .06, -.205)]), IRON * .5) for sg in (-1, 1)]]; return [(p * s, c) for p, c in out]


def banner(M, fr, s, y, w=.62, h=2.0, tint=GREEN, d=.10, sway=.6, emblem=True, rod=True):
    """鉄灰の旗: iron grey cloth with an amber hem, the white ibex on it, its foot cut into two tails."""
    n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); Y = Y + v[:, None] ** 6 * .34 * w * (1 - np.abs(u[None]) * 2); D = d + .022 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1); i = np.arange(n - 1)[:, None] * 5; j = np.arange(4)[None]; q = i + j; F = np.concatenate([np.stack([q, q + 1, q + 6], -1).reshape(-1, 3), np.stack([q, q + 6, q + 5], -1).reshape(-1, 3)]); m = lambda k: float(np.clip(k, 0, 1) ** 1.4 * sway * .7)
    M.sheet("fabric", P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), F))
    for sg in (-1, 1): X = np.stack([s + sg * w * .5 + 0 * v, s + sg * w * .42 + 0 * v], 1); B = fr(X, y - v[:, None] * h + v[:, None] ** 6 * .34 * w * (1 - np.abs(X - s) / w * 2), d + .026 * np.sin(v[:, None] * 5 + (X - s) / w * 3) + .012); M.sheet("fabric", B, AMBER, (v[:, None] ** 1.4 * np.ones(2)) * sway * .7, "cloth", flip=np.cross(B[0, 1] - B[0, 0], B[1, 0] - B[0, 0]) @ fr.out > 0, exact=True, shadow=False)
    if emblem: [M.plate("fabric", fr, P_ + [s, y - h * .44], .0, c, d + .040 + .003 * k, g="cloth", mask=m(.40), exact=True, shadow=False) for k, (P_, c) in enumerate(ibex(w * .84))]
    if rod: M.tube("wood", [fr(s - w * .62, y + .02, d), fr(s + w * .62, y + .02, d)], .020, OAK, 6); [M.lathe("iron", fr(s + e * w * .62, y + .02, d), [(-.02, .01), (0, .032), (.03, .01)], IRON * 1.2, 7, rot=fr.m @ rz(-90 * e), shadow=False) for e in (-1, 1)]


def pole_banner(M, c, h=3.0, w=.56, L=1.5, yaw=0.0, seed=0):
    """旗竿: a foot of granite, a straight pole with an iron point, the cloth on an arm."""
    with Put(M, c, yaw): M.box("trim", (0, .11, 0), (.40, .30, .40), tone(STONE, .05), bevel=.045); M.tube("wood", [(0, .1, 0), (0, h, 0)], [.036, .026], tone(OAK, .05), 7); M.lathe("iron", (0, h, 0), [(0, .036), (.05, .040), (.10, .018), (.30, .002)], IRON * 1.3, 7); M.tube("wood", [(-.05, h - .16, .03), (w + .10, h - .16, .03)], .018, tone(OAK, .05), 6); banner(M, south(w / 2 + .03, 0, 0), 0, h - .18, w, L, d=.05, rod=False)


# --- lamps ----------------------------------------------------------------------------------------------------------------------------------------------
def cage(M, p, s=.24, g=None, hue=0, chain_=.10, power=1.0):
    """鉄籠の行灯: a glass in a cage of iron with a roof like a hut, so that snow slides off. Hangs from p; returns the flame."""
    p = np.asarray(p, float); c = p - UP * (chain_ + s * .72); M.tube("iron", [p, c + UP * s * .70], .008, IRON, 4, g=g, shadow=False); M.box("glow", c, (s * .50, s * .74, s * .50), GLASS[hue % 3], bevel=.01, mask=power, g=g, shadow=False); [M.box("iron", c + np.array([x, 0, z]) * s * .29, (.018, s * .84, .018), IRON, bevel=0, g=g, shadow=False) for x in (-1, 1) for z in (-1, 1)]
    M.box("iron", c - UP * s * .42, (s * .72, s * .07, s * .72), IRON, bevel=.006, g=g, shadow=False); [M.box("iron", c + UP * s * y, (s * .62, .014, s * .62), IRON, bevel=0, g=g, shadow=False) for y in (-.02,)]; M.lathe("iron", c + UP * s * .38, np.array([(0, .62), (.05, .60), (.34, .10), (.40, .05)]) * s, IRON * .95, 4, g=g, phase=np.pi / 4, sharp=True, shadow=False); return here(M, c)


def sconce(M, fr, s, y, g=None, size=.25):
    """A lantern on an iron arm that grows out of the wall."""
    a = fr(s, y, .02); b = fr(s, y + .10, .34); M.tube("iron", [a, fr(s, y + .13, .16), b, fr(s, y + .05, .40)], .014, IRON, 5, g=g, shadow=False); M.tube("iron", [fr(s, y - .20, .02), fr(s, y - .02, .16), fr(s, y + .10, .26)], .010, IRON, 4, g=g, shadow=False); return cage(M, b, size, g, int(abs(s * 7)))


def lamp_stone(M, c, h=1.05, yaw=0, seed=0):
    """橋詰の石灯: a block of granite with a niche, a light behind an iron grate, a cap that sheds the snow."""
    with Put(M, c, yaw):
        w = .44; M.box("trim", (0, .06, 0), (w + .14, .24, w + .14), tone(STONE, .05), bevel=.04, jit=.005); M.box("stone", (0, .16 + (h - .56) / 2, 0), (w, h - .56, w), tone(STONE, .06), bevel=.03, jit=.005); y = h - .38
        M.box("iron", (0, y - .015, 0), (w - .02, .03, w - .02), IRON, bevel=0, shadow=False); M.box("glow", (0, y + .15, 0), (.20, .25, .20), GLASS[seed % 3], bevel=.02, mask=1.0, shadow=False); [M.box("trim", (x * (w / 2 - .05), y + .14, z * (w / 2 - .05)), (.10, .30, .10), tone(STONE, .05), bevel=.015) for x in (-1, 1) for z in (-1, 1)]
        M.lathe("trim", (0, y + .28, 0), [(0, w * .84), (.07, w * .82), (.24, w * .20), (.30, .06)], tone(PALE * .96, .04), 4, phase=np.pi / 4, sharp=True); return here(M, (0, y + .15, 0))


def waymark(M, c, h=2.35, yaw=0, seed=0):
    """雪上の道標: a post that stands higher than the snow, banded so that it is seen in fog, two boards that point the way, a cairn at its foot."""
    r = np.random.default_rng(seed + 40)
    with Put(M, c, yaw):
        M.box("wood", (0, h / 2, 0), (.13, h, .13), tone(OAK * .95, .05), bevel=.02, ga=1); [M.box("paint", (0, y, 0), (.142, .15, .142), k, bevel=.01, shadow=False) for y, k in ((h - .30, AMBER), (h - .62, IVORY * .92))]; M.lathe("trim", (0, h - .01, 0), [(0, .17), (.04, .16), (.16, .02)], tone(CLAY, .05), 4, phase=np.pi / 4, sharp=True)
        for y, a, l in ((h - .92, -14, .62), (h - 1.16, 166, .52)):
            with Put(M, (0, y, 0), a): M.plate("board", south(0, 0, .08), [(-.12, -.075), (l * .8, -.075), (l, 0), (l * .8, .075), (-.12, .075)], .035, tone(BOARD, .06), bevel=.006); M.box("iron", (0, 0, .12), (.03, .03, .02), IRON, bevel=0, shadow=False)
        for i in range(8): a = i * .785 + r.uniform(-.2, .2); M.rock((np.cos(a) * .24, .05 + .10 * (i % 2), np.sin(a) * .24), r.uniform(.20, .32, 3) * [1, .72, 1], tone(STONE, .12), sub=1, cuts=5, shadow=False)


def boulder(M, c, s=1.0, seed=0, g="world", tint=None, sub=None, flat_=.80, moss=.35):
    """岩: a block that the frost has split off, grey with paler breaks."""
    r = np.random.default_rng(seed + 12); c = np.asarray(c, float); M.rock(c + UP * s * .30 * flat_, (s * r.uniform(.95, 1.25), s * r.uniform(.85, 1.0) * flat_ * 1.1, s * r.uniform(.85, 1.10)), tone(rgb("#8d9096") if tint is None else tint, .08), sub=sub or (3 if s > .7 and g == "world" else 2), cuts=11, rough=.22, rot=ry(r.uniform(0, 360)), g=g)


def boulders(M, spots, seed=0, tint=None, g="world"): [boulder(M, (x, y - s * .12, z), s, seed * 31 + i, g, tint) for i, (x, y, z, s) in enumerate(spots)]


def ashlar_stack(M, c=(0, 0, 0), yaw=0, seed=0, rows=(3, 2)):
    """切り石の山: granite blocks squared by the masons, on bearers of timber, a rope still round one of them."""
    r = np.random.default_rng(seed + 21)
    with Put(M, c, yaw):
        [M.box("wood", (x, .05, 0), (.12, .10, .92), tone(OAK, .06), bevel=.012, ga=2, shadow=False) for x in (-.62, .0, .62)]
        for k, n in enumerate(rows):
            for i in range(n): x = (i - (n - 1) / 2) * .56; w = r.uniform(.48, .53); M.box("trim", (x + r.uniform(-.02, .02), .10 + .17 + k * .35, r.uniform(-.03, .03)), (w, .335, r.uniform(.72, .82)), tone(PALE if (i + k) % 3 else STONE, .05), ry(r.uniform(-2.5, 2.5)), bevel=.022, jit=.004)
            [M.box("wood", (x, .10 + .35 * (k + 1) - .005, 0), (.08, .02, .8), tone(OAK, .06), bevel=0, shadow=False) for x in (-.4, .4)] if k + 1 < len(rows) else None


def truss(M, c=(0, 0, 0), yaw=0, L=2.6, h=.82, seed=0):
    """仮橋の桁組み: one side of a field bridge, framed and bolted, lying ready on two low trestles."""
    with Put(M, c, yaw):
        for x in (-L * .34, L * .34): M.box("wood", (x, .22, 0), (.14, .14, .84), tone(OAK, .06), bevel=.015, ga=2); [M.beam("wood", (x - .02, .20, z), (x + q * .16, -.03, z + .06), .08, .08, tone(OAK, .06), step=9) for z in (-.32, .32) for q in (-1, 1)]
        for z in (-.22, .22):
            y = .30; M.beam("wood", (-L / 2, y + .06, z), (L / 2, y + .06, z), .12, .13, tone(OAK * 1.12, .05), step=1.3); M.beam("wood", (-L / 2 + .30, y + h - .12, z), (L / 2 - .30, y + h - .12, z), .12, .12, tone(OAK * 1.12, .05), step=1.3); n = 4
            for i in range(n): a, b = -L / 2 + .12 + (L - .24) * i / n, -L / 2 + .12 + (L - .24) * (i + 1) / n; m = (a + b) / 2; hi = lambda q: np.clip(q, -L / 2 + .32, L / 2 - .32); M.beam("wood", (a, y + .10, z), (hi(m), y + h - .16, z), .075, .075, tone(OAK, .06), step=9); M.beam("wood", (hi(m), y + h - .16, z), (b, y + .10, z), .075, .075, tone(OAK, .06), step=9); M.box("iron", (hi(m), y + h - .12, z), (.16, .15, .14), IRON, bevel=.008, shadow=False); M.box("iron", (b if i < n - 1 else b, y + .06, z), (.15, .16, .15), IRON, bevel=.008, shadow=False)
        [M.box("wood", (x, .30 + .06, 0), (.09, .08, .56), tone(OAK, .06), bevel=.01, ga=2, shadow=False) for x in np.linspace(-L / 2 + .15, L / 2 - .15, 5)]


def timber_pile(M, c=(0, 0, 0), yaw=0, L=2.4, seed=0, n=4):
    """角材の山: squared timber laid crosswise so that the wind dries it."""
    r = np.random.default_rng(seed + 6)
    with Put(M, c, yaw):
        for k in range(3):
            m = n if k % 2 == 0 else 3
            for i in range(m): (M.box("wood", (r.uniform(-.04, .04), .09 + .16 * k, (i - (m - 1) / 2) * .22), (L * r.uniform(.94, 1.0), .15, .16), tone((OAK, BOARD)[i % 2] * 1.05, .08), bevel=.012, ga=0) if k % 2 == 0 else M.box("wood", ((i - 1) * L * .36, .09 + .16 * k, 0), (.14, .15, .92), tone(OAK, .08), bevel=.012, ga=2))


def stone_sledge(M, c=(0, 0, 0), yaw=0, seed=0):
    """石曳きのソリ: how a block comes down from the quarry: two runners, a block, wedges and rope."""
    with Put(M, c, yaw):
        for z in (-.30, .30): t = np.linspace(0, 1, 8); M.bar("wood", np.stack([-.80 + 1.70 * t, .07 + .24 * np.clip(t - .78, 0, 1) / .22 * np.clip(t - .78, 0, 1) * 4, 0 * t + z], 1), .11, .12, tone(OAK, .05), bevel=.02)
        [M.box("wood", (x, .16, 0), (.12, .07, .78), tone(OAK * 1.1, .06), bevel=.01, ga=2, shadow=False) for x in (-.55, 0, .45)]; M.box("trim", (-.08, .42, 0), (.98, .44, .62), tone(PALE, .04), ry(3), bevel=.03, jit=.006); [M.tube("straw", [(x, .20, -.36), (x, .45, -.335), (x, .652, -.28), (x, .652, .28), (x, .45, .335), (x, .20, .36)], .016, ROPE, 5, shadow=False) for x in (-.36, .18)]; rope(M, (.88, .30, -.28), (1.45, .02, .05), .05, .015); rope(M, (.88, .30, .28), (1.45, .02, .05), .05, .015)


def bench(M, c, yaw=0, L=1.3, seed=0):
    """石の腰掛け: a slab of granite on two blocks."""
    with Put(M, c, yaw): M.box("trim", (0, .36, 0), (L, .11, .42), tone(PALE, .04), bevel=.03, jit=.006); [M.box("stone", (x, .15, 0), (.24, .32, .34), tone(STONE, .06), bevel=.03, jit=.006) for x in (-L * .34, L * .34)]


def hut_wood(M, c=(0, 0, 0), yaw=0, L=1.5, h=.72, seed=0, d=.36):
    """薪: split logs stacked against a wall."""
    r = np.random.default_rng(seed + 11)
    with Put(M, c, yaw):
        y = .08; k = 0
        while y < h:
            x = -L / 2 + (.06 if k % 2 else 0)
            while x < L / 2 - .05: w = r.uniform(.09, .14); M.lathe("bark", (x + w / 2, y, -d / 2), [(0, w * .52), (d, w * .52)], tone(BARK * 1.2, .12), 6, rot=rx(90), cap=(False, False), shadow=False, phase=r.uniform(0, 1)); M.lathe("wood", (x + w / 2, y, d / 2 - .004), [(0, w * .50), (.004, w * .49)], tone(BOARD * 1.12, .10), 6, rot=rx(90), cap=(False, True), shadow=False); x += w
            y += .105; k += 1
        M.solid(-L / 2, 0, -d / 2, L / 2, h, d / 2)


def rail(M, pts, h=.56, seed=0, posts=1.0, g=None):
    """手すり: squared posts, two poles let into them."""
    P = np.asarray(pts, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(2, int(round(d[-1] / posts)) + 1); s = np.linspace(0, d[-1], n); Q = np.stack([np.interp(s, d, P[:, i]) for i in range(3)], 1)
    for q in Q: M.box("wood", q + UP * h * .5, (.085, h + .10, .085), tone(OAK, .06), bevel=.012, ga=1, g=g)
    [M.tube("wood", Q + UP * h * k, w, tone(OLDWOOD, .06), 6, g=g, shadow=False) for k, w in ((.92, .030), (.48, .022))]
