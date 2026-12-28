"""Things of the bay: great torii, arched bridge, shrine, gate, tide drum, lanterns, boats, storehouses, nets, pines, cherry trees."""
import numpy as np
from mason import *

VERM, VDARK = rgb("#D8432B"), rgb("#8f2a20")
SUGI, WOOD, OLD, PALE = rgb("#4a352c"), rgb("#7a5a44"), rgb("#94806a"), rgb("#b59a74")
PLASTER, KAWARA, IRON, GOLD = rgb("#d8d1c2"), rgb("#626870"), rgb("#3d4048"), rgb("#c9a04e")
STONE, GRANITE = rgb("#948d80"), rgb("#a39d92")
NAVY, WHITE, PAPER, ROPE = rgb("#22386B"), rgb("#efe9dc"), rgb("#ffc27e"), rgb("#c2a56c")
PINE, PINE2, CEDAR, MOSS = rgb("#4a5c3c"), rgb("#5a8a48"), rgb("#36523c"), rgb("#5f6c3a")
BLOSSOM = rgb("#e2abb9")


def at(M, c, yaw=0): M.at = (ry(yaw), np.asarray(c, float))


# --- lanterns ---------------------------------------------------------------------------------------------------------------
def chochin(M, p, r=.13, h=.32, g=None, power=1.0, stripe=True):
    """Paper lantern hanging from p. The paper glows in the evening and is plain paper by day. Returns its middle."""
    p = np.asarray(p, float); c = p - UP * (.07 + h / 2); y = np.linspace(-.5, .5, 8); a = np.sqrt(np.clip(1 - (y * 1.72) ** 2, .10, 1))
    M.lathe("iron", c + UP * h * .5, [(-.02, r * .56), (.025, r * .56), (.03, .02)], IRON * .7, 8, g=g); M.lathe("iron", c - UP * h * .5, [(-.03, r * .50), (.015, r * .50)], IRON * .7, 8, g=g)
    M.lathe("glow", c, np.stack([y * h, r * a], 1), PAPER, 10, mask=power, g=g, cap=(False, False))
    if stripe: M.lathe("cloth", c, [(-.05 * h - .012, r * 1.02), (-.05 * h + .012, r * 1.02)], VERM * .9, 10, g=g, cap=(False, False))
    M.tube("cloth", [p + UP * .02, c + UP * h * .5], .012, SUGI * .6, 4, g=g); M.tube("cloth", [c - UP * h * .5, c - UP * (h * .5 + .14)], [.022, .03], VERM * .8, 5, 0.0, g)
    return c


def lantern_post(M, c, side=1, h=1.95, g="world"):
    """提灯柱: a charred post with an arm, a small roof and one lantern."""
    c = np.asarray(c, float); t = tone(SUGI * 1.15, .08)
    M.box("stone", c + UP * .06, (.30, .20, .30), tone(GRANITE, .08), bevel=.04, jit=.01, g=g); M.beam("wood", c, c + UP * h, .10, .10, t, g=g)
    M.beam("wood", c + [-side * .14, h - .14, 0], c + [side * .46, h - .14, 0], .07, .08, t, g=g); M.beam("wood", c + [0, h - .46, 0], c + [side * .26, h - .16, 0], .05, .05, t, g=g)
    for s in (-1, 1): M.box("roof", c + [side * .14, h + .05, s * .085], (.72, .035, .20), KAWARA * 1.05, rx(s * 24), bevel=.01, g=g)
    M.beam("roof", c + [-side * .23, h + .10, 0], c + [side * .51, h + .10, 0], .05, .05, KAWARA * 1.3, g=g)
    p = chochin(M, c + [side * .36, h - .18, 0], .145, .36, g=g)
    M.box("iron", c + [0, .62, .055], (.115, .10, .012), IRON, bevel=.004, g=g)
    return p


def stone_lantern(M, c, h=1.32, g=None):
    """春日灯籠: six-sided, with a light behind paper. Returns the light."""
    c = np.asarray(c, float); k = h / 1.32; t = tone(GRANITE * .98, .05); L = lambda y, prof, tt, seg=6, **q: M.lathe("stone", c + UP * y * k, [(a * k, r * k) for a, r in prof], tt, seg, g=g, phase=np.pi / 6, **q)
    L(0, [(-.04, .27), (.10, .27), (.13, .22)], t * .9, mask=.6); L(.12, [(0, .19), (.05, .20), (.08, .13)], t, mask=.4); L(.20, [(0, .095), (.22, .085), (.24, .105), (.28, .105), (.30, .085), (.50, .092)], t * .96, 10)
    L(.70, [(0, .10), (.05, .21), (.10, .23), (.12, .20)], t * 1.03); L(.82, [(0, .135), (.24, .135)], t * .92)
    for i in range(6):
        a = i * np.pi / 3 + np.pi / 3; d = np.array([np.cos(a), 0, np.sin(a)]); f = Frame(c + d * .118 * k + UP * .94 * k, np.cross(UP, d)); M.plate("glow", f, np.array([(-.042, -.085), (.042, -.085), (.042, .085), (-.042, .085)]) * k, .004, PAPER, mask=.95, g=g)
    L(1.06, [(0, .15), (.02, .33), (.05, .32), (.12, .17), (.17, .08)], t * 1.06, mask=.5); L(1.22, [(0, .05), (.02, .07), (.06, .065), (.11, .012)], t, 8)
    for i in range(6):
        a = i * np.pi / 3 + np.pi / 6; d = np.array([np.cos(a), 0, np.sin(a)]); M.box("stone", c + (d * .325 + UP * 1.115) * k, np.array([.055, .07, .055]) * k, t * 1.05, ry(-np.degrees(a)), bevel=.015, g=g)
    return c + UP * .94 * k


# --- the great torii ---------------------------------------------------------------------------------------------------------
def shide(M, p, s=.22, g=None):
    """Folded white paper on a rope: a zigzag of four pieces, moving with the wind."""
    x, y = 0.0, 0.0; f = south(*p); P = []
    for i in range(4):
        w, h = s * .42, s * .40; o = (-1) ** i * s * .13; q = np.array([(o - w / 2, y), (o + w / 2, y), (o + w / 2 - s * .06, y - h), (o - w / 2 - s * .06, y - h)]); y -= h * .80
        t = min(1, .25 + i * .25); M.add("cloth", f(q[:, 0], q[:, 1], np.full(4, .01 * i)), np.repeat([[0, .3, 1.0]], 4, 0), q, [[0, 1, 2], [0, 2, 3]], WHITE * (1.04 - .05 * i), [t - .25, t - .25, t, t], g)


def shimenawa(M, a, b, r=.085, sag=.22, g=None, papers=4, thick_mid=1.35, seg=8):
    a, b = np.asarray(a, float), np.asarray(b, float); n = max(10, int(np.linalg.norm(b - a) / .085)); t = np.linspace(0, 1, n + 1); p = a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP); rr = r * (.55 + (thick_mid - .55) * np.sin(np.pi * t))
    d = unit(np.gradient(p, axis=0)); s = unit(np.cross(d, UP)); u = np.cross(s, d); k = np.linspace(0, 2 * np.pi, seg + 1); ph = np.linspace(0, n * .75, n + 1)[:, None]
    lob = 1 + .16 * np.abs(np.sin((k[None] + ph) * 1.5)); ring = np.cos(k)[None, :, None] * s[:, None] + np.sin(k)[None, :, None] * u[:, None]; v = p[:, None] + ring * (rr[:, None] * lob)[..., None]; c = ROPE * (.52 + .62 * (lob[..., None] - 1) / .16)
    M.sheet("cloth", v, np.clip(c, 0, 1), 0.0, g, flip=np.dot(np.cross(v[0, 1] - v[0, 0], v[1, 0] - v[0, 0]), ring[0, 0]) < 0)
    for i in range(papers):
        q = (i + .5) / papers; o = a + (b - a) * q - UP * (np.sin(np.pi * q) * sag + r * thick_mid * .9); shide(M, o + np.array([0, 0, .02]), .30, g)
        if i < papers - 1: q = (i + 1) / papers; o = a + (b - a) * q - UP * (np.sin(np.pi * q) * sag + r); M.lathe("cloth", o - UP * .20, [(0, .055), (.10, .045), (.20, .02)], ROPE * .95, 7, g=g)


def torii(M, c, g=None):
    """海の大鳥居: 5.0 m wide, 4.5 m high, four props, kasagi with a dark roof, sacred rope, two lanterns. Faces north and south.
    The mask marks what the sea reaches; the shader paints shells, weed and the water line there."""
    x, y, z = c; L = lambda *a, **k: M.lathe("lacquer", *a, g=g, **k); lights = []
    for s in (-1, 1):
        foot = np.array([x + s * 1.52, y, z]); lean = rz(s * 1.7)
        L(foot - UP * .22, [(0, .34), (.20, .315), (.45, .275), (.62, .262), (.80, .25), (1.2, .238), (1.8, .228), (2.6, .218), (3.70, .212)], VERM, seg=14, rot=lean, mask=np.array([1, 1, 1, 1, .6, 0, 0, 0, 0]), cap=(False, True))
        top = foot + lean @ np.array([0, 3.48, 0]); M.lathe("iron", top, [(0, .215), (.03, .30), (.11, .30), (.13, .24)], IRON * .8, 14, rot=lean, g=g)
        for sz in (-1, 1):
            q = foot + np.array([s * .02, 0, sz * .78]); L(q - UP * .22, [(0, .165), (.30, .145), (.62, .132), (1.1, .125), (2.02, .118)], VERM, seg=10, mask=np.array([1, 1, .8, 0, 0]), cap=(False, True))
            t = q + UP * 1.80; M.box("lacquer", t + UP * .04, (.36, .08, .36), VERM * .95, bevel=.015, g=g)
            for i in range(4):
                a, b = (np.array(k, float) for k in (((-.30, 0, .30), (.30, 0, .30)), ((.30, 0, .30), (.30, 0, -.30)), ((.30, 0, -.30), (-.30, 0, -.30)), ((-.30, 0, -.30), (-.30, 0, .30)))[i]); e = t + UP * .28; o = t + UP * .085
                M.add("roof", [o + a, o + b, e], np.repeat(unit((a + b) / 2 + UP * .55)[None], 3, 0), [[0, 0], [.6, 0], [.3, .4]], [[0, 1, 2]], [KAWARA * 1.1, KAWARA * 1.1, KAWARA * .8], .2, g)
            M.box("roof", t + UP * .085, (.60, .03, .60), KAWARA * .7, bevel=.008, g=g); M.lathe("gold", t + UP * .26, [(0, .035), (.05, .045), (.10, .008)], GOLD, 7, g=g)
        for h, w in ((.62, .13), (1.42, .13)):
            M.beam("lacquer", foot + [s * .01, h, -1.02], foot + [s * .01, h, 1.02], .10, w * 1.25, VERM * .97, g=g, step=.5, bevel=.015)
            for e in (-1, 1): M.box("gold", foot + [s * .01, h, e * 1.03], (.115, w * 1.35, .03), GOLD * .9, bevel=.006, g=g)
        M.beam("lacquer", top + [-s * .0, -.02, 0], top + [0, .14, 0], .34, .34, VERM, g=g, bevel=.02)
    n = 17; t = np.linspace(-1, 1, n); up = .30 * np.abs(t) ** 2.5; yb = y + 3.62
    P = lambda half, h: np.stack([x + t * half, yb + h + up * (half / 2.5) ** 1.5, np.full(n, z)], 1)
    M.bar("lacquer", P(2.16, .10), .27, .22, VERM * .96, g=g); M.bar("lacquer", P(2.42, .32), .35, .22, VERM, g=g); M.bar("roof", P(2.52, .475), .56, .075, KAWARA * .72, g=g, bevel=.01); M.bar("roof", P(2.55, .545), .44, .07, KAWARA * 1.15, g=g, bevel=.02); M.bar("roof", P(2.56, .60), .17, .07, KAWARA * 1.45, g=g, bevel=.03)
    for s in (-1, 1):
        e = P(2.42, .32)[0 if s < 0 else -1]; M.box("gold", e + [s * .012, 0, 0], (.03, .235, .37), GOLD, rz(s * 14), bevel=.006, g=g)
    yn = y + 2.72; M.beam("lacquer", (x - 2.12, yn, z), (x + 2.12, yn, z), .17, .25, VERM, g=g, step=.4, bevel=.02)
    for s in (-1, 1):
        M.box("gold", (x + s * 2.13, yn, z), (.03, .265, .185), GOLD, bevel=.006, g=g)
        for e in (-1, 1): M.box("iron", (x + s * 1.44 + e * .27, yn + .15, z), (.15, .06, .13), IRON * .8, rz(e * -9), bevel=.01, g=g)
        lights.append(chochin(M, (x + s * 1.90, yn - .10, z), .16, .42, g=g))
    M.beam("lacquer", (x, yn + .10, z), (x, yb + .02, z), .20, .16, VERM * .95, g=g); M.lathe("gold", (x, yn + .47, z + .085), [(0, .11), (.02, .11), (.03, .07)], GOLD, 5, rot=rx(90), g=g)
    shimenawa(M, (x - 1.26, yn - .16, z + .05), (x + 1.26, yn - .16, z + .05), .095, .20, g=g, papers=4)
    return lights


# --- the arched bridge --------------------------------------------------------------------------------------------------------
def bridge(M, x0, x1, zc, deck, floor, g=None):
    """朱の反橋: bare planks, vermilion rails with bronze caps, two pairs of legs in the water. deck(x) = height of the boards."""
    hw = .485; n = int(round((x1 - x0) / .165)); e = np.linspace(x0, x1, n + 1)
    for i in range(n):
        a, b = e[i], e[i + 1]; ya, yb = deck(a), deck(b); M.box("wood", ((a + b) / 2, (ya + yb) / 2 - .035, zc + R.uniform(-.008, .008)), (np.hypot(b - a, yb - ya) - .014, .07, hw * 2 + R.uniform(-.02, .02)), tone(PALE * rgb("#e2d2bd") * 1.12, .10, .03), rz(np.degrees(np.arctan2(yb - ya, b - a))), bevel=.012, jit=.003, g=g, ga=2)
    xs = np.linspace(x0 + .02, x1 - .02, 21); Y = np.array([deck(v) for v in xs])
    for s in (-1, 1):
        z = zc + s * (hw + .02); L = lambda h, w, hh, t, **k: M.bar("lacquer", np.stack([xs, Y + h, np.full(21, z)], 1), w, hh, t, g=g, **k)
        L(-.16, .11, .22, VDARK * 1.15); L(.055, .10, .07, VERM); L(.30, .055, .055, VERM * .96); L(.535, .085, .075, VERM * 1.02, bevel=.025)
        k = max(4, int(round((x1 - x0) / .82))); px = np.linspace(x0 + .10, x1 - .10, k + 1)
        for i, p in enumerate(px):
            big = i in (0, k) or i == k // 2; h = .70 if big else .55; yy = deck(p); w = .105 if big else .07; M.beam("lacquer", (p, yy - .22, z), (p, yy + h, z), w, w, VERM, g=g, bevel=.018)
            if big: M.lathe("gold", (p, yy + h, z), [(0, .058), (.05, .062), (.065, .045), (.09, .066), (.13, .060), (.19, .006)], rgb("#8fa08a"), 8, g=g)      # bronze gone green
            elif i < k: M.beam("lacquer", (p, yy + .30, z), (p, yy + .50, z), .05, .05, VERM, g=g)
    for f in (.32, .68):
        p = x0 + (x1 - x0) * f; yy = deck(p)
        for s in (-1, 1): M.lathe("lacquer", (p, floor - .3, zc + s * .40), [(0, .085), (yy - floor + .02, .078)], VDARK * 1.2, 8, rot=rx(s * 3), g=g, mask=np.array([1, .0]), cap=(False, False))
        M.beam("lacquer", (p, yy - .28, zc - .66), (p, yy - .28, zc + .66), .10, .13, VDARK * 1.2, g=g); M.beam("lacquer", (p, .10, zc - .56), (p, .10, zc + .56), .06, .10, VDARK * 1.15, g=g)


# --- buildings ----------------------------------------------------------------------------------------------------------------
def boards(M, fr, s0, s1, y0, y1, tint=SUGI, g=None, w=.115, kind="wood"):
    """Upright charred cedar boards with cover strips."""
    n = max(1, int(round((s1 - s0) / w))); p = (s1 - s0) / n
    for i in range(n): M.box(kind, fr(s0 + p * (i + .5), (y0 + y1) / 2, .012), (p - .008, y1 - y0, .03), tone(tint, .16), fr.m, bevel=.008, drop="B", g=g, ga=1)


def kura(M, x, z, w=1.88, d=1.88, h=1.42, g=None, door="s"):
    """白壁の蔵: white plaster over charred cedar, a lattice of white joints on dark slabs in between, smoked tiles, one iron-bound door."""
    x0, x1, z0, z1 = x - w / 2, x + w / 2, z - d / 2, z + d / 2; F = [south(x0, 0, z1), west(x0, 0, z0), east(x1, 0, z1), north(x1, 0, z0)]; W_ = [w, d, d, w]
    M.box("stone", (x, .05, z), (w + .16, .22, d + .16), tone(STONE * .95, .05), bevel=.03, g=g)
    M.box("plaster", (x, h / 2 + .10, z), (w, h - .1, d), PLASTER, bevel=.03, g=g, drop="D")
    for k, (f, L) in enumerate(zip(F, W_)):
        boards(M, f, .0, L, .16, .56, SUGI * 1.1, g); M.beam("wood", f(-.02, .585, .03), f(L + .02, .585, .03), .05, .05, SUGI * 1.25, up=f.out, g=g, caps=False)
        if k < 2:
            M.box("roof", f(L / 2, .765, .004), (L, .30, .02), KAWARA * .92, f.m, bevel=.004, g=g, drop="B"); n = int(round(L / .30)); p = L / n
            for i in range(n + 1):
                for s in (-1, 1):
                    a, b = f(p * (i - .5 * s), .62, .02), f(p * (i + .5 * s), .91, .02); lo, hi = p * (i - .5 * s), p * (i + .5 * s)
                    if min(lo, hi) < -1e-6 or max(lo, hi) > L + 1e-6:
                        t = .5; a, b = (a + b) / 2 if (lo < 0 or lo > L) else a, (a + b) / 2 if (hi < 0 or hi > L) else b
                    M.beam("plaster", a, b, .035, .03, PLASTER * 1.02, up=f.out, g=g, step=2, caps=False, bevel=.008)
            M.beam("plaster", f(0, .925, .02), f(L, .925, .02), .04, .04, PLASTER, up=f.out, g=g, caps=False)
    # window with shutters towards the sea, the door to the south
    f = F[1]; M.box("iron", f(d / 2, 1.17, .02), (.26, .26, .05), IRON * .7, f.m, bevel=.01, g=g)
    for s in (-1, 1): M.box("plaster", f(d / 2 + s * .21, 1.17, .05), (.14, .30, .05), PLASTER * .93, f.m @ ry(-s * 24), bevel=.012, g=g); M.beam("iron", f(d / 2 + s * .05, 1.05, .05), f(d / 2 + s * .05, 1.29, .05), .02, .02, IRON * 1.4, g=g, caps=False)
    f = F[0]; M.box("wood", f(w / 2, .50, .035), (.56, .86, .06), SUGI * .8, f.m, bevel=.01, g=g)
    for s in (-1, 1): M.box("plaster", f(w / 2 + s * .40, .52, .075), (.24, .90, .09), PLASTER * .95, f.m @ ry(-s * 16), bevel=.02, g=g)
    for q in range(4): M.beam("iron", f(w / 2 - .26, .18 + q * .21, .075), f(w / 2 + .26, .18 + q * .21, .075), .025, .02, IRON * 1.2, up=f.out, g=g, caps=False)
    M.box("plaster", f(w / 2, 1.00, .06), (.92, .08, .16), PLASTER, f.m, bevel=.02, g=g)
    # roof: ridge west to east
    o, top = .24, h + .62; e = h - .02
    for s in (1, -1):
        q = [np.array([x - s * (w / 2 + o), e, z + s * (d / 2 + o)]), np.array([x + s * (w / 2 + o), e, z + s * (d / 2 + o)]), np.array([x + s * (w / 2 + o), top, z]), np.array([x - s * (w / 2 + o), top, z])]; M.kawara(*q, KAWARA, sag=.05, lift=.03, g=g, nu=6, nv=5, thick=.06, discs=s > 0)
    for f, s in ((F[1], -1), (F[2], 1)):
        M.plate("plaster", f, np.array([(-.01, h - .02), (d + .01, h - .02), (d / 2, top - .09)]), .0, PLASTER, d0=.0, g=g); xx = x + s * (w / 2 + o - .02)
        for t in (-1, 1): M.bar("plaster", np.array([(xx, e - .05 - .0, z + t * (d / 2 + o)), (xx, (e + top) / 2 - .10, z + t * (d / 2 + o) / 2), (xx, top - .06, z)]), .05, .10, PLASTER * .96, g=g)
        M.lathe("roof", (x + s * w / 2 + s * .02, h + .24, z), [(0, .12), (.03, .12), (.04, .09)], KAWARA * 1.1, 8, rot=rz(-90 * s), g=g)
    M.ridge((x - w / 2 - o - .02, top - .03, z), (x + w / 2 + o + .02, top - .03, z), KAWARA, .19, .17, g=g)


def shrine(M, c, g=None):
    """常葉の社: 2 x 3 m, 3 m high, front to the west. Raised floor, white walls between dark posts, hollow roof of smoked tiles."""
    x, y, z = c; o = np.array([x, y, z], float); B = lambda kind, p, s, t, **k: M.box(kind, o + p, s, t, g=g, **k); dark = SUGI * 1.12; lights = []
    B("stone", (0, .09, 0), (1.96, .20, 2.96), tone(GRANITE * .95, .04), bevel=.04)
    for sx in (-.80, -.05, .80):
        for sz in (-1.22, -.42, .42, 1.22): M.beam("wood", o + [sx, .15, sz], o + [sx, .52, sz], .10, .10, dark, g=g, caps=False)
    n = 15
    for i in range(n): B("wood", (0, .545, -1.38 + 2.76 * (i + .5) / n), (1.86, .05, 2.76 / n - .012), tone(PALE * .92, .08), bevel=.008)
    M.beam("wood", o + [-.94, .49, -1.40], o + [-.94, .49, 1.40], .06, .10, dark, g=g)
    M.beam("wood", o + [-.95, .49, 1.39], o + [.95, .49, 1.39], .06, .10, dark, g=g)
    x0, x1, z0, z1, h0, h1 = -.44, .80, -1.06, 1.06, .57, 1.66; W_, D_ = x1 - x0, z1 - z0
    B("plaster", ((x0 + x1) / 2, (h0 + h1) / 2, 0), (W_ - .02, h1 - h0, D_ - .02), PLASTER, bevel=.01)
    for px in (x0, x1):
        for pz in (z0, z0 + D_ / 3, z0 + D_ * 2 / 3, z1): M.beam("wood", o + [px, h0 - .04, pz], o + [px, h1 + .12, pz], .10, .10, dark, g=g, caps=False)
    for pz in (z0, z1): M.beam("wood", o + [(x0 + x1) / 2, h0, pz], o + [(x0 + x1) / 2, h1, pz], .09, .09, dark, g=g, caps=False)
    for hh, w in ((h0 + .05, .09), (h0 + .72, .06), (h1 + .02, .10), (h1 + .13, .09)):
        for pz in (z0, z1): M.beam("wood", o + [x0 - .10, hh, pz], o + [x1 + .10, hh, pz], .115, w, dark * 1.05, g=g, step=1)
        for px in (x0, x1): M.beam("wood", o + [px, hh, z0 - .10], o + [px, hh, z1 + .10], .115, w, dark * 1.05, g=g, step=1)
    f = west(*(o + [x0, 0, z0])); b = D_ / 3                                   # front: lattice doors with light behind, plain lattice at the sides
    for i in range(3):
        a0, a1 = b * i + .06, b * (i + 1) - .06; lo, hi = h0 + (.10 if i == 1 else .34), h0 + .69; M.plate("glow", f, [(a0, lo), (a1, lo), (a1, hi), (a0, hi)], .008, rgb("#ffcf8e"), d0=.004, mask=.62, g=g)
        for q in range(1, 6): M.beam("wood", f(a0 + (a1 - a0) * q / 6, lo, .02), f(a0 + (a1 - a0) * q / 6, hi, .02), .018 if q != 3 or i != 1 else .05, .02, dark * .9, up=f.out, g=g, step=2, caps=False)
        for q in range(1, 4): M.beam("wood", f(a0, lo + (hi - lo) * q / 4, .02), f(a1, lo + (hi - lo) * q / 4, .02), .018, .02, dark * .9, up=f.out, g=g, step=2, caps=False)
        if i != 1: boards(M, f, a0, a1, h0 + .10, h0 + .32, dark, g)
    f = south(*(o + [x0, 0, z1])); w3 = W_ / 2                                # south side: one lattice window, plaster above cedar
    boards(M, f, .06, W_ - .06, h0 + .10, h0 + .34, dark, g); M.plate("glow", f, [(w3 + .12, h0 + .38), (W_ - .12, h0 + .38), (W_ - .12, h0 + .68), (w3 + .12, h0 + .68)], .008, rgb("#ffcf8e"), d0=.004, mask=.50, g=g)
    for q in range(6): M.beam("wood", f(w3 + .12 + (w3 - .24) * q / 5, h0 + .38, .02), f(w3 + .12 + (w3 - .24) * q / 5, h0 + .68, .02), .02, .02, dark, up=f.out, g=g, step=2, caps=False)
    # veranda rail, vermilion and thin; steps; offering box
    rail = [((-.90, -1.34), (-.90, -.50)), ((-.90, .50), (-.90, 1.34)), ((-.90, 1.34), (.90, 1.34)), ((-.90, -1.34), (.90, -1.34))]
    for (ax, az), (bx, bz) in rail:
        for hh, w in ((.12, .045), (.25, .035), (.40, .055)): M.beam("lacquer", o + [ax, .57 + hh, az], o + [bx, .57 + hh, bz], w, w, VERM * .95, g=g, step=1)
        k = max(1, int(round(np.hypot(bx - ax, bz - az) / .45)))
        for i in range(k + 1): p = o + [ax + (bx - ax) * i / k, .57, az + (bz - az) * i / k]; M.beam("lacquer", p, p + UP * (.50 if i in (0, k) else .40), .06, .06, VERM * .95, g=g); M.lathe("gold", p + UP * .50, [(0, .036), (.04, .04), (.09, .005)], GOLD, 6, g=g) if i in (0, k) else None
    for i in range(3): B("wood", (-1.02 - .0 + .055 * i, .13 + .15 * i, 0), (.13, .06, .92), tone(PALE * .9, .06), bevel=.012)
    B("wood", (-.70, .70, 0), (.22, .24, .52), dark * 1.1, bevel=.015)
    for q in range(5): B("wood", (-.70, .83, -.20 + .10 * q), (.20, .02, .035), PALE * .8, bevel=.004)
    # roof: ridge north to south, long hollow slope over the front
    rx0, ry0 = .12, 2.52; zA, zB = -1.86, 1.86; eW, eE = (-1.30, 1.60), (1.16, 1.74)
    pW = M.kawara(o + [eW[0], eW[1], zA], o + [eW[0], eW[1], zB], o + [rx0, ry0, zB], o + [rx0, ry0, zA], KAWARA, sag=.15, lift=.13, g=g, nu=10, nv=8, thick=.09); pE = M.kawara(o + [eE[0], eE[1], zB], o + [eE[0], eE[1], zA], o + [rx0, ry0, zA], o + [rx0, ry0, zB], KAWARA, sag=.10, lift=.13, g=g, nu=10, nv=6, thick=.09, discs=False)
    v = np.linspace(0, 1, 9)
    for uW, uE, s in ((1.0, 0.0, 1), (0.0, 1.0, -1)):
        a, b = pW(uW, v), pE(uE, v[::-1]); prof = np.concatenate([a, b[1:]]); inn = prof + np.array([0, -.13, -s * .06]); M.bar("wood", inn, .06, .17, SUGI * 1.35, g=g, bevel=.01); M.bar("gold", prof[[0, 1]] + np.array([0, -.13, s * .0]), .075, .19, GOLD, g=g, bevel=.01); M.bar("gold", prof[[-2, -1]] + np.array([0, -.13, 0]), .075, .19, GOLD, g=g, bevel=.01)
        zz = z1 if s > 0 else z0; fr = south(*(o + [0, 0, zz])) if s > 0 else north(*(o + [0, 0, zz])); poly = [(p[0] - x, p[1] - y - .12) for p in prof if x0 - .3 < p[0] - x < x1 + .15]; poly = [(x0 - .3, h1 + .10)] + poly + [(x1 + .15, h1 + .10)]; poly = np.array(poly) * [s, 1]; M.plate("plaster", fr, poly, .02, PLASTER, d0=.0, g=g)
        for hh, ww in ((h1 + .34, .52), ): M.beam("wood", fr(s * (rx0 - ww), hh, .05), fr(s * (rx0 + ww), hh, .05), .08, .09, dark, up=fr.out, g=g)
        M.beam("wood", fr(s * rx0, h1 + .16, .05), fr(s * rx0, ry0 - .16, .05), .09, .08, dark, up=fr.out, g=g); M.plate("gold", fr, np.array([(-.10, .12), (.10, .12), (.13, .0), (.05, -.10), (0, -.17), (-.05, -.10), (-.13, 0)]) + [s * rx0, ry0 - .27], .03, GOLD, d0=(zB - z1) - .05, g=g, bevel=.008)
        e = o + [rx0, ry0 + .12, s * 1.66]
        for t in (-1, 1): M.beam("wood", e + [-t * .10, -.12, 0], e + [t * .40, .52, 0], .075, .05, SUGI * 1.25, up=(0, 0, 1), g=g); M.box("gold", e + [t * .40, .52, 0], (.09, .035, .085), GOLD, rz(-t * 38), bevel=.006, g=g)      # chigi
    M.ridge(o + [rx0, ry0 - .03, zA - .02], o + [rx0, ry0 - .03, zB + .02], KAWARA, .22, .20, g=g)
    for i in range(5): q = o + [rx0, ry0 + .265, -1.12 + .56 * i]; M.lathe("wood", q, [(-.25, .055), (0, .07), (.25, .055)], SUGI * 1.3, 8, rot=rz(90), g=g); [M.lathe("gold", q + [s * .25, 0, 0], [(0, .058), (.03, .058)], GOLD, 8, rot=rz(-90 * s), g=g) for s in (-1, 1)]     # katsuogi
    for sz in (-1, 1): M.beam("wood", o + [-.92, .57, sz * .52], o + [-.92, 1.62, sz * .52], .10, .10, dark, g=g, caps=False)
    M.beam("wood", o + [-.92, 1.56, -1.0], o + [-.92, 1.56, 1.0], .09, .10, dark * 1.05, g=g); shimenawa_z(M, o + [-.98, 1.44, -.52], o + [-.98, 1.44, .52], .055, .08, g)
    for sz in (-1, 1): lights.append(chochin(M, o + [-1.02, 1.50, sz * .92], .11, .28, g=g))
    # a curtain with the waves of the islands
    f = west(*(o + [-.99, 0, -.86]));
    for a, b in ((0, .33), (1.39, 1.72)): banner(M, f, (a + b) / 2, 1.50, b - a, .34, g, crest=False)
    return lights


def shimenawa_z(M, a, b, r, sag, g=None):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 13); p = a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP); c = np.where((np.arange(13) % 2)[:, None] > 0, .72, 1.1); rr = r * (.6 + .6 * np.sin(np.pi * t))
    for i in range(12): M.tube("cloth", p[i:i + 2], rr[i:i + 2], ROPE * c[i], 6, 0.0, g)
    for q in (.2, .5, .8):
        o = a + (b - a) * q - UP * (sag * np.sin(np.pi * q) + r); w = .05
        for i in range(3): s = (-1) ** i * .025; k = np.array([[0, -.07 * i, -w + s], [0, -.07 * i, w + s], [0, -.07 * i - .09, w + s], [0, -.07 * i - .09, -w + s]]) + o - [.01, 0, 0]; M.add("cloth", k, np.repeat([[-1.0, .3, .0]], 4, 0), k[:, [2, 1]], [[0, 1, 2], [0, 2, 3]], WHITE, [.3 * i, .3 * i, .3 * i + .3, .3 * i + .3], g)


def banner(M, f, s, y, w, h, g=None, crest=True, sway=1.0):
    """White cloth with three deep blue waves below and, on large ones, a vermilion five-petalled blossom with a golden heart."""
    nx, ny = max(6, int(w / .05)), max(6, int(h / .05)); X, Y = np.meshgrid(np.linspace(-.5, .5, nx + 1), np.linspace(0, 1, ny + 1)); P = f(s + X * w, y - Y * h, .015 + .02 * np.sin(X * 9) * Y); c = np.broadcast_to(WHITE, P.shape).copy()
    for k in range(3):
        yy = .70 + .095 * k + .022 * np.sin(X * w / .11 * np.pi + k * 2); c[np.abs(Y - yy) < .030 + .012 * (h < .5)] = NAVY * 1.25
    if crest:
        qx, qy = X * w, (Y - .36) * h; r = np.hypot(qx, qy); a = np.arctan2(qx, -qy); R0 = min(w * .34, h * .24); pet = R0 * (.42 + .58 * np.abs(np.cos(a * 2.5)) ** .6); c[r < pet] = VERM; c[r < R0 * .22] = GOLD * 1.15
    M.sheet("cloth", P[::-1], c[::-1], Y[::-1] * sway, g, uv=np.stack([X * w, Y * h], -1)[::-1]); M.sheet("cloth", P[::-1] - f.out * .012, c[::-1] * .8, Y[::-1] * sway, g, flip=True, uv=np.stack([X * w, Y * h], -1)[::-1])


def gate(M, c, span=2.0, g=None):
    """神門: two posts, one beam and a narrow tiled roof across the last steps. Front to the west; people walk below it."""
    o = np.asarray(c, float); dark = SUGI * 1.15; s2 = span / 2 - .06
    for s in (-1, 1):
        p = o + [0, 0, s * s2]; M.box("stone", p + UP * .05, (.34, .22, .28), tone(GRANITE, .05), bevel=.04, g=g); M.beam("wood", p, p + UP * 1.98, .15, .15, dark, g=g); M.beam("wood", p + [.42, 0, 0], p + [.30, 1.30, 0], .09, .09, dark, g=g); M.beam("wood", p + [.0, 1.08, 0], p + [.38, 1.08, 0], .06, .08, dark, g=g)
        M.box("gold", p + UP * 1.70 - np.array([.08, 0, 0]), (.02, .10, .17), GOLD, bevel=.005, g=g)
    M.beam("wood", o + [0, 1.80, -s2 - .34], o + [0, 1.80, s2 + .34], .13, .20, dark * 1.08, g=g); M.beam("wood", o + [0, 2.03, -s2 - .26], o + [0, 2.03, s2 + .26], .20, .10, dark, g=g)
    for s in (-1, 1): M.box("gold", o + [0, 1.80, s * (s2 + .35)], (.14, .21, .025), GOLD, bevel=.005, g=g)
    zA, zB = -s2 - .46, s2 + .46
    M.kawara(o + [-.52, 2.10, zA], o + [-.52, 2.10, zB], o + [0, 2.42, zB], o + [0, 2.42, zA], KAWARA, sag=.03, lift=.06, g=g, nu=8, nv=3, thick=.06); M.kawara(o + [.52, 2.10, zB], o + [.52, 2.10, zA], o + [0, 2.42, zA], o + [0, 2.42, zB], KAWARA, sag=.03, lift=.06, g=g, nu=8, nv=3, thick=.06, discs=False)
    for s in (-1, 1): e = o + [0, 0, s * (s2 + .42)]; M.bar("wood", np.array([e + [-.50, 2.06, 0], e + [0, 2.34, 0], e + [.50, 2.06, 0]]), .05, .10, SUGI * 1.35, g=g)
    M.ridge(o + [0, 2.40, zA], o + [0, 2.40, zB], KAWARA, .16, .14, g=g)
    f = west(*(o + [-.09, 0, -s2])); banner(M, f, s2, 1.69, 1.15, .42, g, crest=True, sway=.8)
    return [chochin(M, o + [-.16, 1.74, s * (s2 + .24)], .12, .30, g=g) for s in (-1, 1)]


def drum(M, c, g=None):
    """潮見の太鼓: a small roofed stand, 2.5 m high; the skin faces south and shows the three waves."""
    o = np.asarray(c, float); dark = SUGI * 1.2; w, d = .40, .30
    for sx in (-1, 1):
        for sz in (-1, 1): M.beam("wood", o + [sx * (w + .07), 0, sz * (d + .05)], o + [sx * w, 1.98, sz * d], .085, .085, dark, g=g)
        M.beam("wood", o + [sx * (w + .03), .66, -d - .10], o + [sx * (w + .03), .66, d + .10], .07, .09, dark, g=g); M.beam("wood", o + [sx * w, 1.90, -d - .14], o + [sx * w, 1.90, d + .14], .07, .08, dark, g=g)
    for sz in (-1, 1): M.beam("wood", o + [-w - .16, .74, sz * (d - .02)], o + [w + .16, .74, sz * (d - .02)], .08, .08, dark, g=g); M.beam("wood", o + [-w - .14, 1.96, sz * d], o + [w + .14, 1.96, sz * d], .07, .08, dark, g=g); M.beam("wood", o + [-w, .20, sz * (d + .03)], o + [w, .20, sz * (d + .03)], .05, .06, dark, g=g)
    y = 1.17; a = np.linspace(-.5, .5, 9); L = .70; prof = np.stack([a * L, .33 + .085 * np.cos(a * np.pi)], 1); M.lathe("lacquer", o + UP * y, prof, rgb("#5b2620"), 16, rot=rx(90), g=g, cap=(False, False))
    for s in (-1, 1):
        q = o + [0, y, s * L * .5]; M.lathe("cloth", q, [(0, .33), (s * .012, .325)] if s > 0 else [(s * .012, .325), (0, .33)], rgb("#e9ddc2"), 16, rot=rx(90), g=g)
        for i in range(16): t = i * np.pi / 8; M.box("gold", o + [.348 * np.cos(t), y + .348 * np.sin(t), s * (L * .5 - .035)], (.035, .035, .035), GOLD * .8, bevel=.01, g=g)
    f = south(*(o + [0, y, L * .5 + .016])); th = np.linspace(0, np.pi, 7)
    for i, (cx, cy) in enumerate(((-.115, -.03), (.115, -.03), (0, .12))): q = np.concatenate([np.stack([np.cos(th) * .115, np.sin(th) * .115], 1), np.stack([np.cos(th[::-1]) * .070, np.sin(th[::-1]) * .070], 1)]) + [cx, cy - .05]; M.plate("cloth", f, q, .004, NAVY * 1.1, g=g)
    e = .62; q = lambda r, yy: [o + [-r, yy, r * .86], o + [r, yy, r * .86], o + [r, yy, -r * .86], o + [-r, yy, -r * .86]]; p, t = q(e, 2.0), q(.05, 2.40)
    for i in range(4): M.kawara(p[i], p[(i + 1) % 4], t[(i + 1) % 4], t[i], KAWARA, sag=.05, lift=.06, g=g, nu=5, nv=4, thick=.05, discs=i in (0, 3)); M.bar("roof", np.array([p[i] + UP * .07, (p[i] + t[i]) / 2 - UP * .015, t[i] + UP * .02]), .07, .06, KAWARA * 1.3, g=g)
    M.lathe("gold", o + UP * 2.38, [(0, .06), (.03, .08), (.06, .03), (.10, .05), (.16, .005)], rgb("#8fa08a"), 8, g=g)
    for s in (-1, 1): M.tube("wood", [o + [s * .12 + .52, .80, .30], o + [s * .12 + .56, .84, .62]], .022, PALE, 5, 0, g)
    return []


def kagura(M, c, g=None):
    """神楽の舞台: a low stage of pale boards; four fresh bamboo poles and a rope make it holy ground."""
    o = np.asarray(c, float)
    M.box("wood", o + UP * .045, (.98, .10, .98), SUGI, bevel=.02, g=g)
    for i in range(7): M.box("wood", o + [-.42 + .14 * i, .115, 0], (.128, .04, .98), tone(PALE * 1.12, .06), bevel=.008, g=g)
    P = [np.array([sx * .45, 0, sz * .45]) for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for p in P:
        h = 1.62 + R.uniform(-.05, .05); M.tube("wood", [o + p, o + p + UP * h * .5, o + p + UP * h], .026, rgb("#8aa35a"), 6, 0, g)
        for k in range(7): a = R.uniform(0, 6.28); q = o + p + UP * h * R.uniform(.80, 1.06); d = np.array([np.cos(a), R.uniform(-.2, .7), np.sin(a)]); s = np.cross(unit(d), UP) * .028; e = q + d * .20; M.add("leaf", [q - s, q + s, e], np.repeat([[0, 1.0, .2]], 3, 0), [[0, 0], [.05, 0], [0, .2]], [[0, 1, 2]], rgb("#86ad58") * R.uniform(.8, 1.2), .6, g); M.add("leaf", [q - s, q + s, e], np.repeat([[0, -1.0, .2]], 3, 0), [[0, 0], [.05, 0], [0, .2]], [[0, 1, 2]], rgb("#86ad58") * .7, .6, g)
    for i in range(4):
        a, b = o + P[i] + UP * 1.30, o + P[(i + 1) % 4] + UP * 1.30; t = np.linspace(0, 1, 7); M.tube("cloth", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * .06, UP), .020, ROPE, 5, 0, g)
        if i in (0, 3):
            for q in (.28, .72): shide(M, a + (b - a) * q - UP * .06 + np.array([0, 0, .015]), .20, g)


# --- shore things -------------------------------------------------------------------------------------------------------------
def boat(M, c, L=2.2, yaw=0, tilt=0, g=None, cargo=True, lamp=False, col=WOOD, pitch=0):
    """和船: flat-bottomed skiff with a raised bow. c = middle of the keel."""
    M.at = (ry(yaw) @ rx(tilt) @ rz(pitch), np.asarray(c, float)); n = 13; s = np.linspace(-1, 1, n); k = L / 2.2
    w = .40 * k * (1 - .30 * np.clip(-s, 0, 1) ** 2 - .93 * np.clip(s, 0, 1) ** 2.4); wb = w * .66; yt = .33 * k + .26 * k * np.clip(s, 0, 1) ** 2.2 + .06 * k * np.clip(-s, 0, 1) ** 2; yb = .02 + .30 * k * np.clip(s - .35, 0, 1) ** 1.6; X = s * L / 2; t = tone(col * 1.05, .04)
    side = lambda z, o=0.0: np.stack([np.stack([X + (.05 * k * s if r else 0), (yt if r else yb) + 0 * s, z * ((w if r else wb) - o)], 1) for r in (0, 1)])
    for z in (-1, 1):
        P = side(z); mid = (P[0] + P[1]) / 2 + np.stack([0 * s, 0 * s, z * .035 * k * np.ones(n)], 1); Q = np.stack([P[0], mid, P[1]]); T = np.stack([np.broadcast_to(t * q, (n, 3)) for q in (.72, 1.0, 1.12)]); M.sheet("wood", Q, T, .8, g, flip=z < 0); M.sheet("wood", Q - np.array([0, 0, z * .035]), T * .62, .2, g, flip=z > 0)
        M.bar("wood", P[1] + UP * .01, .055, .045, t * 1.25, g=g); M.bar("wood", (P[0] + P[1] * 1.6) / 2.6 + np.array([0, 0, z * .03]), .022, .03, SUGI, g=g)
    fl = np.stack([np.stack([X, yb + .035, z * wb * .97], 1) for z in (-1, 0, 1)]); M.sheet("wood", fl, t * .70, .2, g, flip=np.cross(fl[0, 1] - fl[0, 0], fl[1, 0] - fl[0, 0])[1] < 0); bt = fl - UP * .035; M.sheet("wood", bt, t * .5, .8, g, flip=np.cross(fl[0, 1] - fl[0, 0], fl[1, 0] - fl[0, 0])[1] >= 0)
    a = np.array([(-w[0], yt[0]), (w[0], yt[0]), (wb[0], yb[0]), (-wb[0], yb[0])]); M.plate("wood", west(X[0], 0, 0), a, .03, t * .9, g=g, back=True)
    for q in (-.55, .05, .50): i = int((q + 1) / 2 * (n - 1)); M.beam("wood", (X[i], yt[i] - .10 * k, -w[i] * .98), (X[i], yt[i] - .10 * k, w[i] * .98), .13 * k, .03, t * 1.1, g=g)
    M.beam("wood", (-L * .52, .42 * k, .10), (L * .18, .40 * k, -.16), .035, .035, PALE, g=g); M.beam("wood", (-L * .70, .30 * k, .15), (-L * .50, .42 * k, .10), .09, .025, PALE * .95, g=g)
    if cargo:
        for q, z in ((-.22, .10), (-.20, -.13)): M.lathe("wood", (q * L, .06, z * k), [(0, .10 * k), (.14 * k, .125 * k)], tone(PALE, .1), 9, g=g, cap=(True, False)); M.lathe("cloth", (q * L, .06 + .11 * k, z * k), [(0, .11 * k), (.03, .02)], rgb("#5f7f86"), 8, g=g, cap=(False, False))
        M.tube("cloth", [(.25 * L + .09 * np.cos(u), .10 + .004 * u, .09 * np.sin(u)) for u in np.linspace(0, 12, 26)], .018, ROPE, 4, 0, g)
    r = None
    if lamp:
        M.beam("wood", (-L * .40, .2, 0), (-L * .40, .92 * k, 0), .04, .04, SUGI, g=g); M.beam("wood", (-L * .40, .90 * k, 0), (-L * .31, .90 * k, 0), .03, .03, SUGI, g=g); r = chochin(M, (-L * .32, .90 * k, 0), .085, .20, g=g)
    m = M.at; M.at = None
    return None if r is None else m[0] @ r + m[1]


def nets(M, c, yaw=0, g="world"):
    """Fishing net hung up to dry on a rack, with glass floats."""
    at(M, c, yaw); t = tone(OLD, .06)
    for x in (-.62, .62): M.beam("wood", (x, 0, .16), (x, 1.22, 0), .055, .055, t, g=g); M.beam("wood", (x, 0, -.16), (x, 1.18, 0), .05, .05, t, g=g)
    M.beam("wood", (-.74, 1.18, 0), (.74, 1.18, 0), .05, .05, t, g=g)
    X, Y = np.meshgrid(np.linspace(-.56, .56, 9), np.linspace(0, 1, 6)); P = np.stack([X, 1.16 - Y * .92 - .09 * np.abs(np.sin(X * 5.6)) * Y, .03 + .20 * Y + .03 * np.sin(X * 11)], -1); c1 = rgb("#5d7480")
    for r in range(6): M.tube("cloth", P[r], .010 if r else .02, c1, 4, 0, g)
    for q in range(9): M.tube("cloth", P[:, q], .010, c1, 4, 0, g)
    for q in range(0, 9, 2): M.rock(P[-1, q] + [0, .0, .02], (.10, .10, .10), rgb("#7fb3ae") if q % 4 else rgb("#c98a4a"), kind="gold", sub=1, rough=.02, g=g)
    M.at = None


def barrel(M, c, r=.17, h=.34, g="world", water=False):
    c = np.asarray(c, float); t = tone(PALE * 1.0, .10); M.lathe("wood", c, [(0, r * .88), (h, r)], t, 10, g=g, cap=(False, False)); M.lathe("wood", c + UP * (h - .02), [(0, r * .9), (-.05, r * .86)], t * .6, 10, g=g, cap=(False, False))
    for q in (.22, .78): M.lathe("cloth", c + UP * h * q, [(0, r * (.90 + .1 * q) + .008), (.03, r * (.90 + .1 * q) + .010)], ROPE * .8, 10, g=g, cap=(False, False))
    M.lathe("cloth", c + UP * (h * .82), [(0, r * .86), (.02, .01)], rgb("#54797f") if water else rgb("#8f9a86"), 8, g=g, cap=(False, False))


def chest(M, c, yaw=0, g="world"):
    at(M, c, yaw); w, d, h = .56, .38, .24; t = tone(rgb("#7a4630"), .06)
    M.box("wood", (0, h / 2, 0), (w, h, d), t, bevel=.02, g=g, drop="D"); a = np.linspace(0, np.pi, 8)
    P = np.stack([np.stack([np.full(8, x), h + .16 * np.sin(a), -np.cos(a) * d / 2], 1) for x in (-w / 2, w / 2)], 1); M.sheet("wood", P, t * 1.1, g=g, flip=True)
    for s in (-1, 1): M.plate("wood", Frame((s * w / 2, 0, 0), (0, 0, -s)), np.stack([np.cos(a) * d / 2, h + .16 * np.sin(a)], 1), 0, t, g=g)
    for x in (-w / 2 + .03, 0, w / 2 - .03):
        Q = np.stack([np.stack([np.full(8, x + o), h + .175 * np.sin(a), -np.cos(a) * (d / 2 + .012)], 1) for o in (-.03, .03)], 1); M.sheet("gold", Q, GOLD, g=g, flip=True); M.box("gold", (x, h / 2, d / 2 + .005), (.06, h, .02), GOLD, bevel=.005, g=g)
    M.box("gold", (0, h, d / 2 + .02), (.12, .13, .04), GOLD * 1.1, bevel=.01, g=g); M.at = None


def stake(M, c, h, g="world", r=.05, rope=None):
    """みおつくし: a stake that shows where the sandbar runs when it is under water; the sea leaves its marks on it."""
    c = np.asarray(c, float); M.lathe("wood", c - UP * .3, [(0, r * 1.15), (h + .3, r)], tone(OLD * .95, .08), 7, rot=rx(R.uniform(-3, 3)) @ rz(R.uniform(-3, 3)), g=g, mask=1.0, cap=(False, True)); M.lathe("cloth", c + UP * (h - .16), [(0, r * 1.35), (.07, r * 1.35)], WHITE * .95, 7, g=g, cap=(False, False))


def crate(M, c, s=.32, yaw=0, g="world", h=None):
    at(M, c, yaw); h = h or s * .8; t = tone(PALE * .92, .10); M.box("wood", (0, h / 2, 0), (s, h, s * .8), t * .82, bevel=.012, g=g, drop="D")
    for x in (-s / 2 + .025, s / 2 - .025): M.box("wood", (x, h / 2, 0), (.055, h + .015, s * .8 + .03), t * 1.12, bevel=.01, g=g, drop="D")
    M.at = None


def driftwood(M, c, L=.9, yaw=0, r=.055, g="world"):
    a = np.radians(yaw); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]); c = np.asarray(c, float); t = np.linspace(-.5, .5, 7); col = tone(rgb("#a89a88"), .06)
    M.tube("wood", c + np.outer(t * L, d) + np.outer(np.sin(t * 5) * .06, q) + np.outer(r * .7 + .05 * (t + .5) ** 2, UP), r * np.array([.8, 1, 1.05, 1, .9, .7, .35]), col, 7, .3, g); M.tube("wood", [c + d * L * .12 + UP * r, c + d * L * .24 + q * .15 + UP * (r + .11), c + d * L * .30 + q * .22 + UP * (r + .20)], [r * .6, r * .45, r * .2], col * .95, 5, .3, g)


def fence(M, a, b, h=.62, g="world"):
    """竹垣: bamboo canes on two rails, tied with rope."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = int(L / .125); t = rgb("#8d8a5a")
    for k in range(n + 1): p = a + (b - a) * k / n; q = h * R.uniform(.92, 1.04); M.lathe("wood", p, [(-.1, .026), (q, .024)], tone(t, .12, .04), 5, g=g, cap=(False, True))
    for y in (.20, .74): M.beam("wood", a + UP * h * y, b + UP * h * y, .035, .045, t * .8, g=g, bevel=.01, step=1.2)
    for k in range(0, int(L / 1.25) + 1): p = a + (b - a) * min(1, k * 1.25 / L); M.lathe("wood", p - UP * .2, [(0, .055), (h * 1.12 + .2, .05)], tone(SUGI * 1.2, .06), 7, g=g)


def tamagaki(M, a, b, h=.58, g="world"):
    """玉垣: low fence of grey weathered posts behind the shrine."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(2, int(round(L / .34)))
    for k in range(n + 1):
        p = a + (b - a) * k / n; big = k % 4 == 0; M.box("wood", p + UP * (h * (.56 if big else .46)), (.10 if big else .065, h * (1.12 if big else .92), .10 if big else .065), tone(OLD * .86, .08), bevel=.012, g=g, drop="D")
        if big: M.box("wood", p + UP * (h * 1.13), (.15, .05, .15), tone(OLD * .7, .05), bevel=.015, g=g)
    for y in (.30, .74): M.beam("wood", a + UP * h * y, b + UP * h * y, .05, .055, OLD * .92, g=g, bevel=.01, step=1.0)


def seaweed(M, c, yaw=0, g="far", n=4):
    """海苔の簀: mats with dark sheets that dry on leaning frames."""
    for k in range(n):
        at(M, np.asarray(c, float) + ry(yaw) @ np.array([k * .92, 0, 0]), yaw); rot = rx(-24); M.box("wood", (0, .52, 0), (.84, .98, .03), rgb("#a59a63"), rot, bevel=.008, g=g)
        for i in range(3):
            for j in range(3): M.box("cloth", np.array([-.26 + .26 * i, .22 + .30 * j, 0]) @ np.eye(3) + rot @ np.array([0, (j - 1) * .0, .024]) + np.array([0, 0, -(.52 - (.22 + .30 * j)) * -.40]), (.21, .24, .012), tone(rgb("#2c3a34"), .12), rot, bevel=.003, g=g, drop="B")
        for s in (-1, 1): M.beam("wood", (s * .44, 0, .24), (s * .44, 1.05, -.22), .035, .035, SUGI, g=g); M.beam("wood", (s * .44, 0, -.42), (s * .44, .90, -.16), .03, .03, SUGI, g=g)
        M.at = None


# --- plants --------------------------------------------------------------------------------------------------------------------
def _dirs(n):
    i = np.arange(n) + .5; p = np.arccos(1 - 2 * i / n); t = np.pi * (1 + 5 ** .5) * i
    return np.stack([np.cos(t) * np.sin(p), np.cos(p), np.sin(t) * np.sin(p)], 1)


def puff(M, c, size, col, kind="leaf", g="world", n=46, s=.085, sub=1, core=.45, shade=True, under=.55):
    """A cushion of foliage: a dark core and small upturned leaves on it, light above, dark below."""
    c, size = np.asarray(c, float), np.asarray(size, float); col = np.asarray(col, float); v, f = [np.array(a) for a in __import__("mason")._ICO[sub]]; q = v * size / 2 * .90
    draw = lambda: M.add(kind, q + c, unit(v / size + UP * .02), np.stack([q[:, 0], q[:, 2]], 1), f, np.clip(col * (core + .30 * v[:, 1:2]), 0, 1), .25, g)
    if shade:
        k = len(M.shade); M.plain(draw, __import__("mason")._ICO[0][0] * (.66 + .36 * np.abs(np.sin(np.arange(12) * 2.4 + c[0] * 7 + c[2] * 5)))[:, None] * size / 2 + c, __import__("mason")._ICO[0][1], g, "rock", col * .8)
        if len(M.shade) > k: M.shade[k] = M.shade[k][:3] + (KIND[kind],)              # foliage: remembered as such for the light and the mirror
    else: draw()
    d = _dirs(n); d = d[d[:, 1] > -.55]; m = len(d); j = R.uniform(.90, 1.10, (m, 1)); p = c + d * size / 2 * j; a = unit(np.cross(d, R.normal(size=(m, 3)))); b = np.cross(d, a); w = s * R.uniform(.7, 1.35, (m, 1)); nn = unit(d / size * size.mean() + UP * .55)
    if M.soft(g): pick = np.arange(m) % 4 == 0; d, p, a, b, w, nn, j = d[pick], p[pick], a[pick], b[pick], w[pick] * 1.9, nn[pick], j[pick]; m = len(d)
    V = np.stack([p - a * w - b * w * .7, p + a * w - b * w * .7, p + a * w * .7 + b * w, p - a * w * .7 + b * w], 1).reshape(-1, 3); T = np.clip(col * R.uniform(.78, 1.26, (m, 1)) * (under + (1.12 - under) * (.5 + .5 * d[:, 1:2])) * (1 + R.uniform(-.07, .07, (m, 3))), 0, 1); i = np.arange(m)[:, None] * 4
    M.add(kind, V, np.repeat(nn, 4, 0), np.tile([[0, 0], [s * 2, 0], [s * 2, s * 2], [0, s * 2]], (m, 1)), np.concatenate([i + [0, 1, 2], i + [0, 2, 3]]), np.repeat(T, 4, 0), np.clip(.4 + .3 * d[:, 1].repeat(4), 0, 1), g)


def pine(M, c, h=2.3, lean=(.3, -.1), g="world", seed=0, spread=1.0):
    """黒松: a bent trunk with flat cushions, as the sea wind shapes it."""
    r = np.random.default_rng(seed + 100); c = np.asarray(c, float); L = np.array([lean[0], 0, lean[1]], float); t = np.linspace(0, 1, 7); side = np.array([-L[2], 0, L[0]]) + 1e-3; side = side / np.linalg.norm(side)
    pts = c - UP * .05 + np.outer(t, UP) * h * .90 + np.outer(t ** 1.3, L) * h * .55 + np.outer(np.sin(t * 5.0) * .085 * h, side); bark = tone(rgb("#5b4438"), .06); M.tube("wood", pts, np.linspace(.095, .034, 7) * (h / 2.2), bark, 7, .3, g)
    for k in range(3): a = r.uniform(0, 6.28); M.tube("wood", [c + [0, .10, 0], c + [np.cos(a) * .16, .02, np.sin(a) * .16], c + [np.cos(a) * .27, -.05, np.sin(a) * .27]], [.055, .04, .02], bark, 5, .3, g)
    top = pts[-1]; puff(M, top + UP * .05, np.array([.92, .40, .86]) * spread * h / 2.3, PINE * 1.08, g=g, n=64)
    for i, (f, a) in enumerate(((.45, .3), (.56, 2.5), (.68, 4.4), (.80, 1.4), (.90, 3.4))):
        a += r.uniform(-.4, .4) + seed; p = np.array([np.interp(f, t, pts[:, q]) for q in range(3)]); out = np.array([np.cos(a), .10, np.sin(a)]) * h * .235 * (1.25 - f * .55) * spread; e = p + out; M.tube("wood", [p, (p + e) / 2 - UP * .02, e], [.036, .028, .018], bark, 5, .3, g); puff(M, e + UP * .06, np.array([.74, .30, .66]) * r.uniform(.85, 1.15) * spread * h / 2.3, PINE * r.uniform(.92, 1.10), g=g, n=46)


def sakura(M, c, h=2.6, g="world", seed=1):
    r = np.random.default_rng(seed + 7); c = np.asarray(c, float); bark = rgb("#4d3a3a"); f = c + UP * h * .36 + np.array([.06, 0, -.04]); M.tube("wood", [c - UP * .05, c + UP * h * .18 + [-.03, 0, .02], f], [.13, .095, .085], bark, 8, .4, g); tips = []
    for i in range(5):
        a = i * 1.257 + r.uniform(-.25, .25) + seed; e = f + np.array([np.cos(a) * h * .30, h * r.uniform(.22, .34), np.sin(a) * h * .30]); m = (f + e) / 2 + UP * .06 * h; M.tube("wood", [f, m, e], [.07, .045, .022], bark, 6, .4, g); tips += [e, m + (e - f) * .15 + UP * .12]
    tips.append(f + UP * h * .46)
    for i, p in enumerate(tips): s = r.uniform(.80, 1.08) * h / 2.6 * (1.0 if i % 2 == 0 else .82); puff(M, p + UP * .06, np.array([.92, .60, .86]) * s, BLOSSOM * r.uniform(.96, 1.06), kind="bloom", g=g, n=84, s=.062, core=.72, under=.72)


def cedar(M, c, h=6.0, g="far", seed=0, col=CEDAR):
    r = np.random.default_rng(seed + 900); c = np.asarray(c, float); M.lathe("wood", c - UP * .3, [(0, h * .032), (h * .55, h * .018)], rgb("#5a4236"), 7, g=g, cap=(False, False)); n = 6
    for i in range(n):
        f = i / (n - 1); y = h * (.20 + .66 * f); rr = h * .165 * (1.05 - f) ** .8 + .10; t = col * r.uniform(.85, 1.15) * (.85 + .3 * f); seg = 9 if M.soft(g) else 13; a = np.linspace(0, 2 * np.pi, seg + 1) + r.uniform(0, 6); k = 1 + .22 * np.where(np.arange(seg + 1) % 2 == 0, 1, -1); k[-1] = k[0]
        rows = [(h * .235, .06, 1.25), (h * .11, .58, 1.0), (0.0, 1.0, .62)]; P = np.stack([np.stack([rr * q * k ** (q > .5) * np.cos(a), np.full(seg + 1, yy + (0 if q < .9 else 1) * -.05 * h * (k - 1)), rr * q * k ** (q > .5) * np.sin(a)], 1) + c + UP * y for yy, q, _ in rows]); T = np.stack([np.broadcast_to(np.clip(t * b, 0, 1), (seg + 1, 3)) for _, _, b in rows])
        M.plain(lambda: M.sheet("leaf", P, T, .15, g, flip=np.dot(np.cross(P[1, 1] - P[1, 0], P[2, 0] - P[1, 0]), P[1, 0] - (c + UP * y)) < 0), np.concatenate([P[-1, :-1:2], P[0, :1]]), [[j, (j + 1) % 7, 7] for j in range(7)], g, "rock", t)


def grass(M, c, s=.3, col="#7f8a4a", g="detail", n=8):
    c = np.asarray(c, float); V, N, U, T, F = [], [], [], [], []
    for i in range(n):
        a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]) * s * .055; L = s * R.uniform(.6, 1.2); o = c + d * s * .14 * R.random(); k = len(V)
        if M.soft(g):                       # from afar: a third of the blades, twice as wide, so that they do not flicker
            if i % 3: R.uniform(.9, 1.1, 3); continue
            q = q * 2.1
        for t, w in ((0, 1.3), (.55, 1.0), (1, .15)): p = o + d * L * .55 * t ** 1.6 + UP * L * (t - .18 * t * t); V += [p - q * w, p + q * w]; N += [unit(UP + d * .4)] * 2; U += [[0, L * t], [.05, L * t]]; T += [np.clip(rgb(col) * (.55 + .65 * t) * R.uniform(.9, 1.1), 0, 1)] * 2
        F += [[k, k + 1, k + 3], [k, k + 3, k + 2], [k + 2, k + 3, k + 5], [k + 2, k + 5, k + 4]]
    F = np.array(F); M.add("leaf", V, N, U, F, T, .5, g); M.add("leaf", V, -np.array(N) * [1, -1, 1], U, F, T, .5, g)


def reeds(M, c, h=.62, n=26, spread=.34, g="world", col="#8a9150"):
    """葦: stiff blades in a clump, some with a brown plume."""
    c = np.asarray(c, float); V, N, U, T, F = [], [], [], [], []
    for i in range(n):
        o = c + np.array([R.normal(0, spread * .5), 0, R.normal(0, spread * .5)]); a = R.uniform(0, 6.28); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([.866, 0, .5]) * h * .030; L = h * R.uniform(.6, 1.12); b = R.uniform(.05, .34); k = len(V); t0 = rgb(col) * R.uniform(.80, 1.18) * (1, R.uniform(.95, 1.06), .95)
        if M.soft(g):
            if i % 3: (R.uniform(.85, 1.15) if i % 4 == 0 else 0); continue
            q = q * 1.9
        for t, w in ((0, 1.0), (.4, 1.1), (.75, .75), (1, .12)): p = o + d * L * b * t ** 2 + UP * L * (t - .10 * b * t * t); V += [p - q * w, p + q * w]; N += [unit(UP * .9 + d * .3)] * 2; U += [[0, L * t], [.05, L * t]]; T += [np.clip(t0 * (.42 + .75 * t), 0, 1)] * 2
        for j in (0, 2, 4): F += [[k + j, k + j + 1, k + j + 3], [k + j, k + j + 3, k + j + 2]]
        if i % 4 == 0:
            p = o + d * L * b + UP * L * (1 - .10 * b); k = len(V); e = rgb("#9c7a56") * R.uniform(.85, 1.15); w = np.array([.866, 0, .5]) * h * .045
            V += [p - w - UP * .02, p + w - UP * .02, p + d * .05 + UP * h * .24]; N += [UP] * 3; U += [[0, 0], [.05, 0], [.02, .2]]; T += [e * .8, e * .8, e * 1.2]; F += [[k, k + 1, k + 2]]
    F = np.array(F); M.add("leaf", V, N, U, F, T, .7, g); M.add("leaf", V, np.array(N) * [1, 1, 1], U, F[:, ::-1], T, .7, g)
