"""What stands about in a town of Leordia: street lamps, fire baskets, wattle fences, a hay wagon, wells, jetties, the green banners of the
linden, and the things a battle map asks for: a locked door, chests that open, the sign of a house where somebody is at home.
All at the size it has beside a figure one metre tall."""
import numpy as np
from arch import *
from trees import *

GLASS = [rgb("#ffc46b"), rgb("#ffb24e"), rgb("#ffd488")]
HAY, STRAW, ROPE = rgb("#d2ac58"), rgb("#c79c4c"), rgb("#b99a68")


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


# --- the arms of the house ---------------------------------------------------------------------------------------------------------------------
def linden_leaf(): return np.array([(0, -.46), (.035, -.30), (.16, -.34), (.33, -.24), (.40, -.04), (.34, .17), (.20, .34), (.07, .47), (0, .62), (-.07, .47), (-.20, .34), (-.34, .17), (-.40, -.04), (-.33, -.24), (-.16, -.34), (-.035, -.30)])


def arms(w):
    """家紋: a rooted linden in ivory between two ears of golden wheat, as cut-out shapes for a cloth of width w. -> [(shape, ivory or gold)]"""
    out = []; a = np.linspace(0, 2 * np.pi, 19)[:-1]; lob = lambda x, y, r: np.stack([x + np.cos(a) * r * (1 + .10 * np.cos(a * 6)), y + np.sin(a) * r * (1 + .10 * np.cos(a * 6))], 1)
    for x, y, r in ((0, .30, .125), (-.12, .20, .11), (.12, .20, .11), (-.155, .07, .095), (.155, .07, .095), (0, .13, .13)): out.append((lob(x, y, r), IVORY))
    out.append((np.array([(-.030, .06), (.030, .06), (.034, -.16), (.10, -.25), (.17, -.27), (.09, -.30), (.05, -.27), (.035, -.36), (0, -.42), (-.035, -.36), (-.05, -.27), (-.09, -.30), (-.17, -.27), (-.10, -.25), (-.034, -.16)]), IVORY))
    for s in (-1, 1):
        out.append((np.array([(s * .16, -.36), (s * .175, -.37), (s * .315, -.10), (s * .335, .16), (s * .320, .16), (s * .300, -.09)]), GOLD))
        for k in range(5): y = -.03 + k * .072; x = s * (.318 + .006 * k); [out.append((np.array([(x, y - .03), (x + d * .052, y + .012), (x + d * .044, y + .056), (x, y + .025)]), GOLD)) for d in (-1, 1)]
        out.append((np.array([(s * .325, .32), (s * .355, .37), (s * .348, .43), (s * .322, .37)]), GOLD))
    return [(P * w, c) for P, c in out]


def small_arms(w): return [(linden_leaf() * w * .58 + [-.05 * w, .05 * w], IVORY), (np.array([(-.010, -.40), (.008, -.40), (.008, .56), (-.010, .56)]) * w * .55 + [-.05 * w, .05 * w], GREEN)] + [(np.array([(0, 0), (d * .06, .05), (d * .05, .10), (0, .06)]) * w + [.27 * w + .02 * w * k, (-.12 + k * .075) * w], GOLD) for k in range(5) for d in (-1, 1)] + [(np.array([(.16, -.42), (.18, -.42), (.285, -.10), (.265, -.10)]) * w, GOLD)]


def banner(M, fr, s, y, w=.62, h=2.0, tint=GREEN, d=.10, sway=.6, emblem="arms", rod=True, tails=True):
    """A cloth in Lindenau green with a hem of gold: the rooted linden, or the plain leaf with one ear."""
    n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); Y = Y - (np.abs(v[:, None] - 1) < 1e-6) * ((.20 * w * (1 - np.abs(u[None]) * 2)) if tails else 0); D = d + .022 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1); i = np.arange(n - 1)[:, None] * 5; j = np.arange(4)[None]; q = i + j; F = np.concatenate([np.stack([q, q + 1, q + 6], -1).reshape(-1, 3), np.stack([q, q + 6, q + 5], -1).reshape(-1, 3)]); m = lambda k: float(np.clip(k, 0, 1) ** 1.4 * sway * .7)
    M.sheet("fabric", P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), F))
    for sg in (-1, 1):                                                           # a border in gold
        X = np.stack([s + sg * w * .5 + 0 * v, s + sg * w * .435 + 0 * v], 1); B = fr(X, y - v[:, None] * h, d + .026 * np.sin(v[:, None] * 5 + (X - s) / w * 3) + .012); M.sheet("fabric", B, GOLD, (v[:, None] ** 1.4 * np.ones(2)) * sway * .7, "cloth", flip=np.cross(B[0, 1] - B[0, 0], B[1, 0] - B[0, 0]) @ fr.out > 0, exact=True, shadow=False)
    if emblem: k = .44 if emblem == "arms" else .40; [M.plate("fabric", fr, P_ + [s, y - h * k], .0, c, d + .040, g="cloth", mask=m(k), exact=True, shadow=False) for P_, c in (arms(w * 1.12) if emblem == "arms" else small_arms(w * 1.05))]
    if rod: M.beam("wood", fr(s - w * .60, y + .02, d), fr(s + w * .60, y + .02, d), .036, .036, OAK); [M.lathe("gold", fr(s + q * w * .60, y + .02, d), [(-.035, .012), (0, .034), (.035, .010)], BRASS, 7, shadow=False) for q in (-1, 1)]


def pole_banner(M, c, h=3.1, w=.62, L=1.75, yaw=0.0, seed=0):
    """深緑旗: a stone foot, a tall pole with a gilded leaf, the cloth on a cross-bar."""
    with Put(M, c, yaw): M.box("trim", (0, .08, 0), (.36, .20, .36), tone(PALE, .05), bevel=.03, jit=.008); M.lathe("trim", (0, .18, 0), [(0, .13), (.08, .10)], tone(PALE, .05), 10, shadow=False); M.lathe("wood", (0, .1, 0), [(0, .042), (h - .1, .030)], tone(OAK, .05), 8); banner(M, south(0, 0, 0), 0, h - .22, w, L, d=.055); M.plate("gold", south(0, 0, 0), linden_leaf() * .24 + [0, h + .13], .022, GOLD, -.011, back=True, shadow=False); M.lathe("gold", (0, h - .02, 0), [(0, .036), (.03, .05), (.06, .02)], BRASS, 8, shadow=False)


# --- light -----------------------------------------------------------------------------------------------------------------------------------------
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
        M.lathe("trim", (0, -.04, 0), [(0, .20), (.10, .20), (.14, .155), (.30, .135), (.34, .16), (.40, .115)], tone(PALE, .04), 8, g=g, sharp=True); M.lathe("paint", (0, .34, 0), [(0, .062), (.06, .068), (.10, .050), (h - .92, .040), (h - .86, .058), (h - .80, .040), (h - .34, .034)], tone(GREEN * .95, .04), 8, g=g); M.plate("gold", south(0, 0, 0), linden_leaf() * .15 + [0, h + .13], .018, GOLD, -.009, back=True, g=g, shadow=False); M.lathe("gold", (0, h - .02, 0), [(0, .046), (.04, .055), (.07, .02)], BRASS, 8, g=g, shadow=False)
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


# --- fences ------------------------------------------------------------------------------------------------------------------------------------------
def line(a, b, ground): a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm((b - a)[[0, 2]]); return a, b, L, (b - a) / L, (lambda s: (lambda p: np.array([p[0], p[1] if ground is None else ground(p), p[2]]))(a + (b - a) / L * s))


def wattle(M, a, b, seed=0, h=.66, ground=None):
    """編み垣: hazel rods woven round stakes, the garden fence of the villages."""
    a, b, L, d, at = line(a, b, ground); r = np.random.default_rng(seed + 50); sd = unit(np.cross(UP, d)); n = max(2, int(round(L / .36)) + 1)
    for i in range(n): p = at(L * i / (n - 1)); M.lathe("bark", p - UP * .08, [(0, .026), (h * r.uniform(1.06, 1.24) + .08, .018)], tone(OLDWOOD * .78, .12), 5)
    m = int(h / .052); s = np.linspace(-.06, L + .06, n * 2 + 1)
    for k in range(m): y = .05 + k * h * .94 / m; q = np.array([at(np.clip(t, 0, L)) for t in s]); w = np.sin(np.pi * (s / L * (n - 1) + .5 + k % 2)) * .034; M.tube("bark", q + UP * (y + r.normal(0, .006, len(s)))[:, None] + sd * w[:, None], .021 * r.uniform(.8, 1.2), tone(rgb("#9b7b54"), .16, .04), 4, shadow=False)
    p, q = at(0), at(L); M.cast(np.array([p, q, q + UP * h * .95, p + UP * h * .95]), [[0, 1, 2], [0, 2, 3]], hides=False)


def rail_fence(M, a, b, seed=0, h=.72, ground=None, g=None):
    """牧柵: split posts, two rails let into them."""
    a, b, L, d, at = line(a, b, ground); r = np.random.default_rng(seed + 51); n = max(2, int(round(L / 1.25)) + 1); P = [at(L * i / (n - 1)) for i in range(n)]
    for p in P: M.beam("wood", p - UP * .12, p + UP * h * r.uniform(1.02, 1.14), .105, .085, tone(OLDWOOD, .10), up=d, step=9, g=g)
    for p, q in zip(P[:-1], P[1:]): [M.beam("wood", p - d * .10 + UP * (h * y + r.normal(0, .012)), q + d * .10 + UP * (h * y + r.normal(0, .012)), .040, .080, tone(OLDWOOD, .13), step=9, bend=.012, g=g) for y in (.46, .86)]


def field_gate(M, c, yaw=0, w=1.5, h=.86):
    """A gate between two fields: five bars and a brace."""
    with Put(M, c, yaw):
        for x in (-w / 2 - .07, w / 2 + .07): M.beam("wood", (x, -.1, 0), (x, h + .20, 0), .13, .12, tone(OAK * 1.15, .06), up=(0, 0, 1), step=9)
        for k in range(4): M.beam("wood", (-w / 2, .16 + k * h * .235, 0), (w / 2, .16 + k * h * .235, 0), .035, .075, tone(OLDWOOD, .08), step=9)
        M.beam("wood", (-w / 2 + .02, .12, .03), (w / 2 - .02, .16 + h * .70, .03), .030, .070, tone(OLDWOOD, .08), step=9); [M.beam("wood", (x, .08, 0), (x, h, 0), .045, .07, tone(OLDWOOD, .08), up=(0, 0, 1), step=9) for x in (-w / 2 + .03, w / 2 - .03)]; [M.box("iron", (-w / 2 - .02, y, .035), (.20, .045, .02), IRON, bevel=.005, shadow=False) for y in (.17, .16 + h * .705)]


# --- hay, wagon -----------------------------------------------------------------------------------------------------------------------------------------
def heap(M, c, size, seed=0, tint=HAY, kind="hay", n=9, seg=16, shaggy=.10):
    """A mound of hay: round, uneven, wisps that stand out of it."""
    r = np.random.default_rng(seed + 30); a = np.linspace(0, 2 * np.pi, seg + 1); t = np.linspace(0, 1, n); q = np.cos(t * np.pi / 2) ** .62; y = np.sin(t * np.pi / 2) ** .9; c = np.asarray(c, float); s = np.asarray(size, float); D = np.stack([np.cos(a)[None] * q[:, None], np.repeat(y[:, None], seg + 1, 1), np.sin(a)[None] * q[:, None]], -1); k = 1 + shaggy * 2 * (fbm(D * 2.2 + seed * 1.7, 3) - .5); P = c + D * k[..., None] * s * [.5, 1, .5]; T = np.asarray(tint) * (.72 + .42 * y)[:, None, None] * (.86 + .28 * fbm(D * 5 + seed, 2))[..., None]
    M.sheet(kind, P, np.clip(T * (.80 + .42 * fbm(P * 3.1 + seed, 2, 5))[..., None], 0, 1), uv=np.stack([P @ RIGHT * .92 + .22 * fbm(P * 1.6 + seed, 2, 3), P @ BACK * .62 - P[..., 1] * .92 + .22 * fbm(P * 1.6 + seed, 2, 8)], -1), flip=np.cross(P[2, 1] - P[2, 0], P[3, 0] - P[2, 0])[1] < 0, shadow=(P.reshape(-1, 3), [[i * (seg + 1) + j, i * (seg + 1) + j + 1, i * (seg + 1) + seg + 2 + j] for i in range(n - 1) for j in range(seg)]))
    m = int(150 * max(s)); u = r.uniform(0, 6.28, m); v = r.uniform(.02, .95, m); e = np.stack([np.cos(u) * np.cos(v * 1.5), np.sin(v * 1.5), np.sin(u) * np.cos(v * 1.5)], 1); see = e @ BACK > -.2; e = e[see]; m = len(e); p = c + e * s * [.5, 1, .5] * r.uniform(1.0, 1.10, (m, 1)); U = unit(e * .5 + r.normal(0, .7, (m, 3))); R0 = unit(np.cross(U, BACK) + 1e-6); z = r.uniform(.26, .46, m); from_ = cell("stubble", r.integers(0, 5, m)); M.cards(p, unit(e + UP * .4), R0, U, np.stack([z, z * .9], 1), from_, WHITE_ * 1.02 * r.uniform(.85, 1.12, (m, 1)), .05, "sprig")


def haystack(M, c, s=1.0, seed=0):
    """干し草の山: built round a pole, a cap of thatch against the rain, a ladder of rope over it."""
    c = np.asarray(c, float); M.lathe("hay", c - UP * .05, np.array([(0, .78), (.25, .86), (.75, .88), (1.15, .74)]) * s, tone(HAY, .04), 18, cap=(False, False), wob=.07); M.lathe("thatch", c, np.array([(1.02, .92), (1.10, .90), (1.40, .62), (1.78, .30), (2.05, .09)]) * s, tone(rgb("#b99554"), .05), 18, wob=.05); M.lathe("wood", c + UP * 1.98 * s, [(0, .035), (.42 * s, .024)], tone(OLDWOOD, .06), 6)
    for k in range(4): a = k * 1.571 + .5; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("straw", [c + UP * 2.04 * s, c + d * .33 * s + UP * 1.80 * s, c + d * .66 * s + UP * 1.40 * s, c + d * .93 * s + UP * 1.05 * s, c + d * .94 * s + UP * .82 * s], .011, ROPE, 4, shadow=False); M.rock(c + d * .95 * s + UP * .78 * s, (.12, .14, .12), tone(STONE, .08), sub=1)
    heap(M, c + np.array([-.62, -.06, .58]) * s, np.array([.9, .34, .7]) * s, seed + 3)


def wheel(M, z, r=.40, tint=OAK, y=None, x=0.0, w=.07, spokes=10):
    """A cartwheel in the plane of x and y."""
    y = r if y is None else y; a = np.linspace(0, 2 * np.pi, 21); f = Frame((x, y, z), (1, 0, 0))
    for k in range(10): b = a[2 * k:2 * k + 3]; M.plate("wood", f, np.concatenate([np.stack([np.cos(b), np.sin(b)], 1) * r, np.stack([np.cos(b), np.sin(b)], 1)[::-1] * (r - .080)]), w, tone(tint * 1.15, .07), -w / 2, back=True, shadow=False)
    M.lathe("iron", (x, y, z), [(-w / 2 - .002, r + .010), (w / 2 + .002, r + .010)], IRON * 1.2, 20, rot=rx(90), cap=(False, False), shadow=False); M.lathe("iron", (x, y, z), [(-w / 2 - .002, r + .010), (-w / 2 - .002, r - .012)], IRON * 1.2, 20, rot=rx(90), cap=(False, False), shadow=False); M.lathe("iron", (x, y, z), [(w / 2 + .002, r - .012), (w / 2 + .002, r + .010)], IRON * 1.2, 20, rot=rx(90), cap=(False, False), shadow=False)
    for k in range(spokes): b = k * 2 * np.pi / spokes; d = np.array([np.cos(b), np.sin(b), 0]); M.beam("wood", np.array([x, y, z]) + d * .06, np.array([x, y, z]) + d * (r - .07), .034, .042, tone(tint * 1.2, .06), up=(0, 0, 1), step=9)
    M.lathe("wood", (x, y, z), [(-.10, .055), (-.05, .085), (.05, .085), (.10, .055)], tone(tint, .05), 9, rot=rx(90)); M.lathe("iron", (x, y, z), [(.09, .050), (.13, .040), (.135, .01)], IRON, 8, rot=rx(90), shadow=False); M.cast(*(lambda n: (np.concatenate([np.stack([x + np.cos(np.arange(n) * 6.2832 / n) * r, y + np.sin(np.arange(n) * 6.2832 / n) * r, np.zeros(n) + z], 1), [[x, y, z]]]), [[i, (i + 1) % n, n] for i in range(n)]))(10), hides=False)


def hay_wagon(M, c, yaw=0, seed=0, load=True, L=2.3, w=1.0):
    """荷車: the long ladder wagon that brings in the harvest, four wheels, sides like ladders, hay up to the sky."""
    with Put(M, c, yaw):
        for x, r_ in ((-L * .31, .34), (L * .30, .42)): [wheel(M, z, r_, x=x) for z in (-w / 2 + .02, w / 2 - .02)]; M.beam("wood", (x, r_, -w / 2), (x, r_, w / 2), .07, .08, tone(OAK, .05), step=9); M.beam("wood", (x, r_, 0), (x, .54, 0), .10, .10, tone(OAK, .05), up=(0, 0, 1), step=9)
        M.beam("wood", (-L / 2 - .05, .56, 0), (L / 2 + .05, .56, 0), .09, .09, tone(OAK, .05)); [M.box("wood", (0, .62, z), (L * .96, .035, .15), tone(OLDWOOD, .10), bevel=.006) for z in np.linspace(-.24, .24, 4)]; M.solid(-L / 2, .55, -.32, L / 2, .66, .32)
        for sg in (-1, 1):
            q = lambda x, t: np.array([x, .62 + t * .56, sg * (.30 + t * .24)])
            for t in (.04, .98): M.beam("wood", q(-L / 2 - .10, t), q(L / 2 + .10, t), .050, .060, tone(OAK * 1.2, .06))
            for x in np.linspace(-L / 2 + .04, L / 2 - .04, 11): M.beam("wood", q(x, 0), q(x, 1.06), .028, .028, tone(OLDWOOD, .10), up=(1, 0, 0), step=9)
        for z in (-.18, .18): M.beam("wood", (-L / 2 - .02, .50, z), (-L / 2 - 1.10, .14, z * .4), .045, .055, tone(OAK, .06), step=9)
        M.beam("wood", (-L / 2 - 1.02, .17, -.30), (-L / 2 - 1.02, .17, .30), .045, .045, tone(OAK, .06), step=9)
        if load: heap(M, (0, .68, 0), (L * 1.10, .92, 1.18), seed, n=10, seg=20, shaggy=.08); M.beam("wood", (-L / 2 - .05, 1.54, .0), (L / 2 + .15, 1.60, .02), .05, .05, tone(OLDWOOD, .08), bend=-.06); [rope(M, (x, 1.56, 0), (x + s_, 1.16, .52), -.10, .012) for x, s_ in ((-.7, -.2), (.6, .2))]


# --- water ----------------------------------------------------------------------------------------------------------------------------------------------
def well(M, c, seed=0, g=None):
    """井戸: a round kerb of dressed stone, two posts, a windlass and a little roof of tiles."""
    with Put(M, c):
        dr = Drum((0, 0, 0), .42); wall(M, dr, -np.pi * .42 * .62 - .30, np.pi * .42 * .62, 0, .58, course=.19, brick=.27, seed=seed + 3, spread=.13, bulge=.02); M.solid(-.32, 0, -.32, .32, .56, .32); a = np.linspace(0, 2 * np.pi, 11)
        for p, q in zip(a[:-1], a[1:]): t = np.linspace(p + .015, q - .015, 3); o, i_ = np.stack([np.cos(t) * .50, 0 * t, np.sin(t) * .50], 1), np.stack([np.cos(t) * .31, 0 * t, np.sin(t) * .31], 1); c_ = tone(PALE, .05); P = np.concatenate([o, i_]) + UP * .68; M.add("trim", P, np.repeat(UP[None], 6, 0), P[:, [0, 2]], [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4]], c_, shadow=False); [M.add("trim", np.concatenate([e + UP * .57, e + UP * .68]), np.tile(unit(e) * sg, (2, 1)), np.stack([np.tile(t * .5, 2), np.repeat([0, .11], 3)], 1), [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4]], c_ * .92, shadow=False) for e, sg in ((o, 1), (i_, -1))]
        M.lathe("stone", (0, .28, 0), [(0, .31), (.30, .31)], DARKSTONE * .45, 14, cap=(False, False), shadow=False); M.add("paint", np.array([[np.cos(q) * .31, .30, np.sin(q) * .31] for q in a[:-1]]), np.repeat(UP[None], 10, 0), np.zeros((10, 2)), [[0, i, i + 1] for i in range(1, 9)], rgb("#1c3236"), shadow=False)
        for x in (-.44, .44): M.beam("wood", (x, .10, 0), (x, 1.62, 0), .10, .10, tone(OAK, .05), up=(0, 0, 1)); [M.beam("wood", (x, 1.26, 0), (x, 1.55, z), .055, .055, tone(OAK, .05), up=(1, 0, 0), step=9) for z in (-.30, .30)]
        M.lathe("wood", (-.40, 1.14, 0), [(0, .065), (.80, .065)], tone(OLDWOOD, .05), 9, rot=rz(-90)); [M.lathe("straw", (-.12 + q * .05, 1.14, 0), [(0, .075), (.045, .075)], ROPE, 8, rot=rz(-90), cap=(False, False), shadow=False) for q in range(5)]; M.tube("iron", [(.44, 1.14, 0), (.56, 1.14, 0), (.56, 1.14, .16), (.66, 1.14, .16)], .014, IRON, 5, shadow=False); M.tube("straw", [(0, 1.08, .06), (0, .92, .06)], .010, ROPE, 4, shadow=False)
        M.lathe("wood", (0, .64, .06), [(0, .085), (.20, .11)], tone(OLDWOOD, .05), 9, cap=(True, False)); [M.lathe("iron", (0, .64, .06), [(y, .09 + y * .12), (y + .02, .092 + y * .12)], IRON, 9, cap=(False, False), shadow=False) for y in (.03, .15)]; M.tube("iron", [(-.105, .84, .06), (0, .94, .06), (.105, .84, .06)], .007, IRON, 4, shadow=False)
        roof(M, (-.62, 1.98, 0), (.62, 1.98, 0), .50, .42, seed=seed + 1, sag=0); roof_body(M, (-.62, 1.98, 0), (.62, 1.98, 0), .50, .42)


def rowboat(M, c, yaw=0, seed=0, L=2.3, w=.86, tint=GREEN):
    """川舟: a flat river boat with two thwarts, its oars laid in."""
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
    """船着き場: piles, two beams, planks across, a ring of rope on the last post."""
    X = np.linspace(x0 + .12, x1 - .12, 2 if along == "z" else max(2, int((x1 - x0) / 1.1) + 1)); Z = np.linspace(z0 + .12, z1 - .12, 2 if along == "x" else max(2, int((z1 - z0) / 1.1) + 1))
    for x in X:
        for z in Z: M.lathe("bark", (x, foot, z), [(0, .085), (y - foot + (.36 if (z == Z[-1] or along == "x") and (x == X[0] or along == "z") else -.05), .072)], tone(OAK * 1.1, .06), 8)
    [M.beam("wood", (x, y - .13, z0), (x, y - .13, z1), .09, .12, tone(OAK, .05)) for x in X] if along == "z" else [M.beam("wood", (x0, y - .13, z), (x1, y - .13, z), .09, .12, tone(OAK, .05)) for z in Z]
    deck(M, x0, x1, z0, z1, y, "x" if along == "z" else "z", .19, seed=seed); p = np.array([X[0], y + .16, Z[-1]]); [M.lathe("straw", p + UP * .035 * k, [(0, .082), (.018, .092), (.035, .082)], ROPE, 9, cap=(False, False), shadow=False) for k in range(3)]


def water_wheel(M, c, r=1.35, w=.70, n=16, tint=OLDWOOD):
    """水車: two rims, sixteen boards, turning about the z axis. c = hub."""
    c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, n + 1); f = lambda z: Frame(c + [0, 0, z], (1, 0, 0)); wet = tint * .62
    for z in (-w / 2, w / 2):
        for k in range(n):
            b = np.linspace(a[k], a[k + 1], 3); o = np.stack([np.cos(b), np.sin(b)], 1); M.plate("wood", f(z), np.concatenate([o * r, o[::-1] * (r - .19)]), .055, tone(tint * .82, .08), -.027, back=True, shadow=False)
        for k in range(8): d = np.array([np.cos(a[k * 2]), np.sin(a[k * 2]), 0]); M.beam("wood", c + d * .10 + [0, 0, z], c + d * (r - .12) + [0, 0, z], .060, .075, tone(tint * .9, .07), up=(0, 0, 1), step=9)
    for k in range(n): d = np.array([np.cos(a[k]), np.sin(a[k]), 0]); e = np.array([-d[1], d[0], 0]); M.box("wood", c + d * (r - .13), (.26, .030, w - .05), tone(wet, .10), np.stack([unit(d + e * .22), unit(e - d * .22), np.array([0, 0, 1.0])], 1), bevel=.006, ga=2)
    M.lathe("wood", c, [(-w / 2 - .30, .085), (w / 2 + .42, .085)], tone(OAK, .05), 10, rot=rx(90)); [M.lathe("iron", c, [(q - .02, .095), (q + .02, .095)], IRON, 10, rot=rx(90), cap=(False, False), shadow=False) for q in (-w / 2 - .10, w / 2 + .10)]


def sails(M, c, r=3.4, tilt=0.0, n=4, g="town", cloth_=IVORY):
    """The four sails of a windmill, turning about the z axis of the frame."""
    c = np.asarray(c, float)
    for k in range(n):
        a = k * 2 * np.pi / n + tilt; d = np.array([np.cos(a), np.sin(a), 0]); e = np.array([-d[1], d[0], 0]); M.beam("wood", c, c + d * r, .13, .12, tone(OAK, .05), up=(0, 0, 1), step=9, g=g); q = lambda s, t, z=0.0: c + d * s + e * t + [0, 0, z]
        for t in (.12, .72): M.beam("wood", q(r * .24, t), q(r * .98, t), .035, .05, tone(OLDWOOD, .06), up=(0, 0, 1), step=9, g=g)
        for s in np.linspace(r * .24, r * .98, 9): M.beam("wood", q(s, 0), q(s, .74), .03, .04, tone(OLDWOOD, .06), up=(0, 0, 1), step=9, g=g)
        P = np.array([[q(s, t, .035 + .05 * np.sin(np.pi * u)) for u, t in zip((0, .5, 1), (.10, .42, .73))] for s in np.linspace(r * .27, r * .95, 5)]); M.sheet("fabric", P, cloth_ * .96, g=g, double=True, flip=False, shadow=(P.reshape(-1, 3), [[i * 3 + j, i * 3 + j + 1, i * 3 + 4 + j] for i in range(4) for j in range(2)] + [[i * 3 + j, i * 3 + 4 + j, i * 3 + 3 + j] for i in range(4) for j in range(2)]))
    M.lathe("iron", c, [(-.10, .16), (.12, .16), (.20, .05)], IRON, 9, rot=rx(90), g=g, shadow=False)


# --- what a battle map asks for ------------------------------------------------------------------------------------------------------------------------------
def chest(M, c=(0, 0, 0), yaw=0.0, rich=False, w=.70, d=.46, h=.27, name="lid"):
    """宝箱: oak, iron straps, a rounded lid on hinges at the back, a lock of brass. rich: green paint and gilt corners (needs a key).
    The lid is a loose piece. The front looks along +z."""
    wood = GREEN * 1.05 if rich else rgb("#8a5f3a"); metal = GOLD if rich else rgb("#7d7f84"); kind = "paint" if rich else "wood"; mk = "gold" if rich else "iron"
    with Put(M, c, yaw):
        t = .035
        for z, s in ((d / 2 - t / 2, 1), (-d / 2 + t / 2, -1)): [M.box(kind, (0, .045 + h * (i + .5) / 2, z), (w - .01, h / 2 - .006, t), tone(wood, .08), bevel=.006) for i in range(2)]
        for x in (-w / 2 + t / 2, w / 2 - t / 2): [M.box(kind, (x, .045 + h * (i + .5) / 2, 0), (t, h / 2 - .006, d - .02), tone(wood * .94, .08), bevel=.006) for i in range(2)]
        M.box("wood", (0, .055, 0), (w - .04, .03, d - .04), OAK * .6, bevel=0); M.box("fabric", (0, .13, 0), (w - .08, .03, d - .08), rgb("#7c2f2a") if not rich else rgb("#a9863a"), bevel=.01, shadow=False); heap_ = [(-.16, .02), (.02, -.05), (.17, .04), (.08, .08), (-.06, .07)]
        [M.lathe("fabric", (x, .13, z), [(0, .11), (.03, .09), (.05, .02)], (rgb("#8f3a32") if not rich else rgb("#c19c48")) * (.9 + .08 * i), 9, shadow=False) for i, (x, z) in enumerate(heap_)]
        for x in (-w / 2 + .02, w / 2 - .02, -.17, .17): M.box(mk, (x, .045 + h / 2, d / 2 + .008), (.055 if abs(x) > .3 else .042, h + .01, .018), tone(metal, .04), bevel=.005, shadow=False)
        for z in (-d / 2 + .03, d / 2 - .01): M.box(mk, (-w / 2 - .006, .045 + h / 2, z), (.016, h + .01, .06), tone(metal, .04), bevel=.004, shadow=False)
        M.box(mk, (0, .055, d / 2 + .008), (w + .012, .045, .018), tone(metal, .04), bevel=.005, shadow=False); M.box(mk, (-w / 2 - .006, .055, 0), (.016, .045, d + .01), tone(metal, .04), bevel=.004, shadow=False); [M.box("wood", (x, .022, z), (.09, .045, .09), OAK, bevel=.01) for x in (-w / 2 + .06, w / 2 - .06) for z in (-d / 2 + .06, d / 2 - .06)]
        M.box("gold", (0, .045 + h - .055, d / 2 + .020), (.13, .13, .022), BRASS, bevel=.008, shadow=False); M.box("iron", (0, .045 + h - .070, d / 2 + .033), (.022, .050, .006), rgb("#15120f"), bevel=0, shadow=False); M.tube("iron", [(-w / 2 - .012, .24, -.07), (-w / 2 - .05, .19, -.06), (-w / 2 - .05, .19, .06), (-w / 2 - .012, .24, .07)], .011, metal * .9, 5, shadow=False); M.solid(-w / 2, .03, -d / 2, w / 2, .045 + h, d / 2)
        y0 = .045 + h
        with Loose(M, name, (0, y0, -d / 2 + .01), (1, 0, 0), "swing", turn=-108.0):
            a = np.linspace(0, np.pi, 9); prof = np.stack([np.cos(a) * d / 2, np.sin(a) * .165 + .035], 1); prof = np.concatenate([[[d / 2, 0]], prof, [[-d / 2, 0]]]); n = len(prof)
            for x0_, x1_, k, c0, kd in [(-w / 2, w / 2, 1.0, wood, kind)] + [(x - e / 2, x + e / 2, 1.05, metal, mk) for x, e in ((-w / 2 + .022, .056), (w / 2 - .022, .056), (-.17, .042), (.17, .042))]:
                Q = prof * [k, 1] + [0, .010 if k > 1 else 0]; P = np.array([[(x, y0 + y, z) for z, y in Q] for x in (x0_, x1_)]); T = np.asarray(c0) * (np.where(np.arange(n) % 2, .92, 1.06) if k == 1 else np.ones(n))[None, :, None] * np.ones((2, 1, 3)); nn = np.stack([0 * Q[:, 0], np.gradient(-Q[:, 0]) * 1.0, np.gradient(Q[:, 1])], 1); nn = unit(np.stack([0 * Q[:, 0], Q[:, 1] / .165, Q[:, 0] / (d / 2)], 1) + 1e-6); i = np.arange(n - 1); F = np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]); run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]); M.add(kd, P.reshape(-1, 3), np.tile(nn, (2, 1)), np.stack([np.repeat([x0_, x1_], n), np.tile(run, 2)], 1), F, np.clip(T.reshape(-1, 3), 0, 1), shadow=(P.reshape(-1, 3), F))
                [M.add(kd, P[e], np.repeat([[s, 0, 0]], n, 0), Q, [[0, j, j + 1] for j in range(1, n - 1)], np.asarray(c0) * .86, shadow=False) for e, s in ((0, -1.0), (1, 1.0))]
            q2 = prof * .93; P = np.array([[(x, y0 + y * .96 + .001, z) for z, y in q2] for x in (-w / 2 + .02, w / 2 - .02)]); i = np.arange(n - 1); M.add("wood", P.reshape(-1, 3), np.tile(-unit(np.stack([0 * q2[:, 0], q2[:, 1] / .165, q2[:, 0] / (d / 2)], 1) + 1e-6), (2, 1)), np.stack([np.repeat([0, w], n), np.tile(np.arange(n) * .05, 2)], 1), np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]), OAK * .75, shadow=False)
            M.box("gold", (0, y0 + .035, d / 2 + .020), (.10, .10, .022), BRASS, bevel=.008, shadow=False)


def iron_door(M, w=.94, h=1.46, name="leaf", lock=True, frame=True):
    """鍵つき扉: two layers of oak under iron bands, a round lock plate with a leaf, in a frame of stone. It opens inwards on its left hinge.
    The doorway lies in the plane z = 0, the front looks along +z."""
    if frame:
        for s in (-1, 1): [M.box("trim", (s * (w / 2 + .10), h * (k + .5) / 4, -.01), (.20 + .06 * (k % 2), h / 4 - .008, .26), tone(PALE, .05), bevel=.016, jit=.003) for k in range(4)]
        for k in range(5): a0, a1 = -.62 + k * .248, -.62 + (k + 1) * .248; q = lambda a, r: np.array([np.sin(a) * r, h - .78 + np.cos(a) * r]); M.plate("trim", south(0, 0, -.13), np.array([q(a0 + .008, .80), q(a1 - .008, .80), q(a1 - .008, 1.04), q(a0 + .008, 1.04)]), .27 + .02 * (k == 2), tone(PALE, .05), bevel=.012)
        M.box("trim", (0, -.02, .06), (w + .30, .08, .40), tone(PALE, .05), bevel=.015)
    with Loose(M, name, (-w / 2, 0, -.05), (0, 1, 0), "swing", turn=104.0):
        f = south(0, 0, -.05); a = np.linspace(-1, 1, 7); top = lambda x: h - .78 + np.sqrt(.80 ** 2 - x ** 2); n = 5
        for k in range(n):
            x0_, x1_ = -w / 2 + k * w / n + .004, -w / 2 + (k + 1) * w / n - .004; M.plate("wood", f, [(x0_, .02), (x1_, .02), (x1_, top(x1_) - .01), ((x0_ + x1_) / 2, top((x0_ + x1_) / 2) - .01), (x0_, top(x0_) - .01)], .055, tone(OAK * 1.25, .10), -.02, bevel=.006, back=True)
        for y in (.24, .74, 1.20):
            M.box("iron", (.0, y, .0), (w - .04, .085, .030), IRON * 1.05, bevel=.008, shadow=False); [M.lathe("iron", (x, y, .016), [(0, .022), (.012, .014)], IRON * 1.5, 7, rot=rx(90), shadow=False) for x in np.linspace(-w / 2 + .07, w / 2 - .07, 7)]
        if lock: M.lathe("gold", (w / 2 - .20, .74, .012), [(0, .115), (.018, .110), (.024, .02)], BRASS, 14, rot=rx(90), shadow=False); M.plate("iron", south(0, 0, 0), linden_leaf() * .15 + [w / 2 - .20, .755], .006, rgb("#6d4a24"), .037, shadow=False); M.box("iron", (w / 2 - .20, .725, .045), (.020, .050, .008), rgb("#120f0c"), bevel=0, shadow=False)
        M.lathe("iron", (w / 2 - .10, .92, .02), [(-.012, .060), (.012, .060)], IRON * 1.3, 12, rot=rx(90), cap=(False, False), shadow=False)
        M.cast([(-w / 2, 0, -.04), (w / 2, 0, -.04), (w / 2, h - .15, -.04), (0, h, -.04), (-w / 2, h - .15, -.04)], [[0, 1, 2], [0, 2, 3], [0, 3, 4]], hides=False)


def visit_sign(M, fr, s, y, lit=True, g=None):
    """訪問のしるし: a bracket of iron, a board with the golden leaf, a lantern under it: somebody is at home and opens the door."""
    M.box("iron", fr(s, y, .015), (.05, .26, .03), IRON, fr.m, bevel=.008, g=g, shadow=False); M.tube("iron", fr(np.zeros(3) + s, np.array([y + .08, y + .12, y + .12]), np.array([.02, .20, .74])), .015, IRON, 5, g=g, shadow=False); scroll(M, lambda a, b: fr(s + 0 * a, y + .01 + b, .14 + a), .085, 1.2, .010, g); q = Frame(fr(np.array(s), np.array(y), np.array(.48)), fr.out); a = np.linspace(0, 2 * np.pi, 17)[:-1]; e = np.stack([np.cos(a) * .215, np.sin(a) * .235], 1)
    for f_ in (q, Frame(q.o, -q.r)): M.plate("paint", f_, e + [0, -.20], .02, GREEN, 0, g=g, bevel=.006, shadow=False); M.plate("gold", f_, linden_leaf() * .30 + [0, -.215], .012, GOLD, .02, g=g, shadow=False)
    k = np.linspace(0, 2 * np.pi, 21); M.tube("gold", q(np.cos(k) * .215, np.sin(k) * .235 - .20, 0 * k), .014, BRASS, 5, g=g, shadow=False); [M.tube("iron", [q(np.array(x), np.array(.0), np.array(0.0)), q(np.array(x), np.array(.12), np.array(0.0))], .006, IRON, 3, g=g, shadow=False) for x in (-.09, .09)]
    return [lantern(M, fr(np.array(s), np.array(y + .10), np.array(.72)), .24, g, 1, .03)] if lit else []


# --- small things -----------------------------------------------------------------------------------------------------------------------------------------------
def bench(M, c, yaw=0, L=1.2, seed=0):
    with Put(M, c, yaw): M.box("board", (0, .30, 0), (L, .07, .30), tone(OLDWOOD, .06), bevel=.015); [M.box("trim", (x, .13, 0), (.14, .28, .24), tone(STONE, .06), bevel=.02) for x in (-L * .36, L * .36)]


def flour_sacks(M, c, yaw=0, seed=0):
    """Sacks with the mark of the mill, and a millstone that has done its work."""
    with Put(M, c, yaw):
        for i, (x, y, z, s, q) in enumerate(((0, 0, 0, .46, 10), (.38, 0, .06, .44, 60), (.18, .32, .02, .42, 100))): M.lathe("fabric", (x, y, z), np.array([(0, .34), (.05, .45), (.30, .50), (.55, .42), (.72, .22), (.78, .10), (.84, .12), (.96, .20), (.98, .06)]) * s, tone(IVORY * .92, .05), 12, squash=.86, wob=.12, rot=ry(q)); M.lathe("straw", np.array([x, y + .775 * s, z]), np.array([(0, .115), (.03, .135), (.06, .115)]) * s, GREEN, 9, cap=(False, False), shadow=False)
        M.lathe("rock", (-.52, .38, -.06), [(-.06, .38), (.06, .38)], tone(DARKSTONE, .05), 18, rot=rz(78)); M.lathe("stone", (-.525, .38, -.06), [(-.068, .08), (.068, .08)], DARKSTONE * .4, 9, rot=rz(78), shadow=False)


def flower_tub(M, c, s=.42, k=0): c = np.asarray(c, float); M.lathe("wood", c, np.array([(0, .40), (.10, .46), (.62, .50), (.66, .44)]) * s, tone(OLDWOOD, .07), 11, cap=(True, True)); [M.lathe("iron", c, np.array([(y, .47 + y * .06), (y + .06, .475 + y * .06)]) * s, IRON, 11, cap=(False, False), shadow=False) for y in (.12, .46)]; tuft(M, c + UP * s * .86, np.array([1.2, .7, 1.2]) * s, "box", WHITE_, 8, (s * .7, s * 1.0), roll=20, r=np.random.default_rng(k), sway=.08)


def steps_down(M, c, n=3, w=.9): c = np.asarray(c, float); [M.box("trim", c + [0, -.10 - .20 * i, .16 + .30 * i], (w, .12, .34), tone(PALE, .05), bevel=.02) for i in range(n)]
