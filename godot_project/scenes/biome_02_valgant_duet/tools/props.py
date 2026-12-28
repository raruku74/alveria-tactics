"""Loose things of the fortress: crates, barrels, ingots, coal, racks, braziers, ballistae, carts, chests, trees."""
import numpy as np
from mason import *

IRON, DARK, RUST = rgb("#5E626B"), rgb("#3c3d44"), rgb("#8a5236")
WOOD, OLD, CHAR = rgb("#6b5140"), rgb("#7d6a58"), rgb("#3E322B")
BANNER, GOLD, BRASS = rgb("#A3222B"), rgb("#c79a45"), rgb("#a9803f")


def at(M, c, yaw=0):
    M.at = (ry(yaw), np.asarray(c, float))


def crate(M, c, s=.5, yaw=0, h=None, g="world", col=WOOD):
    h = h or s; at(M, c, yaw); t = tone(col, .14)
    M.box("wood", (0, h / 2, 0), (s * .92, h * .94, s * .92), t * .72, bevel=.01, drop="D", g=g)
    for k in range(3):
        for sx in (-1, 1): M.box("wood", (sx * s * .47, h * (.18 + .32 * k), 0), (.03, h * .29, s * .9), tone(t, .10), bevel=.01, g=g, drop="R" if sx < 0 else "L")
        for sz in (1,): M.box("wood", (0, h * (.18 + .32 * k), sz * s * .47), (s * .9, h * .29, .03), tone(t, .10), bevel=.01, g=g, drop="B")
        M.box("wood", (0, h + .005, s * (-.31 + .31 * k)), (s * .96, .03, s * .29), tone(t * 1.1, .10), bevel=.01, g=g, drop="D")
    for sx in (-1, 1):
        for sz in (-1, 1): M.box("iron", (sx * s * .47, h * .5, sz * s * .47), (.07, h * 1.02, .07), tone(DARK, .1), bevel=.015, g=g, mask=.5)
    M.at = None


def barrel(M, c, r=.20, h=.52, g="world", col=WOOD, lie=None, open_=False):
    rot = np.eye(3) if lie is None else ry(lie) @ rz(90); c = np.asarray(c, float); t = tone(col, .12)
    y = np.linspace(0, h, 7); prof = np.stack([y, r * (.82 + .20 * np.sin(np.pi * y / h))], 1)
    b = c if lie is None else c + np.array([0, r, 0]) + rot @ np.array([0, -h / 2, 0])
    M.lathe("wood", b, prof, t, 12, rot=rot, g=g, cap=(False, True))
    for f in (.16, .84): M.lathe("iron", b + rot @ np.array([0, h * f - .025, 0]), [(0, r * .955), (.05, r * .955)], tone(DARK * 1.1, .1), 12, rot=rot, g=g, cap=(False, False), mask=.6)
    if open_: M.lathe("coal", b + rot @ np.array([0, h - .03, 0]), [(0, r * .8), (.05, r * .55), (.07, .05)], rgb("#2b2726"), 10, rot=rot, g=g)


def ingots(M, c, n=(3, 3), yaw=0, g="world", hot=0.0):
    at(M, c, yaw); L, w, h = .42, .13, .09
    for k in range(3):
        m = n[0] + 1 - k
        for i in range(m):
            p = ((i - (m - 1) / 2) * (w + .02), h * (k + .5) + .01, R.uniform(-.02, .02))
            if k % 2: p = (p[2], p[1], p[0]); sz = (L, h, w)
            else: sz = (w, h, L)
            M.box("iron", p, sz, tone(IRON * 1.25, .12), ry(R.uniform(-3, 3)), bevel=.025, g=g, mask=R.uniform(.1, .7), drop="D" if k == 0 else "")
    M.at = None


def coal_heap(M, c, r=.6, h=.35, g="world", col="#4a4548", n=26):
    c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, 15)[:-1]
    M.lathe("coal", c, [(0, r), (h * .45, r * .72), (h * .8, r * .38), (h, .04)], rgb(col), 14, g=g, cap=(False, False), lobes=5, depth=.16, phase=R.uniform(0, 6))
    for _ in range(n):
        q = np.sqrt(R.random()) * r * 1.12; t = R.uniform(0, 6.28); y = max(0, h * (1 - q / r))
        M.rock(c + [q * np.cos(t), y + .02, q * np.sin(t)], R.uniform(.07, .17, 3), tone(rgb(col) * 1.2, .2), kind="coal", sub=0, g="detail" if g == "world" else g)


def brazier_mesh(M, c, h=1.05, g=None):
    """Iron basket on a tripod; the flame itself is a runtime effect. Returns the foot of the flame."""
    c = np.asarray(c, float); t = tone(DARK, .08)
    for k in range(3):
        a = np.radians(k * 120 + 30); d = np.array([np.cos(a), 0, np.sin(a)])
        M.beam("iron", c + d * .24, c + d * .10 + UP * h * .72, .045, .045, t, g=g, mask=.4, step=.5)
        M.beam("iron", c + d * .10 + UP * h * .70, c + d * .24 + UP * (h * .98), .04, .04, t, g=g, mask=.4)
    M.lathe("iron", c + UP * h * .34, [(0, .155), (.035, .155)], t, 9, g=g, cap=(False, False), mask=.5)
    M.lathe("iron", c + UP * h * .70, [(0, .06), (.03, .15), (.11, .21), (.13, .22)], t * .9, 12, g=g, mask=.6)
    for y, r in ((.20, .235), (.30, .255)): M.lathe("iron", c + UP * (h * .70 + y - .03), [(0, r), (.04, r)], t, 12, g=g, cap=(False, False), mask=.5)
    for k in range(9):
        a = k * 2 * np.pi / 9; d = np.array([np.cos(a), 0, np.sin(a)]); M.beam("iron", c + d * .205 + UP * (h * .70 + .10), c + d * .27 + UP * (h * .70 + .37), .028, .028, t, g=g, mask=.5, caps=False)
    for k in range(9):
        a, q = R.uniform(0, 6.28), R.uniform(0, .15); M.rock(c + np.array([q * np.cos(a), h * .70 + .13 + R.uniform(0, .07), q * np.sin(a)]), R.uniform(.08, .13, 3), rgb("#ff7a26") * R.uniform(.6, 1), kind="glow", sub=0, mask=R.uniform(.35, .8), g=g)
    return c + UP * (h * .70 + .15)


def lantern(M, c, h=1.25, side=1, g="world"):
    c = np.asarray(c, float); t = tone(CHAR * 1.25, .1)
    M.box("stone", c + UP * .08, (.24, .16, .24), tone(rgb("#6a6669"), .1), bevel=.03, g=g)
    M.beam("wood", c + UP * .1, c + UP * h, .09, .09, t, g=g); M.beam("wood", c + [0, h - .08, 0], c + [side * .30, h - .02, 0], .06, .06, t, g=g)
    M.beam("wood", c + [0, h - .32, 0], c + [side * .22, h - .06, 0], .045, .045, t, g=g)
    p = c + [side * .27, h - .30, 0]
    M.box("glow", p, (.10, .14, .10), rgb("#ffb45a"), bevel=.01, mask=.9, g=g)
    for sx in (-1, 1):
        for sz in (-1, 1): M.box("iron", p + np.array([sx * .06, 0, sz * .06]), (.025, .18, .025), DARK, bevel=.005, g=g)
    M.lathe("iron", p + UP * .08, [(0, .11), (.03, .10), (.09, .02)], DARK, 8, g=g); M.box("iron", p - UP * .09, (.15, .03, .15), DARK, bevel=.01, g=g)
    return p


def chest(M, c, yaw=0, g="world"):
    at(M, c, yaw); w, d, h = .56, .38, .24; t = tone(rgb("#7a4630"), .06)
    M.box("wood", (0, h / 2, 0), (w, h, d), t, bevel=.02, g=g, drop="D")
    a = np.linspace(0, np.pi, 8); P = np.stack([np.stack([np.full(8, x), h + .16 * np.sin(a), -np.cos(a) * d / 2], 1) for x in (-w / 2, w / 2)], 1)
    M.sheet("wood", P, t * 1.1, g=g, flip=True)
    for s in (-1, 1): M.plate("wood", Frame((s * w / 2, 0, 0), (0, 0, -s)), np.stack([np.cos(a) * d / 2, h + .16 * np.sin(a)], 1), 0, t, g=g)
    for x in (-w / 2 + .03, 0, w / 2 - .03):
        Q = np.stack([np.stack([np.full(8, x + o), h + .175 * np.sin(a), -np.cos(a) * (d / 2 + .012)], 1) for o in (-.03, .03)], 1); M.sheet("gold", Q, GOLD, g=g, flip=True)
        M.box("gold", (x, h / 2, d / 2 + .005), (.06, h, .02), GOLD, bevel=.005, g=g)
    M.box("gold", (0, h, d / 2 + .02), (.12, .13, .04), GOLD * 1.1, bevel=.01, g=g); M.box("gold", (0, h * .98, 0), (w + .02, .04, d + .02), GOLD * .9, bevel=.01, g=g)
    M.at = None


def spear(M, a, b, g="detail", col=OLD):
    a, b = np.asarray(a, float), np.asarray(b, float); M.beam("wood", a, b, .035, .035, tone(col, .1), g=g, step=.8, caps=False)
    d = unit(b - a); M.tube("iron", [b - d * .02, b + d * .05, b + d * .22], [.02, .04, .004], IRON * 1.5, 4, .1, g)


def shield(M, c, rot, s=.42, col=BANNER, g="detail"):
    M.at = (rot, np.asarray(c, float)); P = np.array([(-.5, .5), (.5, .5), (.5, 0), (.32, -.38), (0, -.62), (-.32, -.38), (-.5, 0)]) * s
    fr = Frame((0, 0, 0), (1, 0, 0)); M.plate("iron", fr, P, .03, DARK * 1.3, g=g, bevel=.01, mask=.4); M.plate("cloth", fr, P * .84, .012, tone(col, .06), d0=.03, g=g)
    M.plate("gold", fr, np.array([(-.06, .36), (.06, .36), (.06, -.42), (-.06, -.42)]) * s, .012, GOLD, d0=.04, g=g); M.at = None


def rack(M, c, yaw=0, g="world"):
    at(M, c, yaw); t = tone(WOOD, .08)
    for x in (-.36, .36): M.beam("wood", (x, 0, 0), (x, .78, 0), .07, .07, t, g=g); M.beam("wood", (x, .03, -.18), (x, .03, .18), .07, .06, t, g=g)
    for y in (.26, .72): M.beam("wood", (-.42, y, .02), (.42, y, .02), .06, .05, t, g=g)
    for i, x in enumerate((-.26, -.10, .06, .22)):
        if i == 2: M.at = None; at(M, c, yaw); M.box("iron", (x, .44, .07), (.05, .62, .02), IRON * 1.6, bevel=.008, g=g); M.box("gold", (x, .74, .07), (.16, .035, .04), BRASS, bevel=.008, g=g); M.beam("wood", (x, .75, .07), (x, .92, .07), .035, .035, CHAR, g=g)
        else: spear(M, (x, .02, .10), (x + R.uniform(-.03, .03), 1.12, -.02), g=g)
    M.at = None


def sack(M, c, s=.34, g="world"):
    M.rock(np.asarray(c, float) + UP * s * .32, (s, s * .75, s * .8), tone(rgb("#8d7a5e"), .1), kind="cloth", sub=1, rough=.12, flat=.25, g=g)


def cart(M, c, yaw=0, load="ore", g="world", tilt=0):
    """Small iron-bound ore cart."""
    M.at = (ry(yaw) @ rz(tilt), np.asarray(c, float)); t = tone(DARK * 1.25, .06); a = np.array([(-.40, .22), (.40, .22), (.50, .66), (-.50, .66)])
    for z, s in ((-.27, -1), (.27, 1)): M.plate("iron", Frame((0, 0, z), (s, 0, 0)), a * [s, 1], .035, t, g=g, mask=.7)
    for s in (-1, 1): M.beam("iron", (s * .42, .24, 0), (s * .52, .66, 0), .56, .035, t * .95, up=(s, 0, 0), g=g, mask=.7)
    for z in (-.29, .29): M.beam("iron", (-.53, .67, z), (.53, .67, z), .05, .06, t * 1.3, g=g, mask=.4)
    for x in (-.53, .53): M.beam("iron", (x, .67, -.31), (x, .67, .31), .05, .06, t * 1.3, g=g, mask=.4)
    M.box("wood", (0, .19, 0), (.9, .07, .40), CHAR, bevel=.01, g=g)
    for x in (-.27, .27):
        for z in (-.22, .22): M.lathe("iron", (x, .12, z), [(-.03, .12), (.03, .12)], t * .9, 10, rot=rx(90), g=g, mask=.5)
    if load:
        for _ in range(16): M.rock((R.uniform(-.40, .40), .64 + R.uniform(-.02, .10), R.uniform(-.20, .20)), R.uniform(.13, .24, 3), tone(rgb("#7c4a3a") if load == "ore" else rgb("#2c292b"), .2), kind="rock" if load == "ore" else "coal", sub=0, g=g)
    M.at = None


def ballista(M, c, g=None):
    """Heavy ballista, 1.3 m, aims south (+z)."""
    at(M, c); t = tone(WOOD * 1.05, .05); ir = tone(DARK * 1.2, .05)
    for s in (-1, 1):
        M.beam("wood", (s * .30, .06, -.42), (s * .30, .06, .40), .11, .12, t, g=g); M.beam("wood", (s * .30, .1, .30), (s * .10, .62, .06), .09, .09, t, g=g); M.beam("wood", (s * .30, .1, -.34), (s * .10, .55, -.02), .08, .08, t, g=g)
        M.lathe("wood", (s * .40, .17, .22), [(-.035, .17), (.035, .17)], t * .9, 12, rot=rz(90), g=g); M.lathe("iron", (s * .40, .17, .22), [(-.045, .05), (.045, .05)], ir, 8, rot=rz(90), g=g)
    M.beam("wood", (-.40, .06, .22), (.40, .06, .22), .08, .08, t, g=g); M.box("iron", (0, .60, .02), (.26, .16, .26), ir, bevel=.03, g=g, mask=.3)
    M.beam("wood", (0, .78, -.60), (0, .84, .62), .17, .15, t * 1.08, g=g, step=.4); M.beam("iron", (0, .865, -.45), (0, .925, .60), .06, .03, ir * 1.3, g=g)
    M.box("wood", (0, .84, .42), (.62, .34, .14), t * .85, bevel=.02, g=g)
    for s in (-1, 1):
        M.lathe("iron", (s * .25, .66, .44), [(0, .075), (.36, .075)], ir, 9, g=g, mask=.4)
        a = np.array([(s * .25, .84, .44), (s * .52, .85, .50), (s * .78, .86, .40), (s * .90, .86, .24)]); M.tube("wood", a, [.055, .055, .045, .03], t * 1.15, 6, g=g); M.tube("iron", a[1:3], [.062, .056], ir, 6, .3, g)
        M.tube("cloth", [(s * .90, .86, .24), (0, .90, -.34)], .011, rgb("#b9ab8c"), 4, g=g)
    M.beam("wood", (0, .93, -.38), (0, .965, .74), .035, .035, OLD * 1.2, g=g); M.tube("iron", [(0, .965, .72), (0, .97, .80), (0, .975, .98)], [.03, .055, .004], IRON * 1.7, 5, 0, g)
    M.lathe("iron", (0, .70, -.52), [(-.24, .045), (.24, .045)], ir * 1.2, 8, rot=rz(90), g=g)
    for s in (-1, 1): M.beam("iron", (s * .24, .56, -.52), (s * .24, .84, -.52), .03, .03, ir * 1.2, g=g)
    M.box("cloth", (0, .80, .50), (.30, .24, .02), BANNER, bevel=.005, g=g)
    M.at = None


def tree(M, c, h=3.0, g="far"):
    c = np.asarray(c, float)
    def limb(p, d, L, r, k):
        n = 5; pts = [p]
        for i in range(n): d = unit(d + R.normal(0, .20, 3) + UP * .05); pts.append(pts[-1] + d * L / n)
        M.tube("wood", pts, np.linspace(r, r * .45, n + 1), tone(rgb("#4d433e"), .12), 5 if k else 7, .6, g)
        if k < 2:
            for i in range(3 if k == 0 else 2): j = R.integers(2, n + 1); limb(pts[j], unit(d + R.normal(0, .75, 3)), L * .55, r * .45, k + 1)
    limb(c, unit(UP + R.normal(0, .12, 3)), h * .62, h * .045, 0)


def tuft(M, c, s=.3, col="#7a7448", g="detail", n=9, kind="leaf"):
    c = np.asarray(c, float); V, N, U, T, F = [], [], [], [], []
    for i in range(n):
        a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]) * s * .055; L = s * R.uniform(.6, 1.2); o = c + d * s * .12 * R.random(); k = len(V)
        for t, w in ((0, 1.3), (.55, 1.0), (1, .15)):
            p = o + d * L * .55 * t ** 1.6 + UP * L * (t - .18 * t * t)
            V += [p - q * w, p + q * w]; N += [unit(UP + d * .4)] * 2; U += [[0, L * t], [.05, L * t]]; T += [np.clip(rgb(col) * (.55 + .65 * t) * R.uniform(.9, 1.1), 0, 1)] * 2
        F += [[k, k + 1, k + 3], [k, k + 3, k + 2], [k + 2, k + 3, k + 5], [k + 2, k + 5, k + 4]]
    F = np.array(F); M.add(kind, V, N, U, F, T, .5, g); M.add(kind, V, -np.array(N) * [1, -1, 1], U, F, T, .5, g)


def bush(M, c, r=.42, col="#53573a", g="world"):
    c = np.asarray(c, float); M.rock(c + UP * r * .45, (r * 1.3, r * 1.1, r * 1.3), rgb(col) * .42, kind="leaf", sub=1, g=g, mask=.2)
    v = _dirs(150); 
    for d in v:
        if d[1] < -.25: continue
        p = c + UP * r * .45 + d * r * R.uniform(.62, 1.05) * np.array([1, .85, 1]); s = r * R.uniform(.16, .30); a = unit(np.cross(d, R.normal(size=3))); b = np.cross(d, a)
        q = np.stack([p - a * s - b * s * .6, p + a * s - b * s * .6, p + a * s * .8 + b * s, p - a * s * .8 + b * s]); t = np.clip(rgb(col) * R.uniform(.70, 1.35) * (.75 + .35 * d[1]) * (1 + R.uniform(-.08, .08, 3)), 0, 1)
        M.add("leaf", q, np.repeat(unit(d + UP * .4)[None], 4, 0), [[0, 0], [s, 0], [s, s], [0, s]], [[0, 1, 2], [0, 2, 3]], t, .3, g)


def _dirs(n):
    i = np.arange(n) + .5; p = np.arccos(1 - 2 * i / n); t = np.pi * (1 + 5 ** .5) * i
    return np.stack([np.cos(t) * np.sin(p), np.cos(p), np.sin(t) * np.sin(p)], 1)


def rubble(M, c, n=6, r=.4, s=.16, col="#5a585e", g="detail"):
    c = np.asarray(c, float)
    for _ in range(n):
        a, q = R.uniform(0, 6.28), r * np.sqrt(R.random()); z = R.uniform(.4, 1.2) * s
        M.box("stone", c + [q * np.cos(a), z * .28, q * np.sin(a)], (z * 1.3, z * .75, z), tone(rgb(col), .2), ry(R.uniform(0, 90)) @ rx(R.uniform(-14, 14)), bevel=.025, jit=.012, g=g, chip=.5)


def crest(M, fr, cx, cy, s, g=None, d=0.0):
    """The gate's emblem (own design): a kite shield with an anvil under three tongues of fire."""
    S = np.array([(-.5, .52), (-.18, .60), (0, .54), (.18, .60), (.5, .52), (.50, .02), (.34, -.36), (0, -.66), (-.34, -.36), (-.50, .02)]) * s + [cx, cy]
    M.plate("iron", fr, S, .06, DARK * .9, d0=d, g=g, bevel=.015); M.plate("gold", fr, (S - [cx, cy]) * .90 + [cx, cy], .03, GOLD, d0=d + .05, g=g, bevel=.012)
    M.plate("cloth", fr, (S - [cx, cy]) * .76 + [cx, cy], .012, BANNER * .95, d0=d + .075, g=g)
    A = np.array([(-.30, .02), (.20, .02), (.33, .07), (.33, -.03), (.12, -.10), (.09, -.22), (.18, -.32), (-.18, -.32), (-.09, -.22), (-.12, -.10), (-.22, -.09)]) * s + [cx, cy]
    M.plate("gold", fr, A, .035, GOLD * 1.15, d0=d + .08, g=g, bevel=.01)
    for x, h in ((-.17, .24), (0, .36), (.17, .24)):
        f = np.array([(0, .08), (.07, .16), (.045, .24), (.0, .08 + h), (-.03, .26), (-.07, .17)]) * s + [cx + x * s, cy]; M.plate("gold", fr, f, .03, GOLD * 1.15, d0=d + .08, g=g, bevel=.008)


def banner(M, fr, cx, y, w, L, g="cloth", pole=True, col=BANNER, d=.08, sway=1.0, crested=True):
    """A long flag: mask runs from 0 at the rod to 1 at the hem, the shader waves it."""
    n, m = max(6, int(L / .16)), 5; t = np.linspace(0, 1, n + 1); u = np.linspace(-.5, .5, m); S, Tt = np.meshgrid(u, t)
    cut = np.where(Tt > .999, .16 * (1 - np.abs(S) * 2) * w, 0)                                  # swallow tail
    P = fr(cx + S * w, y - Tt * L + cut, d + .012 * np.cos(S * 14))
    fold = .86 + .20 * np.cos(S * 14); c = np.clip(col[None, None] * fold[..., None] * (1.06 - .30 * Tt[..., None]), 0, 1)
    M.sheet("cloth", P, c, Tt * sway, g, flip=True, double=True)
    for s in (-1, 1): M.sheet("cloth", fr(cx + s * w * np.array([[.42, .47]]) .repeat(n + 1, 0), y - t[:, None].repeat(2, 1) * L * .985, d + .02), GOLD * .92, t[:, None].repeat(2, 1) * sway, g, flip=True)
    if crested:
        k = .30 * w; cy = y - L * .34; f = Frame(fr(cx, 0, d + .022) , fr.r); tt = (y - cy) / L
        A = np.array([(-.95, .10), (.62, .10), (1.0, .28), (1.0, -.05), (.36, -.32), (.30, -.72), (.58, -1.0), (-.58, -1.0), (-.30, -.72), (-.36, -.32), (-.70, -.24)]) * k * .9
        f2 = Frame(f.o * [1, 0, 1], fr.r); M.plate("cloth", f2, A + [0, cy], 0, GOLD, mask=tt * sway, g=g)
        for x, h in ((-.5, .8), (0, 1.25), (.5, .8)): M.plate("cloth", f2, np.array([(0, .28), (.24, .6), (.12, .8), (0, .3 + h), (-.12, .75), (-.24, .55)]) * k * .9 + [x * k, cy], 0, GOLD, mask=(tt - .06) * sway, g=g)
    if pole:
        M.beam("iron", fr(cx - w * .58, y + .02, d), fr(cx + w * .58, y + .02, d), .05, .05, DARK * 1.2, g="world", mask=.3)
        for s in (-1, 1): M.beam("iron", fr(cx + s * w * .45, y + .02, -.02), fr(cx + s * w * .45, y + .02, d), .04, .04, DARK * 1.2, g="world", mask=.3)
