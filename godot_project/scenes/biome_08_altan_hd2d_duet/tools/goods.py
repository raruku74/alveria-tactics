"""What stands about in a camp of the steppe: flags that turn with the wind, standards of white horsehair, fires and the kettle over them, racks, the
carts that carry a camp, stones piled up by travellers. All at the size it has beside a figure one metre tall. Small goods stay few."""
import numpy as np
from kit import *
from trees import *

# colours of the federation of the steppe: sky blue, white, gold, red brown; no tribe is given one of its own
SKYBLUE, WHITE, GOLD, RUSSET = rgb("#4f8fc4"), rgb("#f2ede0"), rgb("#d6a23c"), rgb("#9a4a32")
FELT, DUSTY, OAK, OLDWOOD, BOARD = rgb("#ece6d8"), rgb("#cfc5b0"), rgb("#7a5a3e"), rgb("#8d7f6c"), rgb("#9c8266")
IRON, BRASS, ROPE, HAIR, LEATHER = rgb("#4b4c50"), rgb("#b08f4e"), rgb("#a98f68"), rgb("#4a3a2f"), rgb("#855a3a")
STONE, WARMSTONE = rgb("#a39a8c"), rgb("#b0a389")
FIRES, LAMPS, FLAMES, SMOKES, FLAGS = [], [], [], [], []
# FIRES  position, energy, reach, size: baked into the lamp channel       LAMPS  position, strength, size: the glow one sees       FLAMES, SMOKES  foot, size
# FLAGS  where the cloth is tied, length, height, colour, design on the sheet (-1 none), phase, how deep the end is cut in, hem: one MultiMesh, shaders/flag


def here(M, p): p = np.asarray(p, float); return p if M.at is None else M.at[0] @ p + M.at[1]
def lamp(p, e=1.0, reach=4.2, size=.07, halo=True): FIRES.append((np.asarray(p, float), e, reach, size)); LAMPS.append((np.asarray(p, float), e, size, "")) if halo else None


class Put:
    """with Put(M, c, yaw): everything inside is built round its own origin."""
    def __init__(self, M, c, yaw=0.0, s=1.0): self.M, self.R, self.t = M, ry(yaw) * s, np.asarray(c, float)
    def __enter__(self): self.was = self.M.at; self.M.at = (self.R, self.t) if self.was is None else (self.was[0] @ self.R, self.was[0] @ self.t + self.was[1]); return self
    def __exit__(self, *a): self.M.at = self.was


class Loose:
    """with Loose(M, "gate", pivot, axis, kind): what is built inside moves on its own. pivot and axis in the frame of the moment.
    kind: swing (turns from `start` to `turn` degrees while its gear is moved), show / hide (seen only while its gear is moved / is not).
    span = [a, b]: the part of the gear's way in which this piece moves."""
    def __init__(self, M, name, pivot=(0, 0, 0), axis=(0, 1, 0), kind="swing", **more): self.M, self.name = M, name; a = np.asarray(axis, float); self.rec = dict(pivot=here(M, pivot), axis=a if M.at is None else M.at[0] @ a, kind=kind, **more)
    def __enter__(self): self.was = self.M.tag; self.M.tag = "@" + self.name + "."; MOVES[self.name] = self.rec; return self
    def __exit__(self, *a): self.M.tag = self.was


def rope(M, a, b, sag=.05, r=.012, g=None, tint=None, n=9): t = np.linspace(0, 1, n); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, ROPE if tint is None else tint, 5, g=g, shadow=False)
def pole(M, c, h, r=.030, tint=None, g=None, top=None): M.tube("wood", [np.asarray(c, float) - UP * .1, np.asarray(c, float) + UP * h * .5, np.asarray(c, float) + UP * h], [r * 1.15, r, r * .72], tone(OAK if tint is None else tint, .06), 7, g=g)


# --- flags ----------------------------------------------------------------------------------------------------------------------------------------
def cloth(M, p, L, h, tint, design=-1, phase=0.0, tails=0.0, hem=True): FLAGS.append([here(M, p), L, h, np.asarray(tint, float), design, phase, tails, hem])


def flag(M, c, h=3.6, L=1.45, w=.86, tint=SKYBLUE, design=0, tails=.0, hair=True, seed=0):
    """部族旗: a pole with a gilt point, the cloth on one side of it, a tuft of white horsehair below the point. It flies where the wind blows."""
    c = np.asarray(c, float)
    with Put(M, c, 0):
        pole(M, (0, 0, 0), h, .034); M.lathe("gold", (0, h, 0), [(0, .034), (.04, .052), (.09, .030), (.13, .046), (.34, .002)], BRASS, 7); [M.rock((np.cos(a) * .17, .05, np.sin(a) * .17), (.20, .17, .18), tone(STONE, .1), sub=1, cuts=4, shadow=False) for a in np.arange(5) * 1.257 + seed]
        if hair: hairs(M, (0, h - .06, 0), .30, .085, WHITE)
        cloth(M, (0, h - .22, 0), L, w, tint, design, seed * .37 % 1, tails)


def hairs(M, p, L=.4, r=.10, tint=WHITE, g=None):
    """A bundle of horsehair that hangs down from a ring of brass."""
    p = np.asarray(p, float); M.lathe("gold", p - UP * .03, [(0, r * .75), (.03, r * .8), (.06, r * .4)], BRASS, 8, g=g, shadow=False); t = np.linspace(0, 1, 5); M.tube("hair", p - np.outer(t * L, UP), np.interp(t, [0, .25, .75, 1], [r * .75, r * 1.05, r * .95, r * .30]), tone(tint, .04), 8, g=g, wob=.25)


def standard(M, c, h=2.6, tint=WHITE, seed=0):
    """白馬の毛旗: a ring of horsehair on a staff, the mark of a camp that means peace."""
    with Put(M, c, seed * 37): pole(M, (0, 0, 0), h, .030); M.lathe("gold", (0, h, 0), [(0, .03), (.05, .07), (.08, .03), (.14, .05), (.20, .02), (.48, .002)], BRASS, 7); M.lathe("wood", (0, h - .10, 0), [(0, .17), (.05, .17)], tone(OAK, .05), 10, sharp=True); [M.tube("hair", [(np.cos(a) * .14, h - .08, np.sin(a) * .14), (np.cos(a) * .17, h - .34, np.sin(a) * .17), (np.cos(a) * .14, h - .74 - .05 * (k % 2), np.sin(a) * .14)], [.050, .062, .012], tone(tint, .05), 6, shadow=False) for k, a in enumerate(np.arange(8) * .785)]


def streamers(M, a, b, n=11, seed=0, tints=None):
    """五色の吹き流し: a rope with small cloths that all fly with the wind."""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(.06, .94, n); sag = .10 * np.linalg.norm(b - a); rope(M, a, b, sag, .010, tint=ROPE * .8, n=13); tints = tints or [SKYBLUE, WHITE, RUSSET, GOLD * 1.05, rgb("#6f9a5a")]
    for i, q in enumerate(t): cloth(M, a + (b - a) * q - UP * (np.sin(np.pi * q) * sag + .01), .36, .22, tints[i % len(tints)], -1, (i * .31 + seed * .17) % 1, 0, False)


# --- fires ------------------------------------------------------------------------------------------------------------------------------------------
def campfire(M, c, s=.55, seed=0, stones=True, e=2.2, reach=6.5):
    """焚き火: a ring of stones, split logs, the flame."""
    r = np.random.default_rng(seed + 50); p = here(M, c)
    with Put(M, c, seed * 50):
        M.lathe("soil", (0, -.02, 0), [(0, s * .62), (.035, s * .50), (.04, .01)], rgb("#4a4038"), 12, cap=(False, False), shadow=False); M.lathe("glow", (0, .02, 0), [(0, s * .30), (.03, s * .22), (.045, .01)], rgb("#ff8a3a"), 9, mask=1.0, cap=(False, False), shadow=False)
        if stones: [M.rock((np.cos(a) * s * .55, .05, np.sin(a) * s * .55), r.uniform(.15, .21, 3) * [1, .8, 1], tone(STONE * .85, .12), sub=1, cuts=5, shadow=False) for a in np.arange(9) * .698 + r.uniform(-.08, .08, 9)]
        for k in range(5): a = k * 1.257 + .3; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("bark", [d * s * .46 + UP * .05, d * .03 + UP * (.20 + .03 * (k % 2))], [.042, .034], tone(rgb("#5a463a"), .1), 6, shadow=False)
    FLAMES.append((p + UP * .06, s)); lamp(p + UP * .40, e, reach, .16); SMOKES.append((p + UP * (s * .9), s * 1.5))


def hearth(M, c, yaw=0, seed=0):
    """焚き火と大鍋: three poles, a chain, the kettle for the whole camp; logs to sit on and bowls set out."""
    with Put(M, c, yaw):
        campfire(M, (0, 0, 0), .62, seed, e=3.0, reach=8.0); T = np.array([0, 1.52, 0])
        for a in (.4, 2.5, 4.6): d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("wood", [d * .66, T + d * -.10], [.034, .024], tone(OAK, .06), 6)
        M.lathe("straw", T - UP * .10, [(0, .05), (.10, .05)], ROPE, 7, shadow=False); M.tube("iron", [T - UP * .08, T - UP * .62], .010, IRON, 4, shadow=False)
        M.lathe("iron", (0, .46, 0), [(0, .08), (.05, .22), (.16, .30), (.28, .31), (.33, .28), (.34, .32), (.37, .32)], IRON * .9, 14, cap=(True, False)); M.lathe("plaster", (0, .78, 0), [(0, .27), (.01, .01)], rgb("#e5dcc4"), 12, cap=(False, False), shadow=False); [M.tube("iron", [(sx * .30, .78, 0), (sx * .20, .98, 0), (0, 1.0, 0)], .010, IRON, 4, shadow=False) for sx in (-1, 1)]
        for x, z, a, l in ((-.02, .86, 4, .95), (.98, .10, 84, .80), (-.94, .12, 96, .8)): d = np.array([np.cos(np.radians(a)), 0, -np.sin(np.radians(a))]) * l / 2; c_ = np.array([x, .12, z]); M.tube("bark", [c_ - d, c_ + d], .125, tone(rgb("#8a7460"), .06), 9); [M.lathe("wood", c_ + d * s_, [(0, .118), (.006, .115)], tone(BOARD * 1.1, .05), 9, rot=rz(-90 * s_) if abs(d[0]) > abs(d[2]) else rx(90 * np.sign(d[2]) * s_), cap=(False, True), shadow=False) for s_ in (-1, 1)]
        [M.lathe("wood", (x, .245, z), [(0, .035), (.03, .065), (.055, .070)], tone(BOARD, .08), 8, shadow=False) for x, z in ((-.25, .86), (.02, .88), (.25, .84))]


def hide_frame(M, c, yaw=0, seed=0):
    """皮張り枠: a hide drawn tight in a frame of poles to dry."""
    with Put(M, c, yaw):
        for x in (-.46, .46): M.tube("wood", [(x, -.05, .10), (x * .96, 1.30, -.10)], .030, tone(OAK, .06), 6)
        for y in (.22, 1.16): M.tube("wood", [(-.56, y, .10 - .15 * y), (.56, y, .10 - .15 * y)], .024, tone(OAK, .06), 6, shadow=False)
        a = np.linspace(0, 2 * np.pi, 19)[:-1]; r_ = .36 * (1 + .16 * np.cos(4 * a + .6)); fr = Frame((0, .68, .012), (1, 0, 0)); M.plate("fabric", fr, np.stack([np.cos(a) * r_ * .95, np.sin(a) * r_ * 1.1], 1), .012, tone(rgb("#b98d64"), .05), back=True, exact=True); [M.tube("straw", [fr(np.cos(q) * .36, np.sin(q) * .42, .01), fr(np.cos(q) * .46, np.sin(q) * .48, 0)], .006, ROPE, 4, shadow=False) for q in np.arange(12) * .5236]


def meat_rack(M, c, yaw=0, L=1.5, seed=0):
    """干し肉の竿: strips of meat in the wind, high enough for the dogs."""
    r = np.random.default_rng(seed)
    with Put(M, c, yaw):
        for x in (-L / 2, L / 2): [M.tube("wood", [(x, -.05, s * .24), (x, 1.38, -s * .05)], .026, tone(OAK, .06), 6) for s in (-1, 1)]
        M.tube("wood", [(-L / 2 - .14, 1.30, 0), (L / 2 + .14, 1.30, 0)], .024, tone(OLDWOOD, .05), 6)
        for x in np.arange(-L / 2 + .14, L / 2 - .08, .125): l = r.uniform(.34, .58); M.box("fabric", (x, 1.28 - l / 2, 0), (.055, l, .035), tone(rgb("#7e3b2c"), .14), ry(r.uniform(-30, 30)), bevel=.01, shadow=False)


# --- carts ------------------------------------------------------------------------------------------------------------------------------------------
def wheel(M, c, R_=.52, w=.07, n=10, yaw=0):
    """A wheel in the plane of x and y."""
    c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, n * 2 + 1); f = Frame(c, (1, 0, 0)); [M.plate("wood", f, np.concatenate([np.stack([np.cos(b), np.sin(b)], 1) * R_, np.stack([np.cos(b), np.sin(b)], 1)[::-1] * (R_ - .085)]), w, tone(OAK, .08), -w / 2, back=True, shadow=False) for b in (np.linspace(a[2 * k] + .012, a[2 * k + 2] - .012, 4) for k in range(n))]; [M.box("wood", c, ((R_ - .05) * 2, .045, .045), tone(OLDWOOD, .05), rz(k * 180 / (n // 2) + 9), bevel=.006, shadow=False) for k in range(n // 2)]; M.lathe("wood", c - [0, 0, .11], [(0, .06), (.05, .095), (.17, .095), (.22, .06)], tone(OAK, .05), 10, rot=rx(90)); V = np.concatenate([np.stack([np.cos(a[:-1]) * R_, np.sin(a[:-1]) * R_, 0 * a[:-1]], 1), [[0, 0, 0]]]) + c; M.cast(V, [[i, (i + 1) % (2 * n), 2 * n] for i in range(2 * n)], hides=False)


def steppe_cart(M, c, yaw=0, seed=0, load=True):
    """草原の大車輪の車: two wheels as high as a man, so that it rolls through rivers; the shafts rest on the grass."""
    with Put(M, c, yaw):
        R_ = .64; [wheel(M, (-.15, R_, s * .58), R_, .075, 12) for s in (-1, 1)]; M.tube("wood", [(-.15, R_, -.70), (-.15, R_, .70)], .045, tone(OAK, .05), 7); tilt = .20
        for s in (-.34, .34): M.bar("wood", [(-.95, R_ + .24, s), (.50, R_ + .05, s), (2.0, .08, s * .9)], .085, .09, tone(OAK, .05), bevel=.015)
        for x in np.linspace(-.88, .48, 8): y = R_ + .245 - .135 * (x + .95); M.box("wood", (x, y + .06, 0), (.16, .035, .92), tone(BOARD, .09), rz(-7.4), bevel=.006, ga=2, shadow=False)
        for s in (-1, 1): [M.box("wood", (x, R_ + .44 - .135 * (x + .95), s * .44), (.05, .40, .05), tone(OAK, .06), bevel=.008, ga=1, shadow=False) for x in (-.85, -.2, .44)]; M.beam("wood", (-.92, R_ + .63, s * .44), (.50, R_ + .44, s * .44), .05, .06, tone(OAK, .06), step=9)
        if load:                                                                # felt rolled up, tied down under a hide
            [M.lathe("felt", (-.80 + .03 * k, R_ + .40 + .24 * (k == 2), (-.20, .20, .0)[k]), [(0, .15), (.03, .165), (1.12, .165), (1.15, .15)], tone(FELT, .05), 11, rot=rz(-97)) for k in range(3)]; [M.tube("straw", [(x, R_ + .30 - .13 * (x + .9), -.43), (x, R_ + .86 - .13 * (x + .9), -.1), (x, R_ + .86 - .13 * (x + .9), .1), (x, R_ + .30 - .13 * (x + .9), .43)], .012, ROPE, 5, shadow=False) for x in (-.55, .15)]
        M.cast(_S * [.75, .22, .44] + [-.2, R_ + .42, 0], _CUBE, hides=False)


# --- stones -------------------------------------------------------------------------------------------------------------------------------------------
def boulder(M, c, s=1.0, seed=0, g="world", tint=None, sub=None, flat_=.74):
    """乾いた岩: a block of warm grey rock, worn by wind and sand."""
    r = np.random.default_rng(seed + 12); c = np.asarray(c, float); M.rock(c + UP * s * .28 * flat_, (s * r.uniform(1.0, 1.35), s * r.uniform(.85, 1.0) * flat_ * 1.1, s * r.uniform(.85, 1.12)), tone(rgb("#a2988a") if tint is None else tint, .08), sub=sub or (3 if s > .95 and g == "world" else 2), cuts=9, rough=.26, rot=ry(r.uniform(0, 360)), g=g)


def boulders(M, spots, seed=0, tint=None, g="world"): [boulder(M, (x, y - s * .12, z), s, seed * 31 + i, g, tint) for i, (x, y, z, s) in enumerate(spots)]


def cairn(M, c, h=1.5, seed=0, scarf=True):
    """オボー風の石積み: stones that every traveller adds to, a pole with a blue scarf in the middle."""
    r = np.random.default_rng(seed + 5); c = np.asarray(c, float); n = int(9 * h / 1.5)
    with Put(M, c, 0):
        for k in range(n):
            y = h * .62 * k / n; R_ = (.62 - .52 * k / n) * h / 1.5; m = max(3, int(R_ * 2 * np.pi / .24)); [M.rock((np.cos(a) * R_, y + .07, np.sin(a) * R_), r.uniform(.22, .36, 3) * [1, .62, 1] * min(h / 1.5, 1.2), tone((STONE, WARMSTONE)[j % 2], .12), sub=1, cuts=5, shadow=False) for j, a in enumerate(np.arange(m) * 2 * np.pi / m + r.uniform(0, 1))]
        V, F = cone((0, 0, 0), [(0, .68 * h / 1.5), (h * .62, .14)], 9); M.cast(V, F, hides=False); M.add("rock", V * [.9, .97, .9], unit(V * [1, .3, 1] + [0, .2, 0]), V[:, [0, 1]], F, STONE * .55, shadow=False); pole(M, (0, h * .5, 0), h * .72, .026)
        if scarf:
            cloth(M, (0, h * 1.16, 0), .85, .17, SKYBLUE * 1.08, -1, .4, 0, False)


def sit_stone(M, c, s=.4, seed=0): boulder(M, c, s, seed + 70, flat_=.62)


# --- fences -----------------------------------------------------------------------------------------------------------------------------------------
def rail_fence(M, a, b, h=.78, seed=0, ends=(True, True), step=1.0, g=None, rails=3, ground=None):
    """馬囲いの柵: posts of crooked wood and long poles lashed to them."""
    r = np.random.default_rng(seed + 9); a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(1, int(round(L / step))); d = (b - a) / L; s = np.cross(d, UP); gy = ground or (lambda x, z: a[1])
    P = [a + d * L * i / n for i in range(n + 1)]; P = [np.array([p[0], gy(p[0], p[2]), p[2]]) for p in P]
    for i, p in enumerate(P):
        if i == 0 and not ends[0] or i == n and not ends[1]: continue
        q = r.uniform(-.03, .03, 2); M.tube("bark", [p - UP * .12, p + UP * h * .5 + s * q[0], p + UP * (h + .12) + s * q[1]], [.052, .046, .040], tone(rgb("#8c7a66"), .09), 7, g=g); M.lathe("wood", p + UP * (h + .12) + s * q[1], [(0, .039), (.012, .034)], tone(BOARD * 1.1, .06), 7, g=g, cap=(False, True), shadow=False)
    for k in range(rails):
        y = h * (.28 + .34 * k) if rails == 3 else h * (.45 + .45 * k)
        for i in range(0, n, 2): p, q = P[i], P[min(i + 2, n)]; o = s * (.055 if (i // 2 + k) % 2 else -.055); e = r.uniform(-.03, .03, 2); M.tube("bark", [p - d * .12 + UP * (y + e[0]) + o, (p + q) / 2 + UP * (y - .012) + o, q + d * .12 + UP * (y + e[1]) + o], [.034, .032, .027], tone(rgb("#9a8a74"), .08), 6, g=g, shadow=False)
        [M.tube("straw", [P[i] + UP * (y - .03) + s * .085, P[i] + UP * (y + .03) + s * .085], .012, ROPE, 4, g=g, shadow=False) for i in range(n + 1)] if g is None else None
    A, B = P[0], P[-1]; M.cast(np.array([A + UP * h * .2, B + UP * h * .2, B + UP * h * 1.0, A + UP * h * 1.0]) * 1.0, [[0, 1, 2], [0, 2, 3]], hides=False) if False else [M.cast(np.array([A + UP * y, B + UP * y, B + UP * (y + .06), A + UP * (y + .06)]), [[0, 1, 2], [0, 2, 3]], hides=False) for y in (h * .28, h * .62, h * .94)]


def gate(M, p, q, name, gear="herd", start=0.0, turn=78.0, span=(0, .10), h=.78):
    """木戸の竿: two posts with horsehair, a long pole that swings up."""
    p, q = np.asarray(p, float), np.asarray(q, float); d = unit(q - p); L = np.linalg.norm(q - p); ax = np.cross(d, UP)
    for c in (p, q): M.tube("bark", [c - UP * .12, c + UP * 1.18], [.066, .052], tone(rgb("#85705a"), .06), 8); hairs(M, c + UP * 1.16, .26, .070, WHITE); M.lathe("gold", c + UP * 1.17, [(0, .05), (.03, .06), (.09, .01)], BRASS, 7, shadow=False)
    with Loose(M, name, p + UP * h * .86 + d * .02, ax, "swing", start=float(start), turn=float(turn), gear=gear, span=list(span)): M.tube("bark", [p + UP * h * .86 - d * .30, p + UP * h * .86 + d * L * .5, q + UP * h * .84 + d * .12], [.046, .038, .030], tone(rgb("#a3927b"), .05), 7); M.tube("fabric", [p + UP * h * .86 + d * L * .46, p + UP * h * .86 + d * L * .54], .050, SKYBLUE, 7, shadow=False); M.tube("fabric", [p + UP * h * .86 + d * L * .56, p + UP * h * .86 + d * L * .60], .048, WHITE, 7, shadow=False)


def hitch_rail(M, a, b, h=.86, seed=0, ropes=True):
    """馬繋ぎ場の横木: two forked posts, one worn pole, tethers of plaited hair."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); n = max(2, int(np.linalg.norm(b - a) / 1.6) + 1)
    for t in np.linspace(.03, .97, n): c = a + (b - a) * t; M.tube("bark", [c - UP * .1, c + UP * (h - .03)], [.060, .048], tone(OAK, .07), 7); [M.tube("bark", [c + UP * (h - .08), c + UP * (h + .12) + np.cross(d, UP) * s * .07], [.034, .020], tone(OAK, .07), 5, shadow=False) for s in (-1, 1)]
    M.tube("bark", [a + UP * h - d * .15, (a + b) / 2 + UP * (h - .015), b + UP * h + d * .15], [.044, .046, .036], tone(rgb("#a3927b"), .05), 8)
    if ropes: [M.tube("straw", [a + (b - a) * t + UP * (h + .04), a + (b - a) * t + UP * (h - .22) + np.cross(d, UP) * .05, a + (b - a) * t + UP * (h - .42) + np.cross(d, UP) * .03], .013, ROPE * .8, 5, shadow=False) for t in np.linspace(.15, .85, 5)]


from kit import _S, _CUBE
