"""What stands about in a harbour town: lamps, mooring posts, rope, nets, casks, salt, market stalls, flags with the anchor and the star of
eight points, boats. All at the size it has beside a figure one metre tall."""
import numpy as np
from arch import *
from trees import *

GLASS = [rgb("#ffcb7a"), rgb("#ffb954"), rgb("#ffda94")]
ROPE, STRAW, SALT, TAR = rgb("#c2a672"), rgb("#c79c4c"), rgb("#f3f1ea"), rgb("#4a3a2f")


class Put:
    """with Put(M, c, yaw): everything inside is built round its own origin."""
    def __init__(self, M, c, yaw=0.0, s=1.0): self.M, self.R, self.t = M, ry(yaw) * s, np.asarray(c, float)
    def __enter__(self): self.was = self.M.at; self.M.at = (self.R, self.t) if self.was is None else (self.was[0] @ self.R, self.was[0] @ self.t + self.was[1]); return self
    def __exit__(self, *a): self.M.at = self.was


class Loose:
    """with Loose(M, "wheel", pivot, axis, kind): what is built inside moves on its own. pivot and axis in the frame of the moment.
    kind: spin (turns for ever), swing (a door, a lid: `turn` degrees when open), lid (vanishes from above), room (seen only when open)."""
    def __init__(self, M, name, pivot=(0, 0, 0), axis=(0, 1, 0), kind="spin", **more): self.M, self.name, self.more = M, name, more; p, a = np.asarray(pivot, float), np.asarray(axis, float); self.rec = dict(pivot=p if M.at is None else M.at[0] @ p + M.at[1], axis=a if M.at is None else M.at[0] @ a, kind=kind, **more)
    def __enter__(self): self.was = self.M.tag; self.M.tag = "@" + self.name + "."; MOVES[self.name] = self.rec; return self
    def __exit__(self, *a): self.M.tag = self.was


def here(M, p): p = np.asarray(p, float); return p if M.at is None else M.at[0] @ p + M.at[1]
def fire(M, p, s=1.0): FLAMES.append((here(M, p), s))
def rope(M, a, b, sag=.05, r=.010, g=None): t = np.linspace(0, 1, 8); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, ROPE, 4, g=g, shadow=False)


# --- the arms of the republic: an anchor of gold under a white star with eight points (a proposal) ------------------------------------------------------
def star8(r=.5, inner=.42): a = np.arange(16) * np.pi / 8; q = np.where(np.arange(16) % 2, inner, np.where(np.arange(16) % 4, .74, 1.0)) * r; return np.stack([np.sin(a) * q, np.cos(a) * q], 1)


def anchor():
    """An anchor as flat pieces, one unit high."""
    a = np.linspace(-1.12, 1.12, 13); o, i = np.stack([np.sin(a) * .36, -.10 - np.cos(a) * .36], 1), np.stack([np.sin(a) * .29, -.08 - np.cos(a) * .27], 1); out = [np.concatenate([o, i[::-1]]), np.array([(-.040, -.38), (.040, -.38), (.030, .30), (-.030, .30)]), np.array([(-.19, .17), (.19, .17), (.19, .235), (-.19, .235)])]
    for s in (-1, 1): p = np.array([np.sin(1.12) * .325 * s, -.09 - np.cos(1.12) * .315]); out.append(np.array([p + [-.10 * s, .0], p + [.075 * s, -.02], p + [.055 * s, .15]]))
    b = np.linspace(0, 2 * np.pi, 13)[:-1]; out.append(np.stack([np.sin(b) * .085, .385 + np.cos(b) * .085], 1)); return out


def arms(w): return [(star8(w * .22, .46) + [0, w * .34], IVORY)] + [(P * w * .86 + [0, -w * .22], GOLD) for P in anchor()]
def small_arms(w): return [(star8(w * .30, .46), IVORY)]


def banner(M, fr, s, y, w=.62, h=2.0, tint=GREEN, d=.10, sway=.6, emblem="arms", rod=True, tails=True):
    """A cloth in the jade of the republic with a hem of gold: star and anchor, or the star alone."""
    n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); Y = Y - (np.abs(v[:, None] - 1) < 1e-6) * ((.20 * w * (1 - np.abs(u[None]) * 2)) if tails else 0); D = d + .022 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1); i = np.arange(n - 1)[:, None] * 5; j = np.arange(4)[None]; q = i + j; F = np.concatenate([np.stack([q, q + 1, q + 6], -1).reshape(-1, 3), np.stack([q, q + 6, q + 5], -1).reshape(-1, 3)]); m = lambda k: float(np.clip(k, 0, 1) ** 1.4 * sway * .7)
    M.sheet("fabric", P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), F))
    for sg in (-1, 1):                                                           # a border in gold
        X = np.stack([s + sg * w * .5 + 0 * v, s + sg * w * .435 + 0 * v], 1); B = fr(X, y - v[:, None] * h, d + .026 * np.sin(v[:, None] * 5 + (X - s) / w * 3) + .012); M.sheet("fabric", B, GOLD, (v[:, None] ** 1.4 * np.ones(2)) * sway * .7, "cloth", flip=np.cross(B[0, 1] - B[0, 0], B[1, 0] - B[0, 0]) @ fr.out > 0, exact=True, shadow=False)
    if emblem: k = .44 if emblem == "arms" else .40; [M.plate("fabric", fr, P_ + [s, y - h * k], .0, c, d + .040, g="cloth", mask=m(k), exact=True, shadow=False) for P_, c in (arms(w * 1.12) if emblem == "arms" else small_arms(w * 1.05))]
    if rod: M.beam("wood", fr(s - w * .60, y + .02, d), fr(s + w * .60, y + .02, d), .036, .036, OAK); [M.lathe("gold", fr(s + q * w * .60, y + .02, d), [(-.035, .012), (0, .034), (.035, .010)], BRASS, 7, shadow=False) for q in (-1, 1)]


def pole_banner(M, c, h=3.1, w=.62, L=1.75, yaw=0.0, seed=0):
    """翡翠旗: a stone foot, a tall pole with a gilded star, the cloth on a cross-bar."""
    with Put(M, c, yaw): M.box("trim", (0, .08, 0), (.36, .20, .36), tone(PALE, .05), bevel=.03, jit=.008); M.lathe("trim", (0, .18, 0), [(0, .13), (.08, .10)], tone(PALE, .05), 10, shadow=False); M.lathe("wood", (0, .1, 0), [(0, .042), (h - .1, .030)], tone(OAK, .05), 8); banner(M, south(0, 0, 0), 0, h - .22, w, L, d=.055); M.plate("gold", south(0, 0, 0), star8(.13) + [0, h + .13], .022, GOLD, -.011, back=True, shadow=False); M.lathe("gold", (0, h - .02, 0), [(0, .036), (.03, .05), (.06, .02)], BRASS, 8, shadow=False)


def lantern(M, p, s=.30, g=None, hue=0, chain=.12, power=1.0):
    """A six-sided lantern of iron with a little copper roof, hanging from p. Returns the flame."""
    p = np.asarray(p, float); c = p - UP * (chain + s * .66); M.tube("iron", [p, c + UP * s * .64], .008, IRON, 4, g=g, shadow=False); k6 = dict(seg=6, g=g, sharp=True, phase=.3)
    M.lathe("gold", c, np.array([(.34, .42), (.39, .43), (.56, .20), (.66, .13), (.72, .15), (.80, .03)]) * s, rgb("#8b5b3c"), **k6, shadow=False); M.lathe("glow", c, np.array([(-.40, .25), (.0, .30), (.34, .31)]) * s, GLASS[hue % 3], 6, mask=power, g=g, phase=.3, cap=(False, False), shadow=False); M.lathe("iron", c, np.array([(-.56, .06), (-.48, .20), (-.40, .34), (-.36, .31)]) * s, IRON, **k6, shadow=False)
    for k in range(6): a = k * np.pi / 3 + .3; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .27 * s - UP * .42 * s, c + d * .33 * s + UP * .38 * s], .020 * s, IRON * 1.15, 3, g=g, shadow=False)
    return here(M, c)


def scroll(M, f, r=.10, turns=1.25, w=.013, g=None, n=13): t = np.linspace(0, 1, n); a = t * turns * 2 * np.pi; q = r * (1 - .72 * t); M.tube("iron", f(np.sin(a) * q, np.cos(a) * q), w, IRON, 4, g=g, shadow=False)


def street_lamp(M, c, h=2.15, yaw=0.0, two=False, g=None):
    """街灯: a turned foot of pale stone, a post painted green, an iron crook that ends in a scroll, a six-sided lantern."""
    out = []; r = int(abs(c[0] * 13 + c[2] * 7)) % 90
    with Put(M, c, yaw):
        M.lathe("trim", (0, -.04, 0), [(0, .20), (.10, .20), (.14, .155), (.30, .135), (.34, .16), (.40, .115)], tone(PALE, .04), 8, g=g, sharp=True); M.lathe("paint", (0, .34, 0), [(0, .062), (.06, .068), (.10, .050), (h - .92, .040), (h - .86, .058), (h - .80, .040), (h - .34, .034)], tone(rgb("#2b4f4e"), .04), 8, g=g); M.plate("gold", south(0, 0, 0), star8(.085) + [0, h + .13], .018, GOLD, -.009, back=True, g=g, shadow=False); M.lathe("gold", (0, h - .02, 0), [(0, .046), (.04, .055), (.07, .02)], BRASS, 8, g=g, shadow=False)
        for sg in ((1, -1) if two else (1,)): t = np.linspace(0, 1, 9); P = np.stack([sg * (.02 + .42 * t ** .9), h - .34 + .30 * np.sin(t * 2.15), 0 * t], 1); M.tube("iron", P, .016, IRON, 5, g=g, shadow=False); scroll(M, lambda a, b, sg=sg: np.stack([sg * (.16 + a), h - .30 + b, 0 * a], 1), .085, 1.1, .010, g); out.append(lantern(M, P[-1], .30, g, r, .05))
    return out


def sconce(M, fr, s, y, g=None, size=.26):
    """A lantern on a scrolled bracket at a wall."""
    M.box("iron", fr(s, y, .015), (.05, .30, .03), IRON, fr.m, bevel=.008, g=g, shadow=False); t = np.linspace(0, 1, 7); M.tube("iron", fr(s + 0 * t, y + .02 + .14 * np.sin(t * 2.3), .03 + .32 * t), .012, IRON, 4, g=g, shadow=False); scroll(M, lambda a, b: fr(s + 0 * a, y - .04 + b, .10 + a), .065, 1.1, .008, g); return lantern(M, fr(s, y + .02 + .14 * np.sin(2.3), .35), size, g, int(abs(s) * 3), .02)


def fire_basket(M, c, h=1.12, s=1.0, seed=0):
    """篝籠: a tall basket of iron bands on three splayed legs, split oak burning in it, for squares and watch posts."""
    c = np.asarray(c, float); r = np.random.default_rng(seed + 2)
    for k in range(3): a = k * 2.094 + .5; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .30 * s, c + d * .11 * s + UP * h * .45, c + d * .05 * s + UP * h * .62, c + d * .13 * s + UP * h * .80], .018, IRON, 5)
    M.lathe("iron", c, [(h * .60, .055), (h * .62, .075), (h * .66, .055)], IRON, 8, shadow=False)
    for y, q in ((.80, .13), (.95, .175), (1.12, .205), (1.28, .20)): M.lathe("iron", c, [(h * y - .012, q * s), (h * y + .012, q * s)], IRON * 1.1, 12, cap=(False, False), shadow=False)
    for k in range(9): a = k * np.pi * 2 / 9; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("iron", [c + d * .125 * s + UP * h * .79, c + d * .18 * s + UP * h * .96, c + d * .208 * s + UP * h * 1.13, c + d * .20 * s + UP * h * 1.30, c + d * .235 * s + UP * h * 1.36], .010, IRON, 4, shadow=False)
    M.lathe("glow", c, np.array([(h * .84, .13), (h * 1.0, .15), (h * 1.08, .02)]) * [1, s], rgb("#ff8a2c"), 9, mask=.9, cap=(False, False), shadow=False); M.cast(*cone(c + UP * h * .78, [(0, .12 * s), (h * .5, .2 * s)], 8))
    for k in range(7): a = r.uniform(0, 6.28); q = np.array([np.cos(a) * .5, 1, np.sin(a) * .5]); p = c + UP * h * 1.0 + r.normal(0, .04, 3) * [1, .3, 1]; M.beam("bark", p - q * .13 * s, p + q * r.uniform(.14, .24) * s, .055 * s, .05 * s, OLDWOOD * .45, step=9, g="detail")
    fire(M, c + UP * h * 1.10, .95 * s); return [here(M, c + UP * h * 1.42)]


def rowboat(M, c, yaw=0, seed=0, L=2.3, w=.86, tint=GREEN):
    """小舟: a rowing boat with two thwarts, its oars laid in."""
    n, m = 15, 9; t = np.linspace(-1, 1, n); half = w / 2 * (1 - np.abs(t) ** 3.2) ** .75 + .02; lift = .13 * t ** 4; a = np.linspace(-1, 1, m); H_ = .32
    with Put(M, c, yaw):
        prof_x = np.sign(a) * np.minimum(np.abs(a) * 1.9, 1) ** .8; prof_y = np.clip((np.abs(a) - .42) / .58, 0, 1); X = np.repeat((t * L / 2)[:, None], m, 1); Z = half[:, None] * prof_x * (.74 + .26 * prof_y); Y = lift[:, None] + H_ * prof_y + .02; P = np.stack([X * (1 + .05 * prof_y), Y, Z], -1); T = np.where((prof_y > .70)[None, :, None], tint * 1.05, OLDWOOD * .82) * np.ones((n, 1, 1))
        fl = np.cross(P[7, 5] - P[7, 4], P[8, 4] - P[7, 4])[1] > 0; F = [[i * m + j, i * m + j + 1, i * m + m + j + 1] for i in range(n - 1) for j in range(m - 1)] + [[i * m + j, i * m + m + j + 1, i * m + m + j] for i in range(n - 1) for j in range(m - 1)]; M.sheet("wood", P, T, flip=fl, double=True, shadow=(P.reshape(-1, 3), F))
        for sg in (0, m - 1): M.bar("wood", P[:, sg] + UP * .012, .055, .042, tone(tint * .8, .04))
        for x in (-.42, .36): M.box("wood", (x, .24, 0), (.20, .032, w * .84), tone(OLDWOOD, .07), bevel=.008, ga=2)
        [M.box("board", (0, .118 + e, 0), (L * q, .030, w * z), tone(OLDWOOD * .95, .05), bevel=.006, shadow=False) for q, z, e in ((.60, .80, 0), (.80, .60, .004))]      # bottom boards: no water shows inside
        for k in range(5): x = -L * .36 + k * L * .18; M.bar("wood", [(x, .055, z) for z in np.linspace(-w * .36, w * .36, 3)], .05, .035, tone(OAK, .05))
        for sg in (-1, 1): M.beam("wood", (-L * .34, .30, sg * .15), (L * .34, .34, sg * .20), .030, .030, tone(OLDWOOD * 1.1, .05), step=9); M.box("wood", (L * .40, .35, sg * .21), (.34, .018, .11), tone(OLDWOOD * 1.1, .05), ry(-sg * 4), bevel=.005, shadow=False)


def jetty(M, x0, x1, z0, z1, y, foot, seed=0, along="z"):
    """桟橋: piles, two beams, planks across, a ring of rope on the last post."""
    X = np.linspace(x0 + .12, x1 - .12, 2 if along == "z" else max(2, int((x1 - x0) / 1.1) + 1)); Z = np.linspace(z0 + .12, z1 - .12, 2 if along == "x" else max(2, int((z1 - z0) / 1.1) + 1))
    for x in X:
        for z in Z: M.lathe("bark", (x, foot, z), [(0, .085), (y - foot + (.36 if (z == Z[-1] or along == "x") and (x == X[0] or along == "z") else -.05), .072)], tone(OAK * 1.1, .06), 8)
    [M.beam("wood", (x, y - .13, z0), (x, y - .13, z1), .09, .12, tone(OAK, .05)) for x in X] if along == "z" else [M.beam("wood", (x0, y - .13, z), (x1, y - .13, z), .09, .12, tone(OAK, .05)) for z in Z]
    deck(M, x0, x1, z0, z1, y, "x" if along == "z" else "z", .19, seed=seed); p = np.array([X[0], y + .16, Z[-1]]); [M.lathe("straw", p + UP * .035 * k, [(0, .082), (.018, .092), (.035, .082)], ROPE, 9, cap=(False, False), shadow=False) for k in range(3)]


def bench(M, c, yaw=0, L=1.2, seed=0):
    with Put(M, c, yaw): M.box("board", (0, .30, 0), (L, .07, .30), tone(OLDWOOD, .06), bevel=.015); [M.box("trim", (x, .13, 0), (.14, .28, .24), tone(STONE, .06), bevel=.02) for x in (-L * .36, L * .36)]


# --- the quay ---------------------------------------------------------------------------------------------------------------------------------------
def coil(M, c, r=.17, n=3, g=None): c = np.asarray(c, float); [M.lathe("straw", c + UP * .032 * k, [(0, r - .035), (.016, r), (.032, r - .035)], tone(ROPE, .05), 11, cap=(False, k == n - 1), g=g, shadow=False) for k in range(n)]


def bollard(M, c, h=.42, roped=True, seed=0, kind="stone"):
    """係留柱: a mushroom of stone, worn by a hundred years of rope."""
    c = np.asarray(c, float); M.lathe("trim" if kind == "stone" else "iron", c - UP * .04, np.array([(0, .13), (.10, .115), (.62, .100), (.76, .155), (.92, .160), (1.0, .10)]) * [h + .04, 1], tone(PALE * .96, .06) if kind == "stone" else IRON * 1.2, 11)
    if roped: [M.lathe("straw", c + UP * (h * (.30 + .10 * k)), [(0, .108), (.018, .132), (.036, .108)], tone(ROPE, .06), 10, cap=(False, False), shadow=False) for k in range(3)]


def crate(M, c, s=(.5, .4, .4), yaw=0, seed=0, base=BOARD):
    """A box of slats with a frame round its faces."""
    r = np.random.default_rng(seed + 21); w, h, d = s
    with Put(M, c, yaw):
        M.box("wood", (0, h / 2, 0), (w - .03, h - .02, d - .03), np.asarray(base) * .55, bevel=0, shadow=False)
        n = max(2, int(round(h / .13)))
        for k in range(n): y = (k + .5) * h / n; M.box("board", (0, y, d / 2 - .012), (w - .02, h / n - .014, .02), tone(base, .10), bevel=.004, shadow=False, ga=0); M.box("board", (-w / 2 + .012, y, 0), (.02, h / n - .014, d - .02), tone(np.asarray(base) * .94, .10), bevel=.004, shadow=False, ga=2)
        m = max(2, int(round(d / .14))); [M.box("board", (0, h - .010, -d / 2 + (k + .5) * d / m), (w - .02, .02, d / m - .012), tone(base, .10), bevel=.004, shadow=False, ga=0) for k in range(m)]
        for x in (-w / 2 + .025, w / 2 - .025): M.box("wood", (x, h / 2, d / 2 + .004), (.05, h, .028), tone(OLDWOOD, .06), bevel=.006, shadow=False)
        M.box("wood", (-w / 2 - .004, h / 2, d / 2 - .03), (.028, h, .05), tone(OLDWOOD, .06), bevel=.006, shadow=False); M.box("wood", (-w / 2 - .004, h / 2, -d / 2 + .03), (.028, h, .05), tone(OLDWOOD, .06), bevel=.006, shadow=False)
        M.solid(-w / 2, 0, -d / 2, w / 2, h, d / 2)


def cask(M, c, s=.44, lie=None, seed=0, base=OLDWOOD):
    """A barrel, upright or lying (lie = heading of its axis in degrees)."""
    P = np.array([(0, .33), (.12, .385), (.5, .43), (.88, .385), (1.0, .33)]) * [s * 1.12, s]; rot = None if lie is None else ry(lie) @ rx(90); c = np.asarray(c, float); c = c if lie is None else c + UP * .42 * s - (ry(lie) @ np.array([0, 0, 1.0])) * s * .56
    M.lathe("wood", c, P, tone(base, .08), 12, rot=rot); [M.lathe("iron", c, [(s * 1.12 * y - .018, s * q), (s * 1.12 * y + .018, s * q)], IRON * 1.1, 12, rot=rot, cap=(False, False), shadow=False) for y, q in ((.10, .386), (.30, .422), (.70, .422), (.90, .386))]


def sack(M, c, s=.42, yaw=0, seed=0, tint=None): t = tone(rgb("#d9c79c") if tint is None else tint, .06); M.lathe("fabric", c, np.array([(0, .34), (.05, .46), (.30, .50), (.55, .42), (.72, .22), (.78, .10), (.86, .13), (.96, .19), (.98, .06)]) * s, t, 11, squash=.84, wob=.12, rot=ry(yaw)); M.lathe("straw", np.asarray(c, float) + UP * .775 * s, np.array([(0, .115), (.03, .135), (.06, .115)]) * s, ROPE * .8, 8, cap=(False, False), shadow=False)


def amphora(M, c, s=.52, seed=0, tint=None):
    c = np.asarray(c, float); t = tone(rgb("#cf8054") if tint is None else tint, .07); M.lathe("tile", c, np.array([(0, .10), (.05, .17), (.30, .27), (.52, .25), (.70, .11), (.84, .085), (.92, .13), (.95, .10)]) * s, t, 11)
    for q in (-1, 1): M.tube("tile", [c + np.array([q * .095, .85, 0]) * s, c + np.array([q * .22, .84, 0]) * s, c + np.array([q * .235, .70, 0]) * s, c + np.array([q * .17, .60, 0]) * s], .022 * s * 1.4, t * .92, 5, shadow=False)


def cargo(M, seed=0, w=1.8, d=1.8, cover=True):
    """船荷の山: one block of crates, casks and sacks, half of it under a sheet of sailcloth, so that the eye finds one shape and not ten."""
    r = np.random.default_rng(seed + 5); x0, z0 = -w / 2, -d / 2; M.box("wood", (0, .035, 0), (w, .07, d), tone(OLDWOOD * .8, .05), bevel=.01, shadow=False)
    if cover:
        n = 13; X, Z = np.meshgrid(np.linspace(-.02, w * .60, n) + x0, np.linspace(-.02, d * .66, n) + z0); u, v = np.linspace(0, 1, n)[None], np.linspace(0, 1, n)[:, None]; e = lambda a: np.interp(a, [0, .04, .16, .26, .5, .74, .84, .96, 1], [0, .10, .84, .97, 1.0, .97, .84, .10, 0]); top = .74 + .12 * np.cos(u * 4.4 + seed) * (1 - v) + .05 * np.sin(v * 5 + seed); Y = .07 + top * np.minimum(e(u), e(v)); Y = Y + .010 * np.sin(u * 19 + v * 7); P = np.stack([X, Y, Z], -1); M.sheet("fabric", P, IVORY * .93, flip=np.cross(P[5, 6] - P[5, 5], P[6, 5] - P[5, 5])[1] < 0, shadow=(P.reshape(-1, 3), [[i * n + j, i * n + j + 1, i * n + n + j + 1] for i in range(n - 1) for j in range(n - 1)] + [[i * n + j, i * n + n + j + 1, i * n + n + j] for i in range(n - 1) for j in range(n - 1)]))
        for t in (.30, .70): xs = np.linspace(0, n - 1, 12).astype(int); k = int(t * (n - 1)); M.tube("straw", P[k, xs] + UP * .015, .012, ROPE, 4, shadow=False)
    crate(M, (x0 + w * .80, .07, z0 + .34), (.56, .46, .50), 4, seed); crate(M, (x0 + w * .79, .53, z0 + .32), (.46, .36, .42), -8, seed + 1, BOARD * .9); crate(M, (x0 + w * .80, .07, z0 + .92), (.52, .40, .46), -3, seed + 2, BOARD * 1.05)
    [cask(M, (x0 + .30 + k * .47, .07, z0 + d - .30), .46, None, seed + k) for k in range(2)]; cask(M, (x0 + .52, .62, z0 + d - .30), .40, 90, seed + 7); [sack(M, (x0 + w * .62 + k * .36, .07, z0 + d - .30 - .05 * k), .42, 40 * k, seed + k) for k in range(2)]; sack(M, (x0 + w * .72, .38, z0 + d - .32), .38, 100, seed + 4)


def net_rack(M, L=2.0, h=1.15, seed=0):
    """干し網: poles with a net hung over them to dry, floats of cork along its edge."""
    for x in (-L / 2, 0, L / 2): M.beam("wood", (x, -.05, -.16), (x, h, .02), .055, .055, tone(OLDWOOD, .08), up=(1, 0, 0), step=9); M.beam("wood", (x, -.05, .22), (x, h, 0), .055, .055, tone(OLDWOOD, .08), up=(1, 0, 0), step=9)
    M.beam("wood", (-L / 2 - .12, h, .01), (L / 2 + .12, h, .01), .05, .05, tone(OLDWOOD, .08), step=9); n = int(round(L / .5)); c = np.stack([np.linspace(-L / 2 + .25, L / 2 - .25, n), np.full(n, h - .36), np.full(n, .17)], 1); up_ = unit(np.array([0, 1.0, -.20])); M.cards(c, np.repeat(unit(BACK + UP)[None], n, 0), np.repeat([[1.0, 0, 0]], n, 0), np.repeat(up_[None], n, 0), [[.52, .80]] * n, cell("net", np.arange(n)), WHITE_, .10, "leaf"); M.cards(c * [1, 1, -.7] + [0, .02, 0], np.repeat(unit(BACK + UP)[None], n, 0), np.repeat([[1.0, 0, 0]], n, 0), np.repeat(unit(np.array([0, 1.0, .16]))[None], n, 0), [[.52, .74]] * n, cell("net", np.arange(n) + 1), WHITE_ * .8, .10, "leaf")
    M.cast([(-L / 2, .3, .2), (L / 2, .3, .2), (L / 2, h, 0), (-L / 2, h, 0)], [[0, 1, 2], [0, 2, 3]], hides=False)


def big_anchor(M, c=(0, 0, 0), h=1.35, yaw=0):
    """錨: a great anchor of iron with a stock of oak, leaning on a block of stone. A sign for a shipyard."""
    with Put(M, c, yaw):
        M.box("trim", (0, .10, 0), (.62, .24, .46), tone(PALE, .05), bevel=.03, jit=.006); f = Frame((0, h * .56 + .14, .02), (1, 0, 0)); f = Frame((0, h * .56 + .16, 0), (1, 0, 0))
        [M.plate("iron", f, P * h, .10, IRON * 1.15, -.05, bevel=.018, back=True) for P in anchor()[:2] + anchor()[3:5]]; k = np.linspace(0, 2 * np.pi, 13); M.tube("iron", f(np.sin(k) * .10, h * .43 + np.cos(k) * .10, 0 * k), .020, IRON * 1.2, 6); M.beam("wood", f(np.array(0.0), np.array(h * .27), np.array(-.46)), f(np.array(0.0), np.array(h * .27), np.array(.46)), .11, .11, tone(OAK, .05), step=9); coil(M, (.24, .22, .10), .13, 3)


def winch(M, c=(0, 0, 0), yaw=0, name="winch", gear="bridge", turn=520.0):
    """巻き上げ機: a drum of oak between two posts, a wheel with eight handles, a lantern on the taller post. It marks the place where a bridge is worked,
    so its flag and its light are what one looks for from far away."""
    with Put(M, c, yaw):
        M.box("trim", (0, .04, 0), (.88, .12, .30), tone(PALE * .92, .05), bevel=.03, jit=.005)
        for x, h in ((-.36, .95), (.36, 1.42)): M.box("wood", (x, .10 + h / 2, 0), (.13, h, .16), tone(OAK, .05), bevel=.02, ga=1); M.box("iron", (x, .60, 0), (.15, .16, .18), IRON, bevel=.008, shadow=False)
        with Loose(M, name, (0, .60, 0), (1, 0, 0), "swing", turn=turn, gear=gear):
            M.lathe("wood", (-.30, .60, 0), [(0, .105), (.60, .105)], tone(OLDWOOD, .05), 11, rot=rz(-90)); [M.lathe("straw", (-.20 + q * .045, .60, 0), [(0, .108), (.022, .128), (.045, .108)], ROPE, 10, rot=rz(-90), cap=(False, False), shadow=False) for q in range(8)]
            for k in range(8): a = k * np.pi / 4; d = np.array([0, np.cos(a), np.sin(a)]); M.beam("wood", np.array([-.50, .60, 0]) + d * .05, np.array([-.50, .60, 0]) + d * .40, .038, .038, tone(OAK * 1.15, .05), up=(1, 0, 0), step=9)
            k = np.linspace(0, 2 * np.pi, 17); M.tube("wood", np.stack([0 * k - .50, .60 + np.cos(k) * .29, np.sin(k) * .29], 1), .026, tone(OLDWOOD, .05), 6)
        M.lathe("gold", (.36, 1.50, 0), [(0, .05), (.03, .07), (.06, .03)], BRASS, 8, shadow=False)
        M.tube("iron", [(.36, 1.46, 0), (.50, 1.56, .0), (.62, 1.52, .0)], .014, IRON, 5, shadow=False); return [lantern(M, (.62, 1.52, 0), .26, None, 0, .04)]


def cleat_post(M, c=(0, 0, 0), yaw=0, name="cleat", gear="plank", h=1.18):
    """渡り板のつな: a post with a lever and a coil, a white and jade pennant and a small lantern: here the plank of the ship is drawn in."""
    with Put(M, c, yaw):
        M.lathe("wood", (0, -.05, 0), [(0, .085), (h, .070)], tone(OAK, .05), 9); M.lathe("gold", (0, h - .06, 0), [(0, .085), (.03, .10), (.06, .05)], BRASS, 9, shadow=False); coil(M, (0, .34, 0), .115, 3); [M.lathe("paint", (0, y, 0), [(0, .080), (.10, .079)], t, 9, cap=(False, False), shadow=False) for y, t in ((.74, JADE), (.86, IVORY))]
        with Loose(M, name, (0, .62, .06), (0, 0, 1), "swing", turn=-78.0, gear=gear): M.beam("iron", (0, .62, .10), (.26, .98, .10), .035, .035, IRON * 1.2, up=(0, 0, 1), step=9); M.lathe("paint", (.26, .98, .10), [(-.05, .03), (0, .05), (.05, .03)], ROSE * 1.1, 8, shadow=False)
        M.tube("iron", [(0, h - .02, 0), (-.14, h + .08, 0), (-.26, h + .04, 0)], .012, IRON, 5, shadow=False); return [lantern(M, (-.26, h + .04, 0), .22, None, 1, .03)]


# --- the market ------------------------------------------------------------------------------------------------------------------------------------------------
def pile(M, c, size, tint, n=10, r_=.055, seed=0, squash=.92):
    """Fruit in a tray: a few round ones on top of a coloured heap."""
    r = np.random.default_rng(seed + 31); w, d = size; c = np.asarray(c, float); M.box("wood", c + UP * .035, (w, .07, d), tone(BOARD * .8, .06), bevel=.006, shadow=False); M.box("fabric", c + UP * .075, (w - .04, .05, d - .04), np.asarray(tint) * .72, bevel=.012, shadow=False); v, f = ICO[0]
    for i in range(n): p = c + np.array([r.uniform(-.5, .5) * (w - .10), .095 + r_ * .5, r.uniform(-.5, .5) * (d - .10)]); q = v * r_ * r.uniform(.85, 1.15) * [1, squash, 1]; M.add("fabric", q + p, v, q[:, [0, 2]], f, tone(tint, .10, .05), shadow=False)


STRIPES = dict(blue=(rgb("#4f8fae"), IVORY), ochre=(rgb("#d99a42"), IVORY), rose=(rgb("#b4533c"), IVORY), jade=(rgb("#2f9184"), IVORY), plain=(IVORY, IVORY * .96))


def awning(M, x0, x1, z0, z1, y0, y1, dye="blue", seed=0, n=None, valance=True, sway=.35):
    """日よけ: cloth in broad stripes from the back (z0, y0) down to the front (z1, y1), a scalloped edge in front."""
    A, B = STRIPES[dye]; n = n or max(4, int(round((x1 - x0) / .27))); e = np.linspace(x0, x1, n + 1); v = np.linspace(0, 1, 5)
    for k, (a, b) in enumerate(zip(e[:-1], e[1:])):
        P = np.array([[(x, y0 + (y1 - y0) * t - .06 * np.sin(np.pi * t), z0 + (z1 - z0) * t) for x in (a, b)] for t in v]); c = tone(A if k % 2 else B, .02, .006); M.sheet("fabric", P, c, np.repeat(np.sin(np.pi * v)[:, None] * sway, 2, 1), "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, double=True, exact=True, shadow=(P.reshape(-1, 3), [[i * 2, i * 2 + 1, i * 2 + 3] for i in range(4)] + [[i * 2, i * 2 + 3, i * 2 + 2] for i in range(4)]))
        if valance: m = (a + b) / 2; q = (b - a) / 2; t = np.linspace(0, np.pi, 6); V = np.concatenate([[(a, 0), (b, 0)], np.stack([m + np.cos(t) * q, -.10 - np.sin(t) * .07], 1)]); M.plate("fabric", south(0, y1, z1 + .005), V, 0, c * .96, g="cloth", mask=.25, exact=True, shadow=False)


def stall(M, w=1.9, d=1.35, dye="blue", ware="fruit", seed=0):
    """市場の露店: a counter under a striped cloth. The front looks along +z."""
    r = np.random.default_rng(seed + 3); hb, hf = 1.98, 1.62
    for x in (-w / 2 + .06, w / 2 - .06): M.beam("wood", (x, 0, -d / 2 + .05), (x, hb - .06, -d / 2 + .05), .065, .065, tone(OAK, .05), up=(0, 0, 1), step=9); M.beam("wood", (x, 0, d / 2 - .05), (x, hf - .02, d / 2 - .05), .060, .060, tone(OAK, .05), up=(0, 0, 1), step=9); M.beam("wood", (x, hb - .09, -d / 2 + .05), (x, hf - .09, d / 2 - .05), .040, .045, tone(OAK, .05), step=9)
    awning(M, -w / 2 - .06, w / 2 + .06, -d / 2 - .04, d / 2 + .16, hb + .02, hf + .01, dye, seed); M.beam("wood", (-w / 2, hf - .05, d / 2 - .05), (w / 2, hf - .05, d / 2 - .05), .040, .045, tone(OAK, .05), step=9)
    ct = .66; M.box("board", (0, ct / 2, d * .16), (w - .16, ct - .04, d * .46), tone(OLDWOOD * .95, .04), bevel=.01); n = int(w / .16); [M.box("board", (-w / 2 + .10 + (k + .5) * (w - .20) / n, ct / 2, d * .16 + d * .23 + .008), ((w - .20) / n - .012, ct - .06, .018), tone(BOARD, .10), bevel=.004, shadow=False, ga=1) for k in range(n)]; M.box("wood", (0, ct, d * .16), (w - .06, .05, d * .56), tone(OAK * 1.2, .04), bevel=.01, shadow=False)
    if ware == "fruit": cols = [rgb("#e88a2c"), rgb("#c93b2e"), rgb("#e6c23a"), rgb("#6f9a3a"), rgb("#7a4a72"), rgb("#e88a2c")]; m = int(w / .42); [pile(M, (-w / 2 + .10 + (k + .5) * (w - .2) / m, ct + .03 + .10 * (1 - j), d * .30 - j * .32), ((w - .24) / m, .29), cols[(k + 2 * j + seed) % 6], 9, .05, seed + k * 3 + j) for k in range(m) for j in range(2)]
    if ware == "fish":
        M.box("trim", (0, ct + .05, d * .18), (w - .14, .06, d * .52), tone(PALE * .98, .03), bevel=.012, shadow=False)
        for k in range(int(w / .13)): x = -w / 2 + .16 + k * .13 + r.uniform(-.01, .01); a = rx(-90) @ rz(r.uniform(-12, 12)); t = tone(rgb("#aebfc6") if k % 3 else rgb("#d08a78"), .08); L_ = r.uniform(.26, .34); V = np.array([(0, .5), (.17, .22), (.15, -.15), (.04, -.36), (.16, -.5), (-.16, -.5), (-.04, -.36), (-.15, -.15), (-.17, .22)]) * L_; Q = np.concatenate([np.concatenate([V, np.zeros((9, 1))], 1), [[0, .02, .045]]]) @ a.T + [x, ct + .085, d * .20 + .05 * (k % 2)]; M.add("paint", Q, np.repeat(unit(np.array([[0, 1.0, .15]])), 10, 0), Q[:, [0, 2]], [[j, (j + 1) % 9, 9] for j in range(9)], t, shadow=False)
    if ware == "jars": [amphora(M, (-w / 2 + .20 + k * .27, ct + .025, d * .16 + .10 * (k % 2)), .42 - .05 * (k % 3), seed + k, [rgb("#cf8054"), rgb("#3f8f86"), rgb("#e4d6b4"), rgb("#5a86a8")][k % 4]) for k in range(int((w - .2) / .27))]
    if ware == "cloth": cs = [JADE, ROSE, OCHRE, SKYBLUE, IVORY, rgb("#7a4a72")]; [M.lathe("fabric", (-w / 2 + .18 + k * .20, ct + .10, d * .16 - .28), [(0, .075), (.56, .075)], tone(cs[k % 6], .06), 9, rot=rx(90), shadow=False) for k in range(int((w - .2) / .20))]; [M.lathe("fabric", (-w / 2 + .28 + k * .20, ct + .23, d * .16 - .28), [(0, .070), (.54, .070)], tone(cs[(k + 2) % 6], .06), 9, rot=rx(90), shadow=False) for k in range(int((w - .4) / .20))]
    if ware == "spice": [sack(M, (-w / 2 + .20 + k * .30, ct + .02, d * .16 + .02), .32, 30 * k, seed + k, [rgb("#cfa14a"), rgb("#b4533c"), rgb("#8a6a3c"), rgb("#d9c79c")][k % 4]) for k in range(int((w - .2) / .30))]
    M.solid(-w / 2, 0, -d / 2 + .1, w / 2, ct, d / 2 - .1)
    crate(M, (-w / 2 + .28, 0, d / 2 + .02), (.40, .28, .32), 6, seed + 2) if seed % 2 == 0 else amphora(M, (w / 2 - .22, 0, d / 2 + .02), .50, seed)


def flower_bed(M, w=1.9, d=.9, seed=0, h=.34):
    """花壇: a low kerb of pale stone, one colour of flower in each, laurel at the back."""
    r = np.random.default_rng(seed + 8)
    for x, z, a, b in ((0, d / 2 - .07, w, .14), (0, -d / 2 + .07, w, .14), (-w / 2 + .07, 0, .14, d - .28), (w / 2 - .07, 0, .14, d - .28)): along = a > b; L = a if along else b; n = max(1, int(round(L / .62))); [M.box("trim", (x + ((k + .5) / n - .5) * L * along, h / 2, z + ((k + .5) / n - .5) * L * (not along)), (L / n - .008 if along else a, h, b if along else L / n - .008), tone(PALE, .05), bevel=.022, jit=.004, chip=.1) for k in range(n)]
    M.box("soil", (0, h * .72, 0), (w - .2, .04, d - .2), rgb("#6d553b"), bevel=0, shadow=False); m = int(w / .30)
    for k in range(m): x = -w / 2 + .22 + k * (w - .44) / max(m - 1, 1); tuft(M, (x, h * .74 + .16, .14 * d + r.uniform(-.03, .03)), (.46, .40, .46), "box", WHITE_, 8, (.30, .44), roll=20, r=r, sway=.06); tuft(M, (x + .06, h * .74 + .22, -.22 * d), (.44, .52, .44), "hedge", WHITE_ * [.86, .95, .84], 8, (.28, .42), r=r, sway=.05)
    M.solid(-w / 2, 0, -d / 2, w / 2, h, d / 2)


def salt_pile(M, c=(0, 0, 0), s=1.0, seed=0):
    """塩山: a cone of raw salt, a rake leaning on it."""
    r = np.random.default_rng(seed + 12); n, m = 9, 18; a = np.linspace(0, 2 * np.pi, m + 1); t = np.linspace(0, 1, n); c = np.asarray(c, float); R = .92 * (1 - t) ** .92; D = np.stack([np.cos(a)[None] * R[:, None], np.repeat(t[:, None] * .86, m + 1, 1), np.sin(a)[None] * R[:, None]], -1); k = 1 + .14 * (fbm(D * 3.1 + seed * 2.3, 3) - .5); P = c + D * k[..., None] * s; M.sheet("plaster", P, SALT * (.90 + .12 * fbm(P * 5, 2, seed))[..., None], flip=np.cross(P[2, 1] - P[2, 0], P[3, 0] - P[2, 0])[1] < 0, shadow=(P.reshape(-1, 3), [[i * (m + 1) + j, i * (m + 1) + j + 1, i * (m + 1) + m + 2 + j] for i in range(n - 1) for j in range(m)]))
    if s > .7: M.beam("wood", c + np.array([.62, 0, .46]) * s, c + np.array([-.02, 1.10, .22]) * s, .035, .035, tone(OLDWOOD, .06), step=9); M.box("wood", c + np.array([-.02, 1.12, .22]) * s, (.42, .05, .05), tone(OLDWOOD, .06), rz(12), bevel=.008)


def buoy(M, c=(0, 0, 0), s=1.0, tint=ROSE): c = np.asarray(c, float); M.lathe("paint", c, np.array([(-.22, .06), (-.10, .24), (.06, .26), (.22, .16)]) * s, tone(tint, .04), 12); M.lathe("paint", c, np.array([(.20, .16), (.30, .15), (.34, .05), (.72, .035)]) * s, tone(IVORY, .03), 10); M.plate("paint", south(c[0], c[1] + .74 * s, c[2]), star8(.11 * s), .02, tint, -.01, back=True, shadow=False)
