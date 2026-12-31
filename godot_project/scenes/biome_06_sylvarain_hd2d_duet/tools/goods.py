"""What stands about in the forest realm: lamps with a crystal for a flame, lanterns of glass, banners with three golden leaves, leaf-shaped
boats, benches, arrows in their racks. All at the size it has beside a figure one metre tall. Small goods stay few: the wood itself is the furniture."""
import numpy as np
from arch import *
from trees import *

GLASS = [rgb("#ffe9b4"), rgb("#ffe3a0"), rgb("#fff0cc")]                      # lanterns of glass: the pale gold of light insects
CRYSTAL, FROST = rgb("#d6ecff"), rgb("#a9dcf6")                                # magic lamps: moonlight; the stones that call the ice
ROPE = rgb("#a79a78")
FIRES, LAMPS = [], []
# FIRES  position, energy, reach, size: baked into the lamp channel       LAMPS  position, strength, size: the glow one sees


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True): FIRES.append((np.asarray(p, float), e, reach, size)); LAMPS.append((np.asarray(p, float), e, size, "")) if halo else None
def lamps(ps, *a, **k): [lamp(p, *a, **k) for p in ps]


class Put:
    """with Put(M, c, yaw): everything inside is built round its own origin."""
    def __init__(self, M, c, yaw=0.0, s=1.0): self.M, self.R, self.t = M, ry(yaw) * s, np.asarray(c, float)
    def __enter__(self): self.was = self.M.at; self.M.at = (self.R, self.t) if self.was is None else (self.was[0] @ self.R, self.was[0] @ self.t + self.was[1]); return self
    def __exit__(self, *a): self.M.at = self.was


class Loose:
    """with Loose(M, "root_w", pivot, axis, kind): what is built inside moves on its own. pivot and axis in the frame of the moment.
    kind: swing (turns by `turn` degrees when its gear is moved), show (seen only while its gear is moved), hide (the other way round),
    float (rides on the water), ice, mist (their shaders follow the gear)."""
    def __init__(self, M, name, pivot=(0, 0, 0), axis=(0, 1, 0), kind="swing", **more): self.M, self.name, self.more = M, name, more; p, a = np.asarray(pivot, float), np.asarray(axis, float); self.rec = dict(pivot=p if M.at is None else M.at[0] @ p + M.at[1], axis=a if M.at is None else M.at[0] @ a, kind=kind, **more)
    def __enter__(self): self.was = self.M.tag; self.M.tag = "@" + self.name + "."; MOVES[self.name] = self.rec; return self
    def __exit__(self, *a): self.M.tag = self.was


def here(M, p): p = np.asarray(p, float); return p if M.at is None else M.at[0] @ p + M.at[1]


def rope(M, a, b, sag=.05, r=.010, g=None): t = np.linspace(0, 1, 8); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, ROPE, 4, g=g, shadow=False)


# --- three golden leaves: the mark of the realm -------------------------------------------------------------------------------------------------
def leaf_shape(l=1.0, w=.36, n=7): t = np.linspace(0, 1, n); x = np.sin(np.pi * t ** .85) * w * l / 2; return np.concatenate([np.stack([x, t * l], 1), np.stack([-x, t * l], 1)[::-1][1:-1]])
def leaves3(s=.5):
    out = []
    for a, l in ((0, 1.0), (52, .82), (-52, .82)): q = np.radians(a); P = leaf_shape(l * s, .42); out.append(P @ np.array([[np.cos(q), -np.sin(q)], [np.sin(q), np.cos(q)]]) + [0, -.36 * s])
    return out


def banner(M, fr, s, y, w=.62, h=2.0, tint=GREEN, d=.10, sway=.6, emblem=True, rod=True):
    """A cloth in deep green with a hem of pale gold, cut to a point like a leaf."""
    n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); Y = Y - v[:, None] ** 5 * .40 * w * (1 - np.abs(u[None]) * 2); D = d + .022 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1); i = np.arange(n - 1)[:, None] * 5; j = np.arange(4)[None]; q = i + j; F = np.concatenate([np.stack([q, q + 1, q + 6], -1).reshape(-1, 3), np.stack([q, q + 6, q + 5], -1).reshape(-1, 3)]); m = lambda k: float(np.clip(k, 0, 1) ** 1.4 * sway * .7)
    M.sheet("fabric", P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), F))
    for sg in (-1, 1): X = np.stack([s + sg * w * .5 + 0 * v, s + sg * w * .43 + 0 * v], 1); B = fr(X, y - v[:, None] * h - v[:, None] ** 5 * .4 * w * (1 - np.abs(X - s) / w * 2), d + .026 * np.sin(v[:, None] * 5 + (X - s) / w * 3) + .012); M.sheet("fabric", B, GOLD, (v[:, None] ** 1.4 * np.ones(2)) * sway * .7, "cloth", flip=np.cross(B[0, 1] - B[0, 0], B[1, 0] - B[0, 0]) @ fr.out > 0, exact=True, shadow=False)
    if emblem: [M.plate("fabric", fr, P_ + [s, y - h * .42], .0, GOLD * 1.05, d + .040, g="cloth", mask=m(.42), exact=True, shadow=False) for P_ in leaves3(w * .74)]
    if rod: M.tube("wood", [fr(s - w * .62, y + .01, d), fr(s, y + .05, d), fr(s + w * .62, y + .01, d)], .018, OAK, 6)


def pole_banner(M, c, h=3.0, w=.56, L=1.6, yaw=0.0, seed=0):
    """深緑の旗: a foot of stone, a pole that bends over like a young shoot, the cloth below it."""
    with Put(M, c, yaw): M.lathe("trim", (0, -.04, 0), [(0, .19), (.10, .19), (.16, .13), (.30, .10)], tone(PALE, .05), 10); t = np.linspace(0, 1, 9); P = np.stack([-.30 + .02 * t + .46 * t ** 5, .1 + (h - .1) * np.sin(t * 1.5) / np.sin(1.5), 0 * t], 1); M.tube("wood", P + [.30, 0, -.03], np.interp(t, [0, 1], [.040, .024]), tone(OAK, .05), 7); banner(M, south(.16, 0, 0), 0, h - .16, w, L, d=.03)


# --- lamps ----------------------------------------------------------------------------------------------------------------------------------------------
def crystal(M, c, h=.30, r=.075, tint=CRYSTAL, power=1.0, rot=None, g=None, seg=6): M.lathe("glow", c, [(-h * .42, .004), (-h * .10, r), (h * .16, r * .92), (h * .58, .004)], tint, seg, rot=rot, mask=power, g=g, sharp=True, shadow=False)


def crystal_lamp(M, c, h=2.0, yaw=0.0, two=False, g=None, power=1.0, tint=CRYSTAL):
    """結晶の魔法灯: a foot of silver stone, a stem that uncurls like a fern and holds a crystal between three golden leaves. Returns the crystals."""
    out = []
    with Put(M, c, yaw):
        M.lathe("trim", (0, -.05, 0), [(0, .20), (.10, .20), (.15, .15), (.30, .12), (.34, .15), (.40, .09)], tone(PALE, .04), 9, g=g, sharp=True); t = np.linspace(0, 1, 8)
        for sg in ((1, -1) if two else (1,)):
            a = np.linspace(0, 1, 15); q = np.clip((a - .5) / .5, 0, 1); x = sg * (.02 * a + .26 * (1 - np.cos(q * 2.7)) / 1.9); y = np.where(a < .5, .32 + (h - .62) * a * 2, h - .30 + .26 * np.sin(q * 2.7)); P = np.stack([x, y, 0 * a], 1); M.tube("trim", P, np.interp(a, [0, .5, 1], [.058, .036, .018]), tone(MOON, .03), 7, g=g); e = P[-1]; k = e - UP * .24; M.tube("gold", [e, k + UP * .19], .007, BRASS, 4, g=g, shadow=False); crystal(M, k, .34, .085, tint, power, g=g); out.append(here(M, k))
            for j in range(3): b = j * 2.094 + .5; w_ = np.array([np.cos(b), 0, np.sin(b)]); M.plate("gold", Frame(k + UP * .17, w_), leaf_shape(.20, .45) @ np.array([[.35, -.94], [.94, .35]]) * [1, 1], .008, GOLD, -.004, back=True, g=g, shadow=False)
    return out


def glass_lantern(M, p, s=.24, g=None, hue=0, chain=.10, power=1.0):
    """硝子灯: a drop of glass with a cap of bark-coloured bronze, hanging from p. Returns the flame."""
    p = np.asarray(p, float); c = p - UP * (chain + s * .62); M.tube("gold", [p, c + UP * s * .60], .006, BRASS, 4, g=g, shadow=False); M.lathe("glow", c, np.array([(-.50, .05), (-.34, .25), (-.05, .33), (.22, .24), (.34, .15)]) * s, GLASS[hue % 3], 8, mask=power, g=g, cap=(False, False), shadow=False); M.lathe("gold", c, np.array([(.32, .17), (.38, .30), (.48, .20), (.62, .03)]) * s, rgb("#7d7250"), 8, g=g, shadow=False); return here(M, c)


def crystals(M, c, s=1.0, seed=0, tint=CRYSTAL, power=.55, g=None, stone=True):
    """結晶の群れ: crystals grown out of a mossy rock."""
    r = np.random.default_rng(seed + 33); c = np.asarray(c, float); M.rock(c + UP * .06 * s, (.62 * s, .34 * s, .5 * s), tone(STONE * .9, .05), sub=2, cuts=6) if stone else None
    for i in range(7): a = i * 2.4 + seed; q = .17 * s * (i / 7) ** .5; lean_ = rz(-np.cos(a) * 26 * i / 7) @ rx(np.sin(a) * 26 * i / 7); crystal(M, c + np.array([np.cos(a) * q, .24 * s, np.sin(a) * q]), s * (.62 - .055 * i) * r.uniform(.85, 1.1), s * .075 * r.uniform(.8, 1.15), tint * r.uniform(.92, 1.05), power, lean_, g)
    return here(M, c + UP * .4 * s)


def ice_mark(M, c, yaw=0, h=.86, seed=0):
    """氷の標石: a leaning stone with a vein of blue crystal: from here the marsh can be frozen."""
    with Put(M, c, yaw): P = np.array([(-.19, -.10), (.20, -.10), (.17, h * .55), (.06, h), (-.10, h * .82), (-.20, h * .40)]); f = south(0, 0, -.10); M.plate("trim", f, P, .20, tone(PALE * .96, .04), bevel=.03); M.plate("glow", f, np.array([(-.02, .16), (.045, .30), (.02, .52), (.05, h * .84), (-.03, h * .62), (-.055, .34)]), .012, FROST, .195, mask=1.0, shadow=False); M.solid(-.19, 0, -.10, .19, h * .9, .10); crystal(M, (.20, .10, .13), .34, .055, FROST, .8, rz(-20)); crystal(M, (-.19, .06, .15), .24, .045, FROST, .8, rz(24)); M.rock((-.02, .0, .06), (.62, .16, .42), tone(MOSSY * .9, .06), sub=2, cuts=2, shadow=False)
    return [here(M, (.02, h * .5, .16))]


# --- wood and water ----------------------------------------------------------------------------------------------------------------------------------------
def bench(M, c, yaw=0, L=1.3, seed=0):
    """根の腰掛け: a plank with a round edge on two knees of root."""
    with Put(M, c, yaw): t = np.linspace(-1, 1, 9); M.bar("wood", np.stack([t * L / 2, .32 - .03 * t ** 2, .10 * (1 - t ** 2)], 1), .32, .07, tone(OLDWOOD, .06), bevel=.02); [gnarl(M, [(x * 1.12, -.06, .04), (x, .12, .06), (x * .94, .30, .08)], [.12, .085, .09], 7, seed + i, moss=.4) for i, x in enumerate((-L * .34, L * .34))]


def canoe(M, c=(0, 0, 0), yaw=0, L=2.5, w=.66, seed=0, tint=None):
    """木の葉舟: a boat shaped like a fallen leaf, both ends drawn up, a rib of pale wood inside, a paddle laid in."""
    tint = JADE * 1.15 if tint is None else tint
    with Put(M, c, yaw):
        n = 15; t = np.linspace(-1, 1, n); hw = w / 2 * (1 - np.abs(t) ** 2.4) + .012; top = .24 + .30 * np.abs(t) ** 3.2; keel = -.10 + .26 * np.abs(t) ** 3; a = np.linspace(-1, 1, 9); X = np.repeat(t[:, None] * L / 2, 9, 1); Z = hw[:, None] * np.sin(a * np.pi / 2)[None]; Y = keel[:, None] + (top - keel)[:, None] * (1 - np.cos(a * np.pi / 2))[None]; P = np.stack([X, Y, Z], -1); M.sheet("paint", P, tint, flip=True, shadow=(P.reshape(-1, 3), np.concatenate([[[i * 9 + j, i * 9 + j + 1, i * 9 + j + 10], [i * 9 + j, i * 9 + j + 10, i * 9 + j + 9]] for i in range(n - 1) for j in range(8)]))); M.sheet("wood", P * [.985, 1, .93] + [0, .025, 0], tone(BOARD, .04), flip=False, shadow=False)
        for s in (-1, 1): M.tube("wood", np.stack([t * L / 2 * 1.01, top + .01, s * hw], 1), .020, tone(IVORY * .86, .03), 6, shadow=False)
        for e in (-1, 1): k = np.linspace(0, 1, 7); M.tube("wood", np.stack([e * (L / 2 + .02 + .11 * np.sin(k * 2.6)), .50 + .20 * k ** .8 - .05 * k ** 4, 0 * k], 1), .022 * (1.2 - .6 * k), tone(IVORY * .86, .03), 6, shadow=False)
        [M.box("wood", (x, .16, 0), (.17, .035, w * .86), tone(BOARD, .06), bevel=.01, shadow=False) for x in (-.42, .40)]; M.tube("wood", [(-.75, .30, .12), (.75, .30, -.05)], .014, tone(OAK, .05), 5, shadow=False); M.plate("wood", Frame((.75, .30, -.05), (1, 0, -.1)), leaf_shape(.40, .40) @ np.array([[0, -1], [1, 0]]) * [-1, 1], .016, tone(OAK, .05), shadow=False)


def bow_rack(M, c=(0, 0, 0), yaw=0, seed=0):
    """弓立て: three long bows and a quiver of arrows against a low frame."""
    with Put(M, c, yaw):
        for x in (-.48, .48): M.tube("wood", [(x, 0, 0), (x * .96, .62, -.03), (x * 1.08, .84, -.06)], .030, tone(OAK, .05), 6)
        M.tube("wood", [(-.54, .62, -.02), (0, .66, -.02), (.54, .62, -.02)], .024, tone(OAK, .05), 6)
        for i, x in enumerate((-.32, -.05, .20)): t = np.linspace(0, 1, 11); M.tube("wood", np.stack([x + .035 * np.sin(t * 7), .02 + 1.22 * t, .13 - .15 * t + .11 * np.sin(np.pi * t)], 1), .013 + .008 * np.sin(np.pi * t), tone(rgb("#8a6a45"), .05), 5, shadow=False); M.tube("straw", [(x, .05, .13), (x, 1.21, -.02)], .003, IVORY, 3, shadow=False)
        M.lathe("paint", (.42, .02, .12), [(0, .07), (.44, .085)], JADE, 8, rot=rx(-10)); [M.tube("wood", [(.42 + a, .40, .06 + b), (.42 + a * 1.4, .72, .0 + b)], .006, BOARD, 3, shadow=False) for a, b in ((-.03, .0), (.03, .02), (0, -.03), (.02, .04))]; [M.plate("paint", south(.42 + a * 1.4, .64, .0 + b), leaf_shape(.13, .4), .004, IVORY, back=True, shadow=False) for a, b in ((-.03, .0), (.03, .02), (0, -.03), (.02, .04))]


def rail(M, pts, y=None, h=.56, seed=0, posts=1.0, g=None):
    """手すり: a rail of peeled boughs over leaning posts, along a line of points."""
    P = np.asarray(pts, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(2, int(round(d[-1] / posts)) + 1); s = np.linspace(0, d[-1], n); Q = np.stack([np.interp(s, d, P[:, i]) for i in range(3)], 1); r = np.random.default_rng(seed + 3)
    for q in Q: M.tube("wood", [q - UP * .10, q + UP * h * .6 + RIGHT * r.uniform(-.02, .02), q + UP * (h + .05)], [.040, .032, .028], tone(OLDWOOD, .06), 6, g=g)
    s = np.linspace(0, d[-1], max(5, n * 3)); T = np.stack([np.interp(s, d, P[:, i]) for i in range(3)], 1); [M.tube("wood", T + UP * (h * k + .025 * np.sin(s * 2.4 + k * 5))[:, None], w, tone(OLDWOOD * 1.06, .05), 6, g=g, shadow=False) for k, w in ((1.0, .026), (.52, .017))]


def pier(M, x0, x1, z0, z1, y=.06, foot=-1.2, seed=0, along="x"):
    """木道: posts of old wood, beams, planks laid across, all of the same silver grey."""
    X = np.linspace(x0 + .12, x1 - .12, max(2, int(round((x1 - x0) / 1.25)) + 1)); Z = np.linspace(z0 + .12, z1 - .12, max(2, int(round((z1 - z0) / 1.25)) + 1))
    for x in X:
        for z in Z:
            if z in (Z[0], Z[-1]) or x in (X[0], X[-1]): M.lathe("bark", (x, foot, z), [(0, .085), (y - foot + .03, .070)], tone(OAK * 1.1, .08), 7)
    if along == "x": [M.beam("wood", (x0, y - .14, z), (x1, y - .14, z), .10, .14, tone(OAK, .05), step=1.6) for z in Z]
    else: [M.beam("wood", (x, y - .14, z0), (x, y - .14, z1), .10, .14, tone(OAK, .05), step=1.6) for x in X]
    deck(M, x0, x1, z0, z1, y, "z" if along == "x" else "x", .205, base=DECK, seed=seed, thick=.055, g="world"); M.box("wood", ((x0 + x1) / 2, y - .075, (z0 + z1) / 2), (x1 - x0 - .04, .02, z1 - z0 - .04), OAK * .45, bevel=0, shadow=False)
