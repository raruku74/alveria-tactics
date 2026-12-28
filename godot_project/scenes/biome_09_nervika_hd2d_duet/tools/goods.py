"""What people carry about in Nervika: lanterns, torches, sledges, firewood, barrels, blocks of ice, an upturned boat. All at the size it
has beside a figure one metre tall, set in uneven groups, and all of it has been out in the snow overnight."""
import numpy as np
from arch import *
from trees import *

GLASS = [rgb("#ffbe5c"), rgb("#ffa040"), rgb("#ffd27a")]
BARKED, SPLIT = rgb("#6d5547"), rgb("#d9b988")


class Put:
    """with Put(M, c, yaw): everything inside is built round its own origin."""
    def __init__(self, M, c, yaw=0.0, s=1.0): self.M, self.R, self.t = M, ry(yaw) * s, np.asarray(c, float)
    def __enter__(self): self.was = self.M.at; self.M.at = (self.R, self.t) if self.was is None else (self.was[0] @ self.R, self.was[0] @ self.t + self.was[1]); return self
    def __exit__(self, *a): self.M.at = self.was


def here(M, p): p = np.asarray(p, float); return p if M.at is None else M.at[0] @ p + M.at[1]
def fire(M, p, s=1.0): FLAMES.append((here(M, p), s))
def smoke(M, p, s=1.0): SMOKES.append((here(M, p), s))


# --- light ----------------------------------------------------------------------------------------------------------------------------------
def lantern(M, p, s=.30, g=None, hue=0, chain=.12, power=1.0, cap=True):
    """An iron lantern with four panes under a steep little roof, hanging from p. Returns the flame."""
    p = np.asarray(p, float); c = p - UP * (chain + s * .62); M.tube("iron", [p, c + UP * s * .60], .008, IRON, 4, g=g, shadow=False); k4 = dict(seg=4, g=g, sharp=True, phase=np.pi / 4 + .5)
    M.lathe("iron", c, np.array([(.34, .42), (.38, .44), (.62, .14), (.70, .12), (.74, .05)]) * s, IRON, **k4, shadow=False); M.lathe("glow", c, np.array([(-.40, .28), (.0, .31), (.34, .30)]) * s, GLASS[hue % 3], 4, mask=power, g=g, phase=np.pi / 4 + .5, cap=(False, False), shadow=False); M.lathe("iron", c, np.array([(-.52, .20), (-.46, .36), (-.40, .38), (-.36, .34)]) * s, IRON, **k4, shadow=False)
    for k in range(4): a = k * np.pi / 2 + np.pi / 4 + .5; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .30 * s - UP * .42 * s, c + d * .34 * s + UP * .38 * s], .024 * s, IRON * 1.15, 3, g=g, shadow=False)
    M.lathe("iron", c, np.array([(-.03, .335), (.02, .335)]) * s, IRON, 4, g=g, phase=np.pi / 4 + .5, cap=(False, False), shadow=False)
    if cap: M.heap(c + UP * s * .42, s * .40, s * .34, int(p[0] * 7 + p[2] * 3) % 50, n=4, seg=8, g="snow")
    return here(M, c)


def lantern_post(M, c, h=2.05, yaw=0.0, g=None, two=False, drift=True):
    """A squared post on a granite foot, a braced arm and an amber lantern. Returns its flames."""
    out = []; r = int(abs(c[0] * 13 + c[2] * 7)) % 90
    with Put(M, c, yaw):
        M.box("trim", (0, .09, 0), (.36, .22, .36), tone(GRANITE, .05), bevel=.03, jit=.012, g=g); M.beam("wood", (0, .12, 0), (0, h, 0), .125, .125, tone(TIMBER, .06), up=(0, 0, 1), g=g); M.lathe("iron", (0, .30, 0), [(0, .098), (.05, .098)], IRON, 4, phase=np.pi / 4, g=g, shadow=False)
        for sg in ((1, -1) if two else (1,)): M.beam("wood", (-.10 * sg, h - .16, 0), (.56 * sg, h - .16, 0), .075, .085, tone(TIMBER, .06), g=g); M.beam("wood", (.03 * sg, h - .52, 0), (.34 * sg, h - .20, 0), .055, .055, tone(TIMBER, .06), g=g, step=9); M.pillow((.10 * min(sg, 0) * 5.6 + .08 * max(sg, 0), h - .118, -.045), (.56 * max(sg, 0) - .08 * (sg < 0), h - .118, -.045), (.10 * min(sg, 0) * 5.6 + .08 * max(sg, 0), h - .118, .045), .065, r, nu=6, nv=2, lump=.5); out.append(lantern(M, (.47 * sg, h - .20, 0), .30, g, r, .06))
        M.box("wood", (0, h + .02, 0), (.20, .05, .20), tone(TIMBER, .05), bevel=.012, g=g); M.heap((0, h + .04, 0), .135, .15, r, n=5, seg=9)
        if drift: M.heap((.05, -.04, -.04), .42, .24, r + 1, squash=.8, yaw=30)
    return out


def marker(M, c, h=1.75, lean=(.05, .02), lit=True, seed=0):
    """One of the poles that mark the winter road over the ice: a birch stem, a wisp of straw, a red rag, a small lantern."""
    c = np.asarray(c, float); top = c + [lean[0] * h, h, lean[1] * h]; M.tube("birch", [c - UP * .1, (c + top) / 2 + [.015, 0, .01], top], [.036, .031, .024], rgb("#e6e4e0"), 7); d = unit(top - c); out = []
    M.lathe("thatch", c + d * (h * .80), [(0, .10), (.05, .115), (.14, .055), (.19, .045), (.28, .085), (.34, .03)], tone(rgb("#c9a860"), .06), 8, shadow=False); M.lathe("fabric", c + d * (h * .80 + .145), [(0, .058), (.045, .058)], OCHRE, 8, cap=(False, False), shadow=False); M.heap(c + d * (h * .80 + .31), .075, .09, seed, n=4, seg=8); M.heap(c - UP * .03, .25, .17, seed + 2, squash=.85)
    if lit: M.tube("iron", [c + d * h * .70, c + d * h * .73 + RIGHT * .15, c + d * h * .70 + RIGHT * .21], .010, IRON, 4, shadow=False); out.append(lantern(M, c + d * h * .70 + RIGHT * .21, .21, None, seed, .03))
    return out


def sconce(M, fr, s, y, g=None, size=.27):
    """A lantern on a bracket at a wall."""
    M.box("iron", fr(s, y, .02), (.09, .24, .04), IRON, fr.m, bevel=.01, g=g, shadow=False); M.tube("iron", [fr(s, y + .02, .03), fr(s, y + .15, .16), fr(s, y + .14, .30), fr(s, y + .07, .34)], .013, IRON, 5, g=g, shadow=False); return lantern(M, fr(s, y + .07, .34), size, g, int(s * 3), .02)


def torch(M, c, h=1.55, seed=0, snow=True):
    """松明: a tarred pole with an iron cage and an open flame."""
    c = np.asarray(c, float); M.lathe("log", c - UP * .05, [(0, .045), (h, .034)], TAR, 7); M.lathe("iron", c, [(h - .10, .045), (h - .04, .07), (h + .06, .10), (h + .16, .125)], IRON, 7, cap=(True, False), sharp=True); M.lathe("wood", c + UP * (h + .02), [(0, .07), (.13, .085)], TAR * .5, 7, shadow=False)
    for k in range(6): a = k * np.pi / 3; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .10 + UP * (h + .06), c + d * .135 + UP * (h + .23)], .010, IRON, 3, shadow=False)
    M.heap(c - UP * .04, .27, .17, seed) if snow else None; fire(M, c + UP * (h + .13), .62); return [here(M, c + UP * (h + .32))]


def brazier(M, c, s=1.0, seed=0):
    """かがり火: an iron basket on three legs, birch logs, embers."""
    c = np.asarray(c, float); r = np.random.default_rng(seed + 2); y = .46 * s
    for k in range(3): a = k * 2.094 + .4; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .40 * s, c + d * .24 * s + UP * y * .8, c + d * .30 * s + UP * (y + .10)], .024 * s, IRON, 5)
    M.lathe("iron", c, np.array([(.30, .12), (.33, .22), (.44, .31), (.56, .36), (.60, .37)]) * s, IRON, 12, cap=(True, False)); M.lathe("iron", c, np.array([(.56, .375), (.61, .385), (.61, .345)]) * s, IRON * 1.2, 12, cap=(False, False), shadow=False)
    for k in range(9): a = k * np.pi * 2 / 9; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .35 * s + UP * .58 * s, c + d * .39 * s + UP * .74 * s], .013 * s, IRON, 4, shadow=False)
    M.lathe("glow", c, np.array([(.46, .30), (.52, .22), (.54, .02)]) * s, rgb("#ff7a22"), 9, mask=.85, cap=(False, False), shadow=False)
    for k in range(7): a = r.uniform(0, 6.28); q = np.array([np.cos(a), .32, np.sin(a)]); p = c + UP * .52 * s + r.normal(0, .05, 3) * [1, .3, 1]; M.beam("birch" if k % 2 else "log", p - q * .20 * s, p + q * .24 * s, .075 * s, .07 * s, rgb("#c9c0b8") if k % 2 else TAR * .55, step=9)
    fire(M, c + UP * .56 * s, 1.25 * s); return [here(M, c + UP * .86 * s)]


def hearth(M, c, yaw=0.0, seed=0):
    """暖炉: a field oven of granite with an open mouth, a chimney and a kettle, for people who load sledges all day."""
    out = []
    with Put(M, c, yaw):
        f = south(-.62, 0, .38); w = west(-.62, 0, -.38); A = Arch(.62, .32, .30, .66, .20); wall(M, f, 0, 1.24, 0, 1.02, course=.17, brick=.26, holes=[A], seed=seed, spread=.12, bulge=.05); wall(M, w, 0, .76, 0, 1.02, course=.17, brick=.26, seed=seed + 1, spread=.12, bulge=.05); ring(M, f, A, .11, step=.17, base=PALE); M.solid(-.62, 0, -.38, .62, 1.02, .16)
        M.plate("stone", f, [(.30, 0), (.94, 0), (.94, .70), (.30, .70)], 0, rgb("#2c2320"), d0=-.30, shadow=False); M.box("stone", (0, .02, .28), (.62, .06, .22), rgb("#33302f"), bevel=.01, shadow=False); M.box("trim", (0, 1.06, 0), (1.36, .10, .90), tone(PALE, .04), bevel=.02, jit=.006)
        b = [(-.24, .0, .10), (.24, .0, .10)]
        for k in range(6): a = k * 1.05; M.beam("birch" if k % 2 else "log", (np.cos(a) * -.19, .08 + .03 * (k % 3), .20 + np.sin(a) * .07), (np.cos(a) * .19, .10 + .05 * (k % 2), .20 - np.sin(a) * .07), .06, .06, rgb("#b8aaa0") if k % 2 else TAR * .5, step=9)
        M.lathe("glow", (0, .05, .20), [(0, .22), (.07, .14), (.09, .02)], rgb("#ff7a22"), 9, mask=.9, cap=(False, False), shadow=False); fire(M, (0, .08, .22), .72); out.append(here(M, (0, .34, .34))); f2 = south(-.23, 1.10, .20)
        for fr, L in ((south(-.23, 1.10, .16), .46), (west(-.23, 1.10, -.30), .46)): wall(M, fr, 0, L, 0, .92, course=.155, brick=.22, seed=seed + 4, spread=.12, bulge=.04)
        M.solid(-.23, 1.0, -.30, .23, 2.02, .16); M.box("trim", (0, 2.06, -.07), (.60, .09, .60), tone(PALE, .04), bevel=.02); M.box("stone", (0, 2.10, -.07), (.30, .02, .30), rgb("#1c1a1c"), bevel=0, shadow=False); smoke(M, (0, 2.12, -.07), .8)
        M.pillow((-.68, 1.11, -.45), (-.25, 1.11, -.45), (-.68, 1.11, .44), .13, seed + 3, nu=6, nv=8); M.pillow((.27, 1.11, -.45), (.68, 1.11, -.45), (.27, 1.11, .44), .11, seed + 4, nu=6, nv=8); M.spikes((-.64, 1.02, .45), (-.30, 1.02, .45), 6, .05, .20, .018, seed); M.spikes((.36, 1.02, .45), (.66, 1.02, .45), 5, .05, .24, .018, seed + 1)
        M.lathe("iron", (.44, 1.11, .20), [(0, .10), (.03, .14), (.13, .15), (.19, .10), (.21, .035), (.25, .03)], IRON, 10); M.tube("iron", [(.33, 1.27, .20), (.36, 1.42, .20), (.52, 1.42, .20), (.55, 1.27, .20)], .010, IRON, 4, shadow=False); M.heap((-.70, -.03, -.1), .40, .30, seed + 5, squash=1.3); M.heap((.74, -.03, -.2), .34, .26, seed + 6, squash=1.2)
    return out


def snow_lantern(M, c, s=1.0, seed=0):
    """A small pyramid of snowballs with a candle inside, as children build them."""
    c = np.asarray(c, float); r = np.random.default_rng(seed + 21); b = .088 * s; v, f = ICO[1]
    for ring_, (n, rad, y) in enumerate(((9, .27, .06), (8, .22, .19), (6, .155, .31), (3, .080, .42), (1, 0, .52))):
        for k in range(n): a = (k + .5 * (ring_ % 2)) * 2 * np.pi / n; p = c + np.array([np.cos(a) * rad, y, np.sin(a) * rad]) * s; q = v * (b * (1 + .16 * (fbm(v * 1.6 + r.uniform(0, 9, 3), 2) - .5)))[:, None]; M.add("snow", q + p, v, v[:, [0, 2]] * .2, f, SNOW * [1.0, .985, .955], 0.0, "snow", shadow=False)
    M.lathe("glow", c, np.array([(.05, .17), (.20, .15), (.32, .08), (.40, .01)]) * s, rgb("#ffb648"), 9, mask=1.0, cap=(False, False), shadow=False); M.cast(*cone(c, [(0, .34 * s), (.50 * s, .10 * s)], 8), hides=False); return [here(M, c + UP * .24 * s)]


# --- fences, wood -----------------------------------------------------------------------------------------------------------------------------
def fence(M, a, b, seed=0, h=.78, ground=None):
    """The old fence of the north: pairs of poles, slanting rails between them, tied with withies."""
    a, b = np.asarray(a, float), np.asarray(b, float); r = np.random.default_rng(seed + 50); L = np.linalg.norm((b - a)[[0, 2]]); d = (b - a) / L; sd = unit(np.cross(UP, d)); n = max(2, int(round(L / .82)) + 1); y = (lambda p: p[1]) if ground is None else ground
    at = lambda s: (lambda p: np.array([p[0], y(p), p[2]]))(a + d * s)
    for i in range(n):
        p = at(L * i / (n - 1)); k = h * r.uniform(1.0, 1.22)
        for q in (-1, 1): M.lathe("log", p + sd * q * .055 - UP * .1, [(0, .028), (k + .1 + .05 * q, .020)], tone(OLDWOOD, .12), 6); M.heap(p + sd * q * .055 + UP * (k + .04 * q), .036, .055, seed + i, n=4, seg=7)
    for i in range(-1, 2 * n + 1):                                                    # each rail climbs over the next one
        s0 = i * .42; s1 = s0 + 1.25
        if s1 > L + .5 or s0 < -.35: continue
        p, q = at(np.clip(s0, 0, L)), at(np.clip(s1, 0, L)); p = p + UP * .05; q = q + UP * (h * r.uniform(.84, .98)); M.beam("log", p, q, .040, .036, tone(OLDWOOD, .14), step=9, bevel=.010); t = np.linspace(.42, .96, 5); j = p + (q - p) * t[:, None] + UP * .026; M.tube("snow", j, .024 * r.uniform(.6, 1.35, 5), SNOW, 5, g="snow", shadow=False) if i % 2 == 0 else None
    M.cast(np.array([a + UP * .1, b + UP * .1, b + UP * h * .8, a + UP * h * .8]), [[0, 1, 2], [0, 2, 3]], hides=False) if False else None


def split_log(M, p, d, L, r, seed=0, bark=True, ends=True):
    """A log lying from p along d; birch bark outside, pale wood at the end that faces the camera."""
    d = unit(d); p = np.asarray(p, float); q = np.random.default_rng(seed); k = "birch" if q.random() < .55 else "bark"; M.tube(k, [p, p + d * L], r, tone(rgb("#dedad4") if k == "birch" else BARKED, .10), 7, shadow=False) if bark else None
    if ends: a = np.arange(8) * np.pi / 4 + q.uniform(0, 1); u = unit(np.cross(d, UP) + 1e-6); w = np.cross(u, d); P = p + d * L + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w) + d * .002; M.add("board", np.concatenate([P, [p + d * (L + .003)]]), np.repeat(d[None], 9, 0), np.concatenate([np.stack([np.cos(a), np.sin(a)], 1) * r, [[0, 0]]]) + .3, [[i, (i + 1) % 8, 8] for i in range(8)], tone(SPLIT, .16, .04), shadow=False)


def firewood(M, c, w=1.8, h=1.15, d=.72, yaw=0, seed=0, roof_=True):
    """薪棚: split birch under a lean-to, ends to the front, some of it already taken."""
    r = np.random.default_rng(seed + 70)
    with Put(M, c, yaw):
        for x in (-w / 2, w / 2):
            for z, hh in ((d / 2, h + .22), (-d / 2, h + .55)): M.beam("wood", (x, -.05, z), (x, hh, z), .085, .085, tone(TIMBER, .08), up=(0, 0, 1))
            M.beam("wood", (x, .18, -d / 2), (x, h + .10, d / 2), .045, .05, tone(TIMBER, .1), step=9)
        for z in (-.18, .20): M.beam("wood", (-w / 2, .10, z), (w / 2, .10, z), .07, .08, tone(OLDWOOD, .1), step=9)
        y = .20; row = 0; rad = .075
        while y < h - .02:
            n = int(w / (rad * 2)); lack = max(0, (row - 4)) * r.uniform(.0, 1.2)
            for i in range(n):
                x = -w / 2 + .10 + (i + .5 * (row % 2)) * (w - .20) / (n - .3)
                if x > w / 2 - .06 or n - i < lack: continue
                split_log(M, (x, y + r.uniform(-.008, .008), -d / 2 + .06), (0, 0, 1), d - .10 + r.uniform(-.03, .05), rad * r.uniform(.84, 1.10), int(r.integers(1e6)))
            y += rad * 1.76; row += 1
        M.solid(-w / 2 + .03, .15, -d / 2, w / 2 - .03, h - .12, d / 2 - .04)
        if roof_:
            a, b = np.array([-w / 2 - .16, h + .62, -d / 2 - .14]), np.array([w / 2 + .16, h + .62, -d / 2 - .14]); dn = np.array([0, -.40, d + .36]); n = int((w + .32) / .19)
            for i in range(n): s0 = (i + .5) / n; p = a + (b - a) * s0; M.beam("wood", p, p + dn * r.uniform(.96, 1.03), (w + .32) / n - .012, .035, tone(OLDWOOD, .12), step=9)
            M.pillow(a + UP * .03 - unit(dn) * .03, b + UP * .03 - unit(dn) * .03, a + dn * 1.03 + UP * .03, .20, seed, nu=14, nv=8, lump=.35); M.spikes(a + dn * 1.03 - UP * .02, b + dn * 1.03 - UP * .02, int(w * 8), .05, .30, .02, seed); M.cast(np.array([a, b, b + dn, a + dn]) + UP * .03, [[0, 1, 2], [0, 2, 3]])


def block(M, c, seed=0, axe=True):
    """The chopping block with its axe, split pieces round it."""
    c = np.asarray(c, float); r = np.random.default_rng(seed + 80); M.lathe("bark", c - UP * .02, [(0, .25), (.05, .24), (.42, .225)], tone(BARKED, .06), 11, cap=(True, False), wob=.05); M.lathe("board", c + UP * .40, [(0, .224), (.012, .21)], SPLIT, 11, cap=(False, True), shadow=False); M.heap(c - UP * .03, .40, .13, seed)
    if axe: q = c + UP * .42; h = unit(np.array([.62, .62, .30])); M.beam("wood", q + UP * .02, q + h * .62, .034, .024, tone(OLDWOOD, .05), step=9); M.box("iron", q + UP * .015 + h * .02, (.05, .14, .16), IRON * 1.5, ry(-25), bevel=.01)
    for i in range(5): a = r.uniform(0, 6.28); e = r.uniform(.36, .60); p = c + [np.cos(a) * e, .05, np.sin(a) * e]; b = r.uniform(0, 6.28); split_log(M, p, (np.cos(b), 0.05, np.sin(b)), .34, .055, seed * 9 + i)


def log_pile(M, c, yaw=0, n=4, L=2.2, r=.15, seed=0):
    with Put(M, c, yaw):
        for row in range(n - 1):
            for i in range(n - row): split_log(M, ((i - (n - row - 1) / 2) * r * 2.02, r + row * r * 1.74, -L / 2), (0, 0, 1), L * (1 + .05 * np.sin(i * 3 + row)), r * (.92 + .10 * np.sin(i * 7 + row * 3)), seed + i * 3 + row * 11)
        M.pillow((-r * 1.4, r * (1.0 + 1.74 * (n - 2)) + r * .55, -L / 2), (r * 1.4, r * (1.0 + 1.74 * (n - 2)) + r * .55, -L / 2), (-r * 1.4, r * (1.0 + 1.74 * (n - 2)) + r * .55, L / 2), .16, seed, nu=6, nv=12, lump=.4); [M.pillow((sg * r * 2.6 - .13, r * 2.9, -L / 2), (sg * r * 2.6 + .13, r * 2.9, -L / 2), (sg * r * 2.6 - .13, r * 2.9, L / 2 * .8), .10, seed + 3 + sg, nu=4, nv=9, lump=.5) for sg in (-1, 1)]; M.solid(-r * n * .9, 0, -L / 2, r * n * .9, r * (n - 1) * 1.5, L / 2)


# --- barrels, crates, sacks --------------------------------------------------------------------------------------------------------------------
def barrel(M, c, s=.62, tint=OLDWOOD, g=None, snow=True, lying=None, seed=0):
    c = np.asarray(c, float); rot = None if lying is None else ry(lying) @ rz(90); p = np.array([(0, .29), (.06, .315), (.25, .355), (.50, .37), (.75, .355), (.94, .315), (1.0, .29)]) * s; o = c if lying is None else c + UP * .37 * s; M.lathe("wood", o, p, tone(tint, .08), 14, rot=rot, g=g, cap=(True, False))
    for y, r in ((.08, .325), (.27, .366), (.73, .366), (.92, .325)): M.lathe("iron", o, np.array([(y - .025, r - .004), (y - .025, r + .008), (y + .025, r + .008), (y + .025, r - .004)]) * s, IRON, 14, rot=rot, g=g, cap=(False, False), shadow=False)
    M.lathe("board", o, np.array([(.955, .295), (.956, .02)]) * s, tone(tint * 1.1, .05), 14, rot=rot, g=g, cap=(False, False), shadow=False)
    if snow: M.heap(c + UP * s * (.95 if lying is None else .70), .30 * s, .22 * s, seed, n=5, seg=12)


def crate(M, c, s=(.55, .42, .45), yaw=0, tint=OLDWOOD, g=None, snow=.10, seed=0):
    """A supply crate of boards with corner posts and a lid."""
    w, h, d = s; n = max(2, int(h / .13))
    with Put(M, c, yaw):
        for i in range(n):
            y = h * (i + .5) / n
            for sg in (-1, 1): M.box("wood", (0, y, sg * (d / 2 - .012)), (w - .02, h / n - .012, .022), tone(tint, .14), bevel=.005, g=g, shadow=False); M.box("wood", (sg * (w / 2 - .012), y, 0), (.022, h / n - .012, d - .05), tone(tint, .14), bevel=.005, g=g, shadow=False)
        for a in (-1, 1):
            for b in (-1, 1): M.box("wood", (a * (w / 2 - .02), h / 2, b * (d / 2 - .02)), (.055, h + .01, .055), tone(tint * .85, .08), bevel=.006, g=g, shadow=False)
        [M.box("wood", (0, h + .008, (q + .5) / 3 * d - d / 2), (w, .024, d / 3 - .012), tone(tint, .12), bevel=.006, g=g, shadow=False) for q in range(3)]; M.solid(-w / 2, 0, -d / 2, w / 2, h, d / 2)
        if snow: M.cap((0, h + .02, 0), w * .94, d * .94, snow, seed=seed)


def sack(M, c, s=.42, tint=rgb("#c2ab84"), g=None, yaw=0, snow=False, seed=0):
    c = np.asarray(c, float); M.lathe("fabric", c, np.array([(0, .34), (.05, .45), (.30, .50), (.55, .42), (.72, .22), (.78, .10), (.84, .12), (.96, .20), (.98, .06)]) * s, tone(tint, .08), 12, g=g, squash=.86, wob=.12, rot=ry(yaw)); M.lathe("straw", c + UP * .775 * s, np.array([(0, .115), (.03, .135), (.06, .115)]) * s, rgb("#8a6a3e"), 10, g=g, cap=(False, False), shadow=False)
    if snow: M.heap(c + UP * .50 * s, .33 * s, .16 * s, seed, squash=.86, n=5, seg=10)


def supplies(M, c, yaw=0, seed=0):
    """補給木箱: what a village stores for the dark months, stacked the way it came off the sledge."""
    with Put(M, c, yaw): crate(M, (0, 0, 0), (.62, .46, .50), 4, seed=seed, snow=.0); crate(M, (.03, .47, -.02), (.46, .36, .40), -9, tone(OLDWOOD * .95, .05), seed=seed + 1); crate(M, (.68, 0, .06), (.52, .40, .46), 14, seed=seed + 2); sack(M, (-.52, 0, .16), .46, yaw=20, snow=True, seed=seed); sack(M, (-.44, 0, -.26), .42, yaw=70); barrel(M, (.30, 0, .56), .52, seed=seed + 3)


# --- sledges ----------------------------------------------------------------------------------------------------------------------------------
def rope(M, a, b, sag=.05, r=.010, g=None): t = np.linspace(0, 1, 8); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, rgb("#b99a68"), 4, g=g, shadow=False)


def runner(M, z, L, h, w=.055, tint=TIMBER, curl=.34):
    """One runner of a sledge along x, curled up in front (-x)."""
    t = np.linspace(0, 1, 9); a = t * 1.9; cx = -L / 2 + curl; P = np.concatenate([[(L / 2, .035, z)], [(L * .1, .03, z)], np.stack([cx - np.sin(a) * curl, .03 + (1 - np.cos(a)) * curl * .92, 0 * a + z], 1)]); M.bar("wood", P, w, .070, tone(tint, .05), up=(0, 1, .02), bevel=.012); M.bar("iron", P - np.array([0, .040, 0]), w * .9, .014, IRON * 1.4, up=(0, 1, .02), bevel=0); return P[-1]


def freight_sledge(M, c, yaw=0, seed=0, load=True, L=2.15, w=.86):
    """荷役雪橇: two pairs of stout runners, a deck of planks, stakes, ropes and a load under a blanket."""
    r = np.random.default_rng(seed + 90)
    with Put(M, c, yaw):
        for z in (-w / 2 + .06, w / 2 - .06):
            e = runner(M, z, L, .30, .075)
            for x in (-.55, .0, .55, .92): M.beam("wood", (x, .05, z), (x, .34, z), .075, .07, tone(TIMBER, .06), up=(0, 0, 1), step=9)
            M.beam("wood", (-.78, .34, z), (L / 2 + .02, .34, z), .075, .075, tone(TIMBER, .06)); M.beam("wood", (e[0] + .03, e[1], z), (-.74, .34, z), .05, .05, tone(TIMBER, .06), step=9)
        M.beam("wood", (-L / 2 + .03, .61, -w / 2 + .02), (-L / 2 + .03, .61, w / 2 - .02), .06, .06, tone(TIMBER, .06)); n = 9
        for i in range(n): x = -.74 + (L / 2 + .74) * (i + .5) / n; M.box("wood", (x, .40, 0), ((L / 2 + .74) / n - .012, .035, w + .04), tone(OLDWOOD, .13), bevel=.006, ga=2, shadow=False)
        M.solid(-.74, .30, -w / 2, L / 2, .42, w / 2)
        for x in (-.70, .20, 1.02):
            for z in (-w / 2 - .01, w / 2 + .01): M.beam("wood", (x, .30, z), (x + .02, .86, z * 1.06), .045, .045, tone(TIMBER, .1), step=9); M.heap((x + .02, .86, z * 1.06), .036, .05, seed, n=4, seg=6)
        for z in (-w / 2 - .01, w / 2 + .01): M.beam("wood", (-.74, .74, z * 1.04), (1.06, .74, z * 1.04), .035, .05, tone(OLDWOOD, .1), step=9)
        if load:
            crate(M, (-.42, .42, -.14), (.52, .40, .50), 3, snow=0); crate(M, (-.40, .83, -.10), (.44, .30, .40), -6, seed=seed); barrel(M, (.16, .42, -.18), .56, seed=seed + 1); barrel(M, (.62, .42, -.14), .56, tone(OLDWOOD * .9, .05), seed=seed + 2); sack(M, (.05, .42, .24), .40, yaw=30); sack(M, (.42, .42, .25), .42, yaw=80, snow=True); sack(M, (.80, .42, .22), .38, yaw=10); sack(M, (-.42, .42, .28), .34, yaw=50, tint=rgb("#a98f70"))
            u, v = np.meshgrid(np.linspace(0, 1, 5), np.linspace(0, 1, 9)); X = .72 + .34 * u; Z = -w / 2 + .02 + (w - .04) * v; Y = 1.02 - .30 * (2 * v - 1) ** 4 - .02 * np.sin(u * 5 + v * 9) - .10 * (u > .9); P = np.stack([X, Y, Z], -1); M.sheet("blanket", P, WHITE, 0.0, "detail", uv=np.stack([v * .9, u * .40], -1), exact=True, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, double=True)
            for x in (-.40, .40): rope(M, (x, .74, -w / 2), (x, 1.16 if x < 0 else 1.02, 0), -.05, .013); rope(M, (x, 1.16 if x < 0 else 1.02, 0), (x, .74, w / 2), -.08, .013)
        else: M.pillow((-.72, .425, -w / 2 + .02), (L / 2 - .03, .425, -w / 2 + .02), (-.72, .425, w / 2 - .02), .10, seed, nu=16, nv=7, lump=.5)
        for z in (-.26, .26): M.beam("wood", (-L / 2 + .06, .42, z), (-L / 2 - 1.05, .12, z * .9), .045, .045, tone(TIMBER, .06), step=9)
        M.beam("wood", (-L / 2 - .98, .14, -.30), (-L / 2 - .98, .14, .30), .045, .045, tone(TIMBER, .06), step=9)


def small_sled(M, c, yaw=0, seed=0, load="wood"):
    """A hand sled for firewood or a child."""
    with Put(M, c, yaw):
        for z in (-.19, .19): runner(M, z, 1.0, .16, .035, OCHRE * .9, .17); [M.beam("wood", (x, .04, z), (x, .17, z), .035, .035, TIMBER, up=(0, 0, 1), step=9) for x in (-.20, .15, .40)]
        for i in range(4): M.box("wood", (.10, .19, -.17 + i * .113), (.92, .024, .10), tone(OLDWOOD, .12), bevel=.005)
        rope(M, (-.46, .20, -.17), (-.98, .02, .02), .04); rope(M, (-.46, .20, .17), (-.98, .02, .02), .04)
        if load == "wood": [split_log(M, (-.24 + .0 * i, .26 + .10 * (i // 4), -.15 + .10 * (i % 4) + .05 * (i // 4)), (1, 0, 0), .62, .052, seed + i) for i in range(7)]
        elif load == "ice": ice_block(M, (.10, .21, 0), (.62, .28, .34), 0, seed)
        else: M.pillow((-.34, .205, -.21), (.54, .205, -.21), (-.34, .205, .21), .07, seed, nu=9, nv=4)


# --- the lake and its people --------------------------------------------------------------------------------------------------------------------
def ice_block(M, c, s=(.52, .34, .36), yaw=0, seed=0):
    with Put(M, c, yaw): M.box(0, (0, s[1] / 2, 0), s, ICE * [.86, .96, 1.0], bevel=.028, jit=.012, g="rime", shadow=False); M.solid(-s[0] / 2, 0, -s[2] / 2, s[0] / 2, s[1], s[2] / 2); M.cap((0, s[1], 0), s[0] * .8, s[2] * .8, .035, seed=seed, over=-.02)


def ice_blocks(M, c, yaw=0, seed=0):
    """Blocks sawn from the lake for the cold cellar of the store, with saw and tongs."""
    with Put(M, c, yaw):
        for i, (x, y, z, q) in enumerate(((-.30, 0, 0, 3), (.27, 0, .02, -4), (.0, .345, .0, 7), (.34, 0, .44, 16))): ice_block(M, (x, y, z), yaw=q, seed=seed + i)
        M.beam("wood", (-.66, .0, .30), (-.52, .86, .02), .035, .035, tone(OLDWOOD, .05), step=9); M.box("iron", (-.60, .30, .20), (.012, .62, .13), IRON * 1.6, rx(-17) @ rz(9), bevel=0)


def ice_hole(M, c, seed=0):
    """A hole for fishing: black water, a collar of thrown-up slush, a stool and a rod."""
    c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, 13)[:-1]; P = np.stack([np.cos(a) * .27, 0 * a + .012, np.sin(a) * .25], 1) + c; M.add(2, np.concatenate([P, [c + UP * .012]]), np.repeat(UP[None], 13, 0), np.concatenate([P, [c]])[:, [0, 2]], [[i, (i + 1) % 12, 12] for i in range(12)], rgb("#0d2434"), 1.0, "rime", exact=True)
    for i in range(9): b = i * .698 + .2; M.heap(c + [np.cos(b) * .37, -.02, np.sin(b) * .35], .12 + .03 * np.sin(i * 5), .085, seed + i, n=4, seg=8)
    M.lathe("wood", c + [.52, .20, -.34], [(0, .15), (.04, .155)], tone(OLDWOOD, .08), 9); [M.beam("wood", c + [.52 + .09 * np.cos(q), .21, -.34 + .09 * np.sin(q)], c + [.52 + .14 * np.cos(q), 0, -.34 + .14 * np.sin(q)], .03, .03, TIMBER, step=9) for q in (.3, 2.4, 4.5)]
    M.tube("wood", [c + [.40, .02, -.16], c + [.18, .34, -.05], c + [.02, .52, .0]], [.014, .011, .006], TIMBER, 4); M.tube("straw", [c + [.02, .52, 0], c + [.02, .02, 0]], .004, CREAM, 3, shadow=False); M.lathe("straw", c + [-.46, 0, -.20], [(0, .13), (.16, .17), (.18, .165), (.12, .13)], rgb("#b58c50"), 11, cap=(True, False))


def fish(M, p, s=.26, tint=rgb("#a08a76")): L = np.array([(0, .5), (.10, .30), (.13, .05), (.08, -.22), (.035, -.32), (.12, -.50), (0, -.44), (-.12, -.50), (-.035, -.32), (-.08, -.22), (-.13, .05), (-.10, .30)]) * s; M.plate("fabric", Frame(p, RIGHT), L, .02, tone(tint, .10), shadow=False)


def fish_rack(M, c, yaw=0, seed=0, L=1.9, h=1.45):
    """Split fish hung up in the frost to dry."""
    with Put(M, c, yaw):
        for x in (-L / 2, L / 2):
            for z in (-.36, .36): M.beam("log", (x, -.06, z), (x, h + .10, -z * .12), .055, .055, tone(OLDWOOD, .1), step=9)
        for y, z in ((h, 0), (h * .64, .16), (h * .64, -.16)): M.beam("log", (-L / 2 - .14, y, z), (L / 2 + .14, y, z), .045, .045, tone(OLDWOOD, .1)); M.pillow((-L / 2 - .12, y + .022, z - .025), (L / 2 + .12, y + .022, z - .025), (-L / 2 - .12, y + .022, z + .025), .055, seed + int(z * 50), nu=12, nv=2, lump=.6)
        for i in range(8): fish(M, (-L / 2 + .16 + i * (L - .32) / 7, h - .20, .02), .30); fish(M, (-L / 2 + .16 + i * (L - .32) / 7, h * .64 - .17, .18), .26, rgb("#b09a84"))
        M.cast(np.array([(-L / 2, h - .08, 0), (L / 2, h - .08, 0), (L / 2, h - .34, 0), (-L / 2, h - .34, 0)]), [[0, 1, 2], [0, 2, 3]], hides=False)


def boat(M, c, yaw=0, seed=0, L=2.5, w=.92, h=.42):
    """A rowing boat turned over on two trestles until the lake opens again."""
    n, m = 17, 9; t = np.linspace(-1, 1, n); half = w / 2 * (1 - np.abs(t) ** 2.6) ** .7 + .015; keel = h * (1 - .18 * t ** 4); a = np.linspace(-1, 1, m)
    with Put(M, c, yaw):
        X = np.repeat((t * L / 2)[:, None], m, 1); Z = half[:, None] * np.sign(a) * np.abs(np.sin(a * np.pi / 2)) ** .9; Y = .34 + keel[:, None] * np.cos(a * np.pi / 2) ** .62; P = np.stack([X, Y, Z], -1); step_ = np.array([1.0, .82, 1.06, .86, 1.1, .86, 1.06, .82, 1.0]); T = np.clip(np.where((np.abs(a) > .80)[None, :, None], BLUE * 1.1, OLDWOOD * .82)[..., :] * step_[None, :, None], 0, 1) * np.ones((n, 1, 1)); M.sheet("wood", P, T, 0.0, flip=np.cross(P[8, 5] - P[8, 4], P[9, 4] - P[8, 4])[1] < 0, double=True, shadow=(P.reshape(-1, 3), [[i * m + j, i * m + j + 1, i * m + m + j + 1] for i in range(n - 1) for j in range(m - 1)] + [[i * m + j, i * m + m + j + 1, i * m + m + j] for i in range(n - 1) for j in range(m - 1)]))
        M.bar("wood", np.stack([t * L / 2 * 1.01, .34 + keel + .015, 0 * t], 1), .05, .05, TIMBER); [M.bar("wood", np.stack([t * L / 2, 0 * t + .345, sg * half], 1), .045, .045, BLUE * .8) for sg in (-1, 1)]
        q = np.linspace(-.80, .72, 12); hz = np.interp(q, t, half) * .74; kk = np.interp(q, t, keel); b = np.linspace(-1, 1, 7); thick = .13 * np.sin(np.pi * np.linspace(.04, .96, 12)) ** .4; S = np.stack([np.repeat((q * L / 2)[:, None], 7, 1), .34 + kk[:, None] * np.cos(np.arcsin(np.clip(np.abs(b) * .74, 0, 1)))[None] ** .62 + thick[:, None] * np.sqrt(1 - b ** 2 * .98)[None] * (.8 + .4 * fbm(np.stack([q[:, None] * 2 + 0 * b, b + 0 * q[:, None], 0 * b + 0 * q[:, None] + seed], -1), 2)) - .01, hz[:, None] * b[None]], -1); M.sheet("snow", S, SNOW, 0.0, "snow", flip=np.cross(S[5, 4] - S[5, 3], S[6, 3] - S[5, 3])[1] < 0, shadow=False)
        for x in (-.62, .66): M.beam("log", (x, .32, -.46), (x, .32, .46), .07, .07, TIMBER, step=9); [M.beam("log", (x - .02, .32, sg * .36), (x + d, -.04, sg * .46), .055, .055, TIMBER, step=9) for sg in (-1, 1) for d in (-.16, .16)]


# --- cloth, wreaths, tools --------------------------------------------------------------------------------------------------------------------
def crystal(w, arms=6):
    """The snow crystal of Nervika as cut-out shapes: six arms, each with two pairs of barbs."""
    out = []; rot = lambda P, a: P @ np.array([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]])
    for k in range(arms):
        a = k * np.pi / 3; out.append(rot(np.array([(-.045, .06), (.045, .06), (.045, .86), (0, 1.0), (-.045, .86)]) * w, a))
        for y, l in ((.42, .28), (.68, .20)):
            for sg in (-1, 1): p = np.array([(0, y), (0, y + .10), (sg * l, y + .10 + l * .62), (sg * l * 1.05, y + .02 + l * .58)]) * w; out.append(rot(p, a))
    return out + [np.array([(np.sin(q), np.cos(q)) for q in np.arange(6) * np.pi / 3 + np.pi / 6]) * w * .17]


def banner(M, fr, s, y, w=.62, h=2.2, tint=BLUE, d=.10, emblem=True, sway=.6):
    """A long cloth in lake blue: a silver snow crystal over a golden flame. An ornament of this stage, no fixed coat of arms."""
    n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); Y = Y - (np.abs(v[:, None] - 1) < 1e-6) * (.22 * (1 - np.abs(u[None]) * 2)); D = d + .025 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1); i = np.arange(n - 1)[:, None] * 5; j = np.arange(4)[None]; q = i + j; F = np.concatenate([np.stack([q, q + 1, q + 6], -1).reshape(-1, 3), np.stack([q, q + 6, q + 5], -1).reshape(-1, 3)])
    M.sheet(4, P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), F))
    if emblem:
        k = .28; m = float(k ** 1.4 * sway * .7); [M.plate(0, fr, c + [s, y - h * k], .0, rgb("#e9eef6"), d + .045, g="cloth", mask=m, exact=True, shadow=False) for c in crystal(w * .34)]; k = .62; m = float(k ** 1.4 * sway * .7); flame = np.array([(-.02, .56), (.07, .38), (.06, .24), (.15, .32), (.24, .14), (.27, -.08), (.17, -.27), (0, -.34), (-.17, -.27), (-.27, -.08), (-.25, .10), (-.16, .22), (-.13, .08), (-.08, .30)]) * w * .80; M.plate(0, fr, flame + [s, y - h * k], .0, GOLD, d + .045, g="cloth", mask=m, exact=True, shadow=False)
    M.beam("wood", fr(s - w * .58, y + .02, d), fr(s + w * .58, y + .02, d), .04, .04, TIMBER * .9); M.pillow(fr(s - w * .56, y + .042, d - .02), fr(s + w * .56, y + .042, d - .02), fr(s - w * .56, y + .042, d + .02), .04, int(s * 9), nu=8, nv=2)


def wreath(M, fr, s, y, r=.17, d=.08): [fircard(M, fr(s + np.sin(a) * r, y + np.cos(a) * r, d), r * 1.25, 2, seed=int(a * 10)) for a in np.arange(8) * np.pi / 4]; M.lathe("fabric", fr(s, y - r * .9, d + .06), [(-.02, .05), (.0, .065), (.02, .05)], OCHRE * 1.1, 7, rot=fr.m @ rx(90), shadow=False)


def garland(M, a, b, n=9, sag=.16, s=.26): a, b = np.asarray(a, float), np.asarray(b, float); t = (np.arange(n) + .5) / n; [fircard(M, a + (b - a) * q - UP * sag * np.sin(np.pi * q), s, 2, seed=i) for i, q in enumerate(t)]; k = np.linspace(.03, .97, 13); M.tube("snow", a + (b - a) * k[:, None] - np.outer(sag * np.sin(np.pi * k) - .055, UP), .028 * (1 + .5 * np.sin(k * 23)), SNOW, 5, g="snow", shadow=False)


def tools_(M, c, yaw=0, broom=True):
    """A snow shovel and a birch broom that lean against something behind them."""
    with Put(M, c, yaw):
        M.beam("wood", (0, .36, .10), (.03, 1.16, -.16), .034, .034, tone(OLDWOOD, .05), step=9); M.box("wood", (-.01, .19, .16), (.30, .38, .022), tone(OLDWOOD * 1.1, .05), rx(-17), bevel=.006); M.box("iron", (-.012, .02, .215), (.30, .035, .028), IRON * 1.4, rx(-17), bevel=0)
        if broom: M.beam("wood", (.30, .40, .10), (.26, 1.22, -.15), .030, .030, tone(BIRCHW, .05), step=9); M.lathe("thatch", (.31, .02, .19), [(0, .13), (.20, .085), (.40, .035)], rgb("#6a5140"), 9, rot=rx(-16)); M.lathe("straw", (.31, .30, .115), [(0, .062), (.05, .055)], rgb("#c9a25a"), 8, rot=rx(-16), cap=(False, False), shadow=False)


def bench(M, c, yaw=0, L=1.2, seed=0):
    with Put(M, c, yaw): M.box("log", (0, .30, 0), (L, .09, .30), tone(OLDWOOD, .06), bevel=.02); [M.box("log", (x, .13, 0), (.16, .28, .24), tone(TIMBER, .06), bevel=.02) for x in (-L * .36, L * .36)]; M.pillow((-L / 2 + .02, .345, -.14), (L * .12, .345, -.14), (-L / 2 + .02, .345, .14), .08, seed, nu=8, nv=4)
