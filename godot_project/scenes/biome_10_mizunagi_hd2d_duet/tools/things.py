"""What people built in the bay, at the size it would have beside a figure one metre tall: great torii, hall and gate of the shrine,
storehouses, tide drum tower, arched bridges, lanterns, boats, houses. Everything is made of its real parts: tiles, planks, posts."""
import numpy as np
from kit import *

VERM, VDARK = rgb("#bd4a30"), rgb("#84301f")
SUGI, WOOD, OLD, PALE = rgb("#46332a"), rgb("#7a5a44"), rgb("#94806a"), rgb("#b2946c")
PLASTER, KAWARA, IRON, GOLD = rgb("#dcd5c6"), rgb("#7b828b"), rgb("#3a3d44"), rgb("#c9a04e")
STONE, GRANITE = rgb("#948d80"), rgb("#a59e92")
NAVY, WHITE, PAPER, ROPE = rgb("#22386B"), rgb("#efe9dc"), rgb("#ffc27e"), rgb("#c0a263")
VERDI = rgb("#7f9a88")


def disc(r, n=10, a0=0.0): w = np.arange(n) * 2 * np.pi / n + a0; return np.stack([np.cos(w), np.sin(w)], 1) * r


# --- lanterns ---------------------------------------------------------------------------------------------------------------------
def chochin(M, p, r=.13, h=.32, g=None, power=1.0, band=VERM, seg=None):
    """Paper lantern hanging from p, with its bamboo ribs. The paper glows in the evening. Returns its middle."""
    p = np.asarray(p, float); c = p - UP * (.10 * h / .32 + h / 2); n = 15 if h > .5 else 9; y = np.linspace(-.5, .5, n); a = np.sqrt(np.clip(1 - (y * 1.70) ** 2, .12, 1)) * (1 - .045 * (np.arange(n) % 2)); seg = seg or (18 if h > .5 else 12)
    M.lathe("iron", c + UP * h * .5, [(-.02 * h / .3, r * .58), (.03 * h / .3, r * .58), (.05 * h / .3, r * .34)], IRON * .6, seg, g=g, sharp=True); M.lathe("iron", c - UP * h * .5, [(-.05 * h / .3, r * .40), (-.035 * h / .3, r * .54), (.02 * h / .3, r * .54)], IRON * .6, seg, g=g, sharp=True)
    M.lathe("glow", c, np.stack([y * h, r * a], 1), PAPER, seg, mask=power, g=g, cap=(False, False))
    if h > .25:
        for q in (-.17, .15): M.lathe("cloth", c, [(q * h - .018 * h / .3, r * 1.0), (q * h, r * 1.03), (q * h + .018 * h / .3, r * 1.0)], band * .92, seg, g=g, cap=(False, False))
    M.tube("cloth", [p + UP * .02, c + UP * h * .52], .010 + .01 * h, SUGI * .6, 5, g=g); M.tube("cloth", [c - UP * h * .52, c - UP * (h * .52 + .10 * h / .3), c - UP * (h * .52 + .20 * h / .3)], [r * .10, r * .16, r * .20], band * .8, 6, 0.0, g)
    return c


def lantern_post(M, c, side=1, h=2.7, g="world", sea=0.0):
    """提灯柱: a charred post with an arm, a small tiled roof and one lantern."""
    c = np.asarray(c, float); t = tone(SUGI * 1.15, .08); M.box("stone", c + UP * .07, (.36, .24, .36), tone(GRANITE, .08), bevel=.03, jit=.01, g=g); M.beam("wood", c, c + UP * h, .125, .125, t, g=g, mask=sea)
    M.beam("wood", c + [-side * .20, h - .16, 0], c + [side * .62, h - .16, 0], .08, .10, t, g=g); M.tube("wood", [c + [0, h - .72, 0], c + [side * .22, h - .52, 0], c + [side * .40, h - .22, 0]], .030, t, 6, 0, g)
    for s in (-1, 1): M.kawara(c + [side * .20 - s * .56, h + .02, s * .28], c + [side * .20 + s * .56, h + .02, s * .28], c + [side * .20 + s * .56, h + .19, 0], c + [side * .20 - s * .56, h + .19, 0], KAWARA, g=g, pitch=.16, row=.16, thick=.05, fine=False, ends=False)
    M.beam("roof", c + [side * .20 - .60, h + .22, 0], c + [side * .20 + .60, h + .22, 0], .09, .08, KAWARA * 1.1, g=g); p = chochin(M, c + [side * .48, h - .21, 0], .185, .46, g=g); M.box("iron", c + [0, .80, .068], (.14, .12, .012), IRON, bevel=.004, g=g); M.beam("wood", c + [0, h - .02, -.24], c + [0, h - .02, .24], .06, .07, t, g=g)
    return p


def stone_lantern(M, c, h=2.0, g=None):
    """春日灯籠: six-sided, with a light behind paper. Returns the light."""
    c = np.asarray(c, float); k = h / 1.32; t = tone(GRANITE * .96, .05); L = lambda y, prof, tt, seg=6, **q: M.lathe("stone", c + UP * y * k, [(a * k, r * k) for a, r in prof], tt, seg, g=g, phase=np.pi / 6, sharp=True, **q)
    L(0, [(-.04, .27), (.08, .27), (.10, .245), (.13, .22)], t * .9, mask=.6); L(.12, [(0, .19), (.04, .205), (.08, .13)], t, mask=.4); M.lathe("stone", c + UP * .20 * k, np.array([(0, .098), (.05, .088), (.22, .082), (.235, .102), (.265, .102), (.28, .082), (.50, .090)]) * k, t * .96, 14, g=g, mask=.3)
    L(.70, [(0, .10), (.05, .21), (.10, .235), (.125, .20)], t * 1.03); L(.82, [(0, .137), (.24, .137)], t * .92)
    for i in range(6):
        a = i * np.pi / 3 + np.pi / 3; d = np.array([np.cos(a), 0, np.sin(a)]); f = Frame(c + d * .1190 * k + UP * .94 * k, np.cross(UP, d)); M.plate("glow", f, np.array([(-.044, -.085), (.044, -.085), (.044, .085), (-.044, .085)]) * k, .003, PAPER, mask=.95, g=g)
        for q in (-1, 0, 1): M.beam("wood", f(q * .030 * k, -.085 * k, .008), f(q * .030 * k, .085 * k, .008), .010, .010, SUGI, g=g, up=f.out, caps=False)
        for q in (-.03, .03): M.beam("wood", f(-.044 * k, q * k, .008), f(.044 * k, q * k, .008), .010, .010, SUGI, g=g, up=f.out, caps=False)
    n = 7; a = np.linspace(0, 2 * np.pi, 37) + np.pi / 6; six = 1 / np.cos((a - np.pi / 6) % (np.pi / 3) - np.pi / 6) * np.cos(np.pi / 6); q = np.linspace(0, 1, n)[:, None]; rr = .07 + .285 * q; tip = (six - six.min()) / (six.max() - six.min()); yy = 1.23 - .17 * q ** .8 + .042 * q ** 3 * tip[None] ** 1.5
    P = np.stack([rr * six[None] * np.cos(a), yy + 0 * a, rr * six[None] * np.sin(a)], -1) * k + c; M.sheet("stone", P, t * 1.05, .5, g); low = P * 1.0; low[..., 1] = np.minimum(P[..., 1] - .035 * k, c[1] + 1.105 * k); M.sheet("stone", low, t * .8, .1, g, flip=True); M.sheet("stone", np.stack([P[-1], low[-1]]), t * 1.0, .3, g)
    M.lathe("stone", c + UP * 1.22 * k, np.array([(0, .06), (.02, .075), (.05, .070), (.075, .045), (.11, .035), (.15, .008)]) * k, t, 10, g=g); return c + UP * .94 * k


# --- rope and paper ----------------------------------------------------------------------------------------------------------------
def shide(M, p, s=.22, g=None, fr=None):
    """Folded white paper on a rope: a zigzag of four pieces, moving with the wind."""
    y = 0.0; f = fr or south(*p); f = Frame(p, f.r)
    for i in range(4):
        w, h = s * .42, s * .40; o = (-1) ** i * s * .13; q = np.array([(o - w / 2, y), (o + w / 2, y), (o + w / 2 - s * .06, y - h), (o - w / 2 - s * .06, y - h)]); y -= h * .80; t = min(1, .25 + i * .25)
        for sg in (1, -1): M.add("cloth", f(q[:, 0], q[:, 1], np.full(4, .012 * i + .002 * sg)), np.repeat((f.out * sg + UP * .3)[None], 4, 0), q, [[0, 1, 2], [0, 2, 3]], WHITE * (1.02 - .05 * i), [t - .25, t - .25, t, t], g)


def shimenawa(M, a, b, r=.085, sag=.22, g=None, papers=4, thick_mid=1.35, seg=16, paper=.30, tassel=.24, twist=1.25):
    """Straw rope of three twisted strands, thick in the middle."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(16, int(L / (r * .55))); t = np.linspace(0, 1, n + 1); p = a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP); rr = r * (.55 + (thick_mid - .55) * np.sin(np.pi * t)); d = unit(np.gradient(p, axis=0)); s = unit(np.cross(d, UP)); u = np.cross(s, d)
    k = np.linspace(0, 2 * np.pi, seg + 1); ph = np.cumsum(np.concatenate([[0], np.linalg.norm(np.diff(p, axis=0), axis=1)]) / rr / twist * 1.0)[:, None]; lob = .76 + .34 * np.abs(np.cos((k[None] + ph) * 1.5)) ** .55; ring = np.cos(k)[None, :, None] * s[:, None] + np.sin(k)[None, :, None] * u[:, None]; v = p[:, None] + ring * (rr[:, None] * lob)[..., None]
    c = ROPE * (.26 + .86 * (lob[..., None] - .76) / .34) * (1 + (fbm(v * 9, 2, 3)[..., None] - .5) * .3); run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); uv = np.stack([run[:, None] + 0 * k[None], (k[None] + ph) * r], -1)
    M.sheet("straw", v, np.clip(c, 0, 1), 0.0, g, flip=np.dot(np.cross(v[0, 1] - v[0, 0], v[1, 0] - v[0, 0]), ring[0, 0]) < 0, uv=uv); f = Frame(a, unit(b - a) * [1, 0, 1])
    for i in range(papers):
        q = (i + .5) / papers; R_ = r * (.55 + (thick_mid - .55) * np.sin(np.pi * q)); o = a + (b - a) * q - UP * (np.sin(np.pi * q) * sag + R_ * .7); shide(M, o + f.out * R_ * .75, paper, g, f)
        if i < papers - 1:
            q = (i + 1) / papers; R_ = r * (.55 + (thick_mid - .55) * np.sin(np.pi * q)); o = a + (b - a) * q - UP * (np.sin(np.pi * q) * sag + R_ * .8); M.lathe("straw", o - UP * tassel, [(0, tassel * .36), (tassel * .5, tassel * .26), (tassel * .9, tassel * .14), (tassel, tassel * .10)], ROPE * .92, 12, g=g); M.lathe("straw", o - UP * tassel * .18, [(-.02, tassel * .17), (.02, tassel * .17)], ROPE * .6, 10, g=g, cap=(False, False))


def cap(M, f, s, y, w, h, g, d=.012, col=GOLD):
    """Gilt metal cap on the end of a beam, with a raised rim."""
    M.box("gold", f(s, y, d / 2), (w + .02, h + .02, d), col * .92, f.m, bevel=.004, g=g); M.box("gold", f(s, y, d + .004), (w * .62, h * .62, .012), col * 1.08, f.m, bevel=.004, g=g)


# --- the great torii --------------------------------------------------------------------------------------------------------------------
def torii(M, c, g=None):
    """海の大鳥居: 7.8 m above the sandbar, 11.3 m from tip to tip, pillars of whole trunks 5.0 m apart, four props. Faces north and
    south. The mask marks what the sea reaches; the shader paints shells, weed and the water line there. Returns its lanterns."""
    x, y, z = c; lights = []; o = np.array([x, y, z], float); reach = lambda h: float(np.clip((.95 - h) / .3, 0, 1))
    for s in (-1, 1):
        foot = o + [s * 2.5, 0, 0]; lean = rz(s * 1.5); hh = np.array([-.4, -.05, .15, .40, .75, 1.2, 1.9, 2.8, 3.8, 4.9, 6.02]); rr = np.array([.56, .555, .53, .50, .47, .445, .425, .405, .39, .375, .365])
        M.lathe("lacquer", foot, np.stack([hh, rr], 1), np.array([VERM * (1.0 if h > .8 else .9) for h in hh]), 30, rot=lean, mask=np.array([reach(h) for h in hh]), g=g, wob=.05, cap=(False, True))
        for h, w, q in ((.98, .035, .468), (1.16, .02, .462)): M.lathe("gold", foot, [(h - w, q), (h - w * .7, q + .014), (h + w * .7, q + .012), (h + w, q - .004)], rgb("#a98a4c"), 30, rot=lean, g=g, cap=(False, False))
        top = foot + lean @ np.array([0, 6.0, 0]); M.lathe("iron", top, [(-.06, .40), (.0, .50), (.05, .53), (.17, .53), (.20, .47), (.24, .44)], IRON * .62, 30, rot=lean, g=g)
        for sz in (-1, 1):                                                                       # 袖柱, each with a little roof of its own
            q = foot + [0, 0, sz * 1.0]; hh2 = np.array([-.35, .0, .3, .6, 1.0, 2.0, 3.42]); M.lathe("lacquer", q, np.stack([hh2, [.205, .20, .19, .182, .176, .170, .165]], 1), VERM * .98, 16, mask=np.array([reach(h) for h in hh2]), g=g, wob=.03, cap=(False, True))
            t = q + UP * 3.42; M.box("lacquer", t + UP * .05, (.52, .10, .52), VERM * .95, bevel=.02, g=g); M.box("wood", t + UP * .13, (.40, .08, .40), SUGI, bevel=.01, g=g); w, r0 = .50, .30
            for e in (-1, 1): M.kawara(t + [e * w, .17, -e * -w], t + [e * w, .17, -e * w], t + [0, .17 + r0, -e * w], t + [0, .17 + r0, e * w], KAWARA, sag=.02, g=g, pitch=.17, row=.19, thick=.05, fine=True, ends=False)
            M.ridge(t + [0, .15 + r0, -w - .02], t + [0, .15 + r0, w + .02], KAWARA, .13, .13, g=g, n=1)
            for e in (-1, 1): M.plate("wood", (south if e > 0 else north)(*(t + [0, .15, e * (w - .05)])), [(-w + .06, 0), (w - .06, 0), (0, r0 - .03)], .03, SUGI * 1.2, g=g)
        for h in (1.72, 2.92):                                                                    # 控貫 through pillar and props
            M.beam("lacquer", foot + [0, h, -1.48], foot + [0, h, 1.48], .15, .28, VERM * .97, g=g, step=.5, bevel=.02)
            for e in (-1, 1):
                cap(M, (south if e > 0 else north)(*(foot + [0, h, e * 1.48])), 0, 0, .15, .28, g)
                for k in (-1, 1): M.box("iron", foot + [0, h + .17, e * (.52 if k < 0 else .78)], (.11, .07, .16), IRON * .8, rx(-k * 7), bevel=.008, g=g)
            if h > 2: [lights.append((chochin(M, foot + [0, h - .14, e * 1.38], .17, .42, g=g), .55, 3.4, .10)) for e in (-1, 1)]
    # 貫 with wedges and gilt ends
    yn = y + 4.62; M.beam("lacquer", (x - 3.92, yn, z), (x + 3.92, yn, z), .26, .50, VERM, g=g, step=.6, bevel=.03)
    for s in (-1, 1):
        cap(M, (east if s > 0 else west)(x + s * 3.92, yn, z), 0, 0, .26, .50, g)
        for e in (-1, 1): M.box("iron", (x + s * 2.42 + e * .54, yn + .30, z), (.30, .11, .22), IRON * .8, rz(e * -9), bevel=.014, g=g)
        lights.append((chochin(M, (x + s * 3.46, yn - .24, z), .34, .92, g=g), 2.1, 7.5, .22))
    n = 27; t = np.linspace(-1, 1, n); rise = lambda q: .62 * np.abs(q) ** 2.6; yb = y + 6.24
    P = lambda half, h: np.stack([x + t * half, yb + h + rise(t * half / 5.6), np.full(n, z)], 1)
    M.bar("lacquer", P(4.75, .21), .44, .40, VERM * .96, g=g, bevel=.025); M.bar("lacquer", P(5.15, .60), .58, .40, VERM, g=g, bevel=.03); M.bar("wood", P(5.32, .835), 1.02, .07, SUGI * 1.2, g=g, bevel=.01); M.bar("gold", P(5.16, .455), .60, .035, rgb("#a98a4c"), g=g, bevel=.004)
    for s in (-1, 1):
        for half, h, w, hh in ((5.15, .60, .58, .40), (4.75, .21, .44, .40)): e = P(half, h)[0 if s < 0 else -1]; f = (east if s > 0 else west)(*e); f.r, f.out = f.r, rz(s * 14) @ f.out; f.m = np.stack([f.r, np.cross(f.out, f.r), f.out], 1); cap(M, f, 0, 0, w, hh, g)
    def roof(sd):                                                                                   # 反増: the roof follows the beam
        def at(u, v):
            u, v = np.broadcast_arrays(u, v); q = (2 * u - 1) * sd; return np.stack([x + q * 5.62, yb + .90 + rise(q) + v * .46 - .05 * np.sin(np.pi * v), z + sd * (.74 * (1 - v))], -1)
        return at
    for sd in (1, -1): f = roof(sd); M.kawara(f(0., 0.), f(1., 0.), f(1., 1.), f(0., 1.), KAWARA, g=g, pitch=.25, row=.27, thick=.08, shape=f)
    q = np.linspace(-1, 1, 25); M.ridge((x - 5.6, 0, z), (x + 5.6, 0, z), KAWARA, .30, .26, g=g, n=2, bend=np.stack([x + q * 5.66, yb + 1.32 + rise(q), np.full(25, z)], 1))
    for s in (-1, 1): e = np.array([x + s * 5.58, yb + .84 + rise(1.0), z]); M.plate("lacquer", (east if s > 0 else west)(*e), [(-.70, .02), (.70, .02), (.04, .44), (-.04, .44)], .05, VERM * .9, d0=-.05, g=g, bevel=.012)
    # 額束 with a plain lacquered panel (no letters)
    M.beam("lacquer", (x, yn + .22, z), (x, yb + .04, z), .40, .30, VERM * .95, g=g); f = south(x, yn + .70, z + .16)
    for ff in (f, north(x, yn + .70, z - .16)): M.box("wood", ff(0, 0, .04), (.86, 1.02, .07), SUGI * .7, ff.m @ rx(-7), bevel=.02, g=g); [M.box("gold", ff(a, b, .085), (w_, h_, .03), GOLD, ff.m @ rx(-7), bevel=.008, g=g) for a, b, w_, h_ in ((0, .48, .92, .07), (0, -.48, .92, .07), (.43, 0, .07, .96), (-.43, 0, .07, .96))]; M.plate("gold", ff, disc(.17, 5, np.pi / 2), .02, GOLD * .9, d0=.085, g=g, bevel=.006)
    shimenawa(M, (x - 2.12, yn - .30, z), (x + 2.12, yn - .30, z), .20, .44, g=g, papers=4, thick_mid=1.45, seg=18, paper=.62, tassel=.50); return lights


# --- the arched bridge -----------------------------------------------------------------------------------------------------------------
def bridge(M, x0, x1, zc, deck, floor, g=None):
    """朱の反橋: bare planks, vermilion rails with bronze caps, legs in the water. deck(x) = height of the boards."""
    hw = .485; n = int(round((x1 - x0) / .135)); e = np.linspace(x0, x1, n + 1)
    for i in range(n): a, b = e[i], e[i + 1]; ya, yb = float(deck(a)), float(deck(b)); M.box("wood", ((a + b) / 2, (ya + yb) / 2 - .030, zc + R.uniform(-.012, .012)), (np.hypot(b - a, yb - ya) - .010, .06, hw * 2 + R.uniform(-.03, .03)), tone(PALE * rgb("#e6d6c0") * 1.05, .14, .03), rz(np.degrees(np.arctan2(yb - ya, b - a)) + R.uniform(-.5, .5)), bevel=.008, jit=.003, g=g, ga=2)
    xs = np.linspace(x0 + .02, x1 - .02, 31); Y = deck(xs); ln = lambda h, z: np.stack([xs, Y + h, np.full(31, z)], 1)
    for s in (-1, 1):
        z = zc + s * (hw + .035); M.bar("lacquer", ln(-.17, z), .13, .26, VDARK * 1.25, g=g, bevel=.02); M.bar("lacquer", ln(.05, z), .11, .07, VERM, g=g); M.bar("lacquer", ln(.29, z), .055, .060, VERM * .96, g=g); M.tube("lacquer", ln(.52, z), .046, VERM * 1.02, 10, 0, g)
        k = max(4, int(round((x1 - x0) / .62))); px = np.linspace(x0 + .10, x1 - .10, k + 1)
        for i, p in enumerate(px):
            big = i in (0, k) or i == k // 2; yy = float(deck(p)); w = .115 if big else .062; M.beam("lacquer", (p, yy - .24, z), (p, yy + (.62 if big else .50), z), w, w, VERM, g=g, bevel=.014)
            if big: M.lathe("gold", (p, yy + .62, z), [(0, .070), (.02, .074), (.05, .070), (.055, .050), (.085, .050), (.09, .068), (.13, .072), (.17, .058), (.21, .026), (.245, .004)], VERDI, 12, g=g); M.lathe("gold", (p, yy + .02, z), [(0, .088), (.05, .088)], VERDI * .9, 4, g=g, phase=np.pi / 4, sharp=True)
            elif i < k: M.box("lacquer", (p, yy + .41, z), (.10, .05, .07), VERM * .95, bevel=.01, g=g)
    M.bar("wood", ln(-.13, zc), .16, .14, SUGI * 1.1, g=g)
    for f in (.20, .5, .80):
        p = x0 + (x1 - x0) * f; yy = float(deck(p)); dy = yy - floor
        for s in (-1, 1): M.lathe("lacquer", (p, floor - .3, zc + s * .42), [(0, .105), (.3 - floor - .05, .100), (.3 - floor + .15, .097), (dy + .06, .092)], VDARK * 1.3, 14, rot=rx(s * 3), g=g, mask=np.array([1, 1, 0, 0]), cap=(False, False)); M.lathe("gold", (p, .16, zc + s * .47), [(-.02, .108), (.03, .106)], VERDI * .8, 14, rot=rx(s * 3), g=g, cap=(False, False))
        M.beam("lacquer", (p, yy - .36, zc - .74), (p, yy - .36, zc + .74), .13, .17, VDARK * 1.3, g=g); M.beam("lacquer", (p, .02, zc - .66), (p, .02, zc + .66), .07, .13, VDARK * 1.2, g=g)
        for s in (-1, 1): cap(M, (south if s > 0 else north)(p, yy - .36, zc + s * .74), 0, 0, .13, .17, g, col=VERDI * 1.1)


# --- buildings --------------------------------------------------------------------------------------------------------------------------
def boards(M, fr, s0, s1, y0, y1, tint=SUGI, g=None, w=.17, d=.0):
    """焼杉: upright charred boards with cover strips."""
    n = max(1, int(round((s1 - s0) / w))); p = (s1 - s0) / n
    for i in range(n): M.box("cedar", fr(s0 + p * (i + .5), (y0 + y1) / 2, .010 + d), (p - .006, y1 - y0, .022), tone(tint, .18), fr.m, bevel=.004, drop="B", g=g, ga=1)
    for i in range(1, n): M.box("cedar", fr(s0 + p * i, (y0 + y1) / 2, .028 + d), (.030, y1 - y0, .020), tone(tint * .92, .14), fr.m, bevel=.005, drop="B", g=g, ga=1)


def lattice(M, fr, s0, s1, y0, y1, nx, ny, g=None, col=SUGI, glow=.6, d=.0, bar=.022, paper=rgb("#ffcf8e")):
    """A window of paper behind wooden bars; the light behind it comes on in the evening."""
    if glow > 0: M.plate("glow", fr, [(s0, y0), (s1, y0), (s1, y1), (s0, y1)], .004, paper, d0=d, mask=glow, g=g)
    for i in range(1, nx): s = s0 + (s1 - s0) * i / nx; M.beam("wood", fr(s, y0, d + .018), fr(s, y1, d + .018), bar, bar, col * .95, up=fr.out, g=g, caps=False, bevel=.003, step=2)
    for i in range(1, ny): y = y0 + (y1 - y0) * i / ny; M.beam("wood", fr(s0, y, d + .015), fr(s1, y, d + .015), bar * .9, bar * .8, col * .9, up=fr.out, g=g, caps=False, bevel=.003, step=2)
    for a, b, c_, e in ((s0, y0, s1, y0), (s0, y1, s1, y1), (s0, y0, s0, y1), (s1, y0, s1, y1)): M.beam("wood", fr(a, b, d + .02), fr(c_, e, d + .02), bar * 2.4, bar * 1.7, col * 1.05, up=fr.out, g=g, caps=False, bevel=.005, step=2)


def namako(M, fr, L, y0, y1, g=None, cell=.34, d=.0):
    """海鼠壁: square dark tiles set on their corner, with raised joints of white plaster."""
    M.plate("roof", fr, [(0, y0), (L, y0), (L, y1), (0, y1)], .012, KAWARA * .72, d0=d, g=g); h = y1 - y0; n = int(np.ceil((L + h) / cell)) + 1
    for k in range(-n, n + 1):
        for s in (1, -1):
            c = k * cell; a0, a1 = (c, c + h) if s > 0 else (c + h, c); t0, t1 = 0.0, 1.0            # clip the diagonal to the wall
            for lo in (0.0, L):
                f0, f1 = (a0 - lo) * (1 if lo == 0 else -1), (a1 - lo) * (1 if lo == 0 else -1)
                if f0 < 0 and f1 < 0: t0, t1 = 1, 0
                elif f0 < 0: t0 = max(t0, f0 / (f0 - f1))
                elif f1 < 0: t1 = min(t1, f0 / (f0 - f1))
            if t1 - t0 < .05: continue
            M.beam("plaster", fr(a0 + (a1 - a0) * t0, y0 + h * t0, d + .018), fr(a0 + (a1 - a0) * t1, y0 + h * t1, d + .018), .050, .030, PLASTER * 1.02, up=fr.out, g=g, caps=False, bevel=.012, step=2)
    for y in (y0, y1): M.beam("plaster", fr(0, y, d + .015), fr(L, y, d + .015), .055, .04, PLASTER, up=fr.out, g=g, caps=False, bevel=.01)


def gable_roof(M, x0, x1, z0, z1, eave, top, axis, over, g, tint=KAWARA, sag=.10, lift=.08, real=True, pitch=.25, row=.28, ridge=.30, barge=PLASTER, both=True, fine=True):
    """Roof with two slopes over the plan x0..x1, z0..z1. axis = direction of the ridge."""
    xm, zm = (x0 + x1) / 2, (z0 + z1) / 2; f = (lambda *a, **k: M.kawara(*a, g=g, pitch=pitch, row=row, **k)) if real else (lambda *a, **k: M.slope(*a, g=g, **{q: v for q, v in k.items() if q in ("sag", "lift", "thick")}))
    ex, ez = over if np.ndim(over) else (over, over)
    if axis == "x": A = [np.array([[x0 - ex, eave, z1 + ez], [x1 + ex, eave, z1 + ez], [x1 + ex, top, zm], [x0 - ex, top, zm]]), np.array([[x1 + ex, eave, z0 - ez], [x0 - ex, eave, z0 - ez], [x0 - ex, top, zm], [x1 + ex, top, zm]])]; ends = [np.array([x0 - ex, top, zm]), np.array([x1 + ex, top, zm])]
    else: A = [np.array([[x0 - ex, eave, z0 - ez], [x0 - ex, eave, z1 + ez], [xm, top, z1 + ez], [xm, top, z0 - ez]]), np.array([[x1 + ex, eave, z1 + ez], [x1 + ex, eave, z0 - ez], [xm, top, z0 - ez], [xm, top, z1 + ez]])]; ends = [np.array([xm, top, z0 - ez]), np.array([xm, top, z1 + ez])]
    for k, q in enumerate(A):
        if k and not both: M.slope(*q, tint, sag=sag, lift=lift, thick=.10, g=g)                                   # the side that looks away
        else: f(*q, tint, sag=sag, lift=lift, thick=.10, **({} if not real else dict(ends=k == 0 or both, fine=fine)))
    M.ridge(ends[0] - UP * .04, ends[1] - UP * .04, tint, ridge, ridge * .8, g=g, n=3 if real else 2, sag=lift * .8)
    v = np.linspace(0, 1, 7)
    for s in (0, 1):                                                                                           # bargeboards
        for q in A: e = (q[0], q[3]) if (np.abs(q[0] - ends[s])[0 if axis == "x" else 2] < .01) else (q[1], q[2]); w = unit(ends[s] - ends[1 - s]); pr = e[0] + (e[1] - e[0]) * v[:, None] + np.outer(lift * (1 - v) ** 1.5 - sag * np.sin(np.pi * v) * (1 - .35 * v), UP) - UP * .16 - w * .05; M.bar("plaster" if barge is PLASTER else "wood", pr, .07, .20, barge, g=g, bevel=.01)
    return A


def kura(M, x, z, w=1.92, d=1.92, h=3.35, g=None):
    """白壁の蔵: two storeys of white plaster, dark lattice wall below, thick eaves, iron-bound door to the south."""
    x0, x1, z0, z1 = x - w / 2, x + w / 2, z - d / 2, z + d / 2; F = [south(x0, 0, z1), west(x0, 0, z0), east(x1, 0, z1), north(x1, 0, z0)]; W_ = [w, d, d, w]
    M.box("stone", (x, .06, z), (w + .14, .26, d + .14), tone(STONE * .95, .05), bevel=.03, g=g); M.box("plaster", (x, h / 2 + .1, z), (w - .01, h - .1, d - .01), PLASTER, bevel=.02, g=g, drop="D")
    for k, (f, L) in enumerate(zip(F, W_)):
        namako(M, f, L, .19, 1.32, g) if k < 3 else boards(M, f, 0, L, .19, 1.3, g=g); M.beam("plaster", f(-.03, 1.92, .02), f(L + .03, 1.92, .02), .07, .06, PLASTER * .98, up=f.out, g=g, caps=False, bevel=.02)
        for q, (hh, dd) in enumerate(((h - .30, .05), (h - .19, .11), (h - .08, .18))): M.beam("plaster", f(-dd, hh, dd / 2), f(L + dd, hh, dd / 2), dd + .02, .115, PLASTER * (.98 - .02 * q), up=f.out, g=g, caps=False, bevel=.03, step=.6)       # 鉢巻
    for f, L in ((F[1], d), (F[0], w)):                                                                          # small shuttered windows under the eaves
        M.box("iron", f(L / 2, 2.52, .01), (.40, .46, .03), IRON * .5, f.m, bevel=.006, g=g)
        for q in range(5): M.beam("iron", f(L / 2 - .16 + .08 * q, 2.30, .035), f(L / 2 - .16 + .08 * q, 2.74, .035), .020, .020, IRON * 1.3, g=g, up=f.out, caps=False, step=2)
        M.box("plaster", f(L / 2, 2.80, .08), (.62, .07, .18), PLASTER, f.m, bevel=.02, g=g); M.box("plaster", f(L / 2, 2.24, .05), (.56, .06, .11), PLASTER, f.m, bevel=.015, g=g)
        for s in (-1, 1): M.box("plaster", f(L / 2 + s * .33, 2.52, .09), (.24, .48, .055), PLASTER * .95, f.m @ ry(-s * 28), bevel=.014, g=g)
    f = F[0]; M.box("wood", f(w / 2, .80, .03), (.74, 1.22, .06), SUGI * .8, f.m, bevel=.01, g=g); M.box("stone", f(w / 2, .14, .18), (1.0, .14, .40), tone(GRANITE, .05), f.m, bevel=.02, g=g)
    for s in (-1, 1): M.box("plaster", f(w / 2 + s * .54, .82, .13), (.34, 1.30, .12), PLASTER * .95, f.m @ ry(-s * 20), bevel=.025, g=g); M.box("plaster", f(w / 2 + s * .52, .82, .21), (.24, 1.12, .05), PLASTER * .99, f.m @ ry(-s * 20), bevel=.015, g=g)
    for q in range(4): M.beam("iron", f(w / 2 - .35, .34 + q * .30, .065), f(w / 2 + .35, .34 + q * .30, .065), .035, .02, IRON * 1.2, up=f.out, g=g, caps=False); [M.lathe("iron", f(w / 2 + a, .34 + q * .30, .075), [(0, .022), (.015, .012)], IRON * 1.6, 6, rot=rx(90), g=g) for a in (-.28, -.1, .1, .28)]
    M.box("plaster", f(w / 2, 1.50, .12), (1.24, .12, .30), PLASTER, f.m, bevel=.03, g=g); M.kawara(f(w / 2 - .70, 1.56, .46), f(w / 2 + .70, 1.56, .46), f(w / 2 + .70, 1.78, .04), f(w / 2 - .70, 1.78, .04), KAWARA, g=g, pitch=.20, row=.22, thick=.05)
    gable_roof(M, x0, x1, z0, z1, h + .02, h + 1.05, "x", .46, g, sag=.06, lift=.04, ridge=.26)
    for f, s in ((F[1], -1), (F[2], 1)): M.plate("plaster", f, np.array([(-.02, h - .06), (d + .02, h - .06), (d / 2, h + .98)]), .0, PLASTER, d0=-.005, g=g); M.lathe("roof", f(d / 2, h + .42, .0), [(0, .17), (.03, .17), (.05, .13)], KAWARA * 1.05, 14, rot=f.m @ rx(90), g=g)


def hall(M, c, g=None):
    """常葉の社: the hall of the shrine. Only its porch with the curved gable stands on the board; the hall itself, 7 m wide and
    6.4 m high, stands behind it. Front to the west. c = middle of the porch on the ground."""
    X, Y, Z = c; o = np.array([X, Y, Z], float); dark = SUGI * 1.05; lights = []; fl = .78
    P = lambda a, b, d: o + np.array([a, b, d]); xw, xe, zn, zs = 1.75, 6.9, -3.6, 3.6; top = 3.25                    # the hall, seen from the porch
    # platform of cut stone and floor on posts
    M.box("stone", P((xw + xe) / 2 - .1, .10, 0), (xe - xw + 1.7, .24, zs - zn + 1.6), GRANITE * .95, bevel=.03, g=g)
    for i in range(int((zs - zn + 1.5) / .75)): M.box("stone", P(xw - .93, .12, zn - .40 + .75 * i), (.10, .26, .74), tone(GRANITE, .1), bevel=.02, g=g, drop="R")
    for zz in np.linspace(zn - .5, zs + .5, 8): M.beam("wood", P(xw - .62, .2, zz), P(xw - .62, fl - .06, zz), .13, .13, dark, g=g, caps=False)
    n = 44
    for i in range(n): M.box("wood", P(xw - .28, fl - .03, zn - .62 + (zs - zn + 1.24) * (i + .5) / n), (.92, .055, (zs - zn + 1.24) / n - .008), tone(PALE * .85, .10), bevel=.006, g=g)
    for i in range(30): M.box("wood", P(xw + .1 + 5.2 * (i + .5) / 30, fl - .03, zs + .30), (5.2 / 30 - .008, .055, .72), tone(PALE * .85, .10), bevel=.006, g=g)
    M.beam("wood", P(xw - .74, fl - .12, zn - .66), P(xw - .74, fl - .12, zs + .66), .10, .16, dark, g=g); M.beam("wood", P(xw - .74, fl - .12, zs + .66), P(xe, fl - .12, zs + .66), .10, .16, dark, g=g)
    # walls: posts, tie beams, white panels, tall lattice doors
    M.box("plaster", P((xw + xe) / 2, (fl + top) / 2, 0), (xe - xw - .10, top - fl, zs - zn - .10), PLASTER, bevel=.01, g=g); fw, fs = west(*P(xw, 0, zn)), south(*P(xw, 0, zs)); bw, bs = 5, 4; Lw, Ls = zs - zn, xe - xw
    for f, L, b in ((fw, Lw, bw), (fs, Ls, bs)):
        for i in range(b + 1): M.lathe("wood", f(L * i / b, fl - .02, 0), [(0, .125), (top - fl + .02, .118)], tone(dark, .05), 14, g=g, cap=(False, False))
        for hh, w, d in ((fl + .10, .20, .09), (fl + 1.52, .15, .08), (fl + 1.98, .12, .07), (top - .10, .22, .10)): M.beam("wood", f(-.22, hh, d / 2), f(L + .22, hh, d / 2), w, d, dark * 1.08, up=f.out, g=g, step=.6)
        for i in range(b):
            a0, a1 = L * i / b + .16, L * (i + 1) / b - .16; mid = f is fw and 1 <= i <= 3
            lattice(M, f, a0, a1, fl + (.22 if mid else .78), fl + 1.44, 6 if mid else 7, 9 if mid else 5, g, dark, .62, d=.012)
            if not mid: boards(M, f, a0, a1, fl + .20, fl + .74, dark, g, w=.13)
            lattice(M, f, a0, a1, fl + 1.62, fl + 1.90, 9, 1, g, dark, .45, d=.012)
        for i in range(b + 1):                                                                                # 斗栱: bearing blocks under the eaves
            for k, (w, y_) in enumerate(((.26, top + .03), (.62, top + .15), (.22, top + .27))): M.box("wood", f(L * i / b, y_, .06 + .08 * k), (w, .11, .22 + .10 * k), dark * 1.12, f.m, bevel=.02, g=g)
            for s in (-1, 1): M.box("wood", f(L * i / b + s * .25, top + .26, .20), (.16, .10, .16), dark * 1.15, f.m, bevel=.02, g=g)
        M.beam("wood", f(-.5, top + .37, .22), f(L + .5, top + .37, .22), .13, .13, dark * 1.05, up=f.out, g=g)
    # rafters under the west and south eaves
    for i in range(38): zz = zn - .95 + (zs - zn + 1.9) * i / 37; M.beam("wood", P(xw - 1.42, top + .42, zz), P(xw + .2, top + .74, zz), .055, .075, dark * 1.3, g=g, step=3)
    # the great roof: ridge north to south, long hollow slopes; pent roofs close the gables
    rx_, eW, eE, zA, zB, rt = (xw + xe) / 2, xw - 1.55, xe + 1.4, zn - 1.45, zs + 1.45, 6.35
    pW = M.kawara(P(eW, top + .48, zA), P(eW, top + .48, zB), P(rx_, rt, zB), P(rx_, rt, zA), KAWARA, sag=.42, lift=.34, g=g, thick=.14); qE = [P(eE, top + .55, zB), P(eE, top + .55, zA), P(rx_, rt, zA), P(rx_, rt, zB)]; M.slope(*qE, KAWARA, sag=.36, lift=.34, g=g, thick=.14, nu=12, nv=8)
    pE = lambda u, v: (qE[0] * (1 - np.asarray(v)[:, None]) + qE[3] * np.asarray(v)[:, None]) * (1 - u) + (qE[1] * (1 - np.asarray(v)[:, None]) + qE[2] * np.asarray(v)[:, None]) * u + np.outer(.34 * (1 - np.asarray(v)) ** 1.5 - .36 * np.sin(np.pi * np.asarray(v)), UP)
    ys = np.linspace(zA - .04, zB + .04, 13); M.ridge(P(rx_, 0, zA), P(rx_, 0, zB), KAWARA, .62, .42, g=g, n=4, bend=np.stack([np.full(13, X + rx_), Y + rt - .06 + .20 * (2 * np.linspace(0, 1, 13) - 1) ** 4, Z + ys], 1)); v = np.linspace(0, 1, 12)
    for uW, uE, s in ((1.0, 0.0, 1), (0.0, 1.0, -1)):
        a, b = pW(uW, v), pE(uE, v[::-1]); prof = np.concatenate([a, b[1:]]); inn = prof + np.array([0, -.20, -s * .10]); M.bar("wood", inn, .10, .30, dark * 1.35, g=g, bevel=.015); M.bar("gold", prof[[0, 1]] + [0, -.20, -s * .10], .12, .32, GOLD, g=g, bevel=.01); M.bar("gold", prof[[-2, -1]] + [0, -.20, -s * .10], .12, .32, GOLD, g=g, bevel=.01)
        M.bar("roof", prof + np.array([0, .08, -s * .16]), .26, .16, KAWARA * .92, g=g, bevel=.03)
        zz = zs if s > 0 else zn; fr = (south if s > 0 else north)(*(o + [0, 0, zz])); keep = prof[(prof[:, 0] - X > xw - .5) & (prof[:, 0] - X < xe + .4)]; poly = np.array([(xw - .5, top + .3)] + [(p[0] - X, p[1] - Y - .16) for p in keep] + [(xe + .4, top + .3)]) * [s, 1]
        M.plate("plaster", fr, poly, .02, PLASTER, d0=.35, g=g); fr2 = (south if s > 0 else north)(*(o + [rx_, 0, zz]))
        for hh, ww in ((4.75, 1.72), (5.40, .98)): M.beam("wood", fr2(-ww, hh, .42), fr2(ww, hh, .42), .17, .16, dark * 1.05, up=fr2.out, g=g, step=.6)
        for q in (-1.1, 0, 1.1): M.beam("wood", fr2(q, 4.0, .42), fr2(q, 5.4 if q else 6.0, .42), .13, .12, dark, up=fr2.out, g=g)
        M.plate("wood", (south if s > 0 else north)(*P(rx_, 0, (zB if s > 0 else zA) - s * .06)), np.array([(-.30, .34), (.30, .34), (.40, .08), (.20, -.10), (.13, -.34), (0, -.48), (-.13, -.34), (-.20, -.10), (-.40, .08)]) + [0, rt - .62], .06, dark * 1.5, g=g, bevel=.015); M.plate("gold", (south if s > 0 else north)(*P(rx_, 0, (zB if s > 0 else zA) + s * .005)), disc(.12, 6) + [0, rt - .52], .03, GOLD, g=g, bevel=.01)
        e0, e1 = zz + s * 1.75, zz + s * .36; q = [P(xw - 1.1, top + .46, e0), P(xe + 1.0, top + .46, e0), P(xe + .6, top + 1.12, e1), P(xw - .5, top + 1.12, e1)]; M.kawara(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), KAWARA, sag=.05, lift=.10, g=g, ends=s > 0)
    # crossed finials and billets on the ridge
    for s in (-1, 1):
        for t in (-1, 1): e = P(rx_, rt + .42, s * (zB - .5)); M.beam("wood", e + [-t * .25, -.30, 0], e + [t * .82, .92, 0], .13, .09, dark * 1.3, up=(0, 0, 1), g=g); M.box("gold", e + [t * .80, .90, 0], (.17, .07, .15), GOLD, rz(-t * 41), bevel=.01, g=g)
    for i in range(7):
        q = P(rx_, rt + .66, -3.0 + 1.0 * i); M.lathe("wood", q, [(-.52, .10), (-.3, .13), (0, .14), (.3, .13), (.52, .10)], dark * 1.35, 12, rot=rz(90), g=g); [M.lathe("gold", q + [s * .50, 0, 0], [(0, .112), (.05, .112), (.06, .08)], GOLD, 12, rot=rz(-90 * s), g=g) for s in (-1, 1)]
    # the porch: two posts, curved gable, steps, offering box
    pf, pz = -.68, 1.28; cur = lambda q: np.where(np.abs(q) < 1, .5 + .5 * np.cos(np.pi * np.clip(np.abs(q), 0, 1) ** 1.05), 0) - .10 * np.sin(np.clip((np.abs(q) - .55) / .45, 0, 1) * np.pi)      # 唐破風
    for s in (-1, 1): M.box("stone", P(pf, .08, s * pz), (.38, .20, .38), tone(GRANITE, .05), bevel=.03, g=g); M.beam("wood", P(pf, .15, s * pz), P(pf, 2.62, s * pz), .22, .22, dark * 1.1, g=g, bevel=.035); M.box("gold", P(pf, .30, s * pz), (.24, .16, .24), GOLD * .85, bevel=.01, g=g); M.box("wood", P(pf, 2.70, s * pz), (.44, .15, .44), dark * 1.2, bevel=.05, g=g); M.box("wood", P(pf, 2.84, s * pz), (.30, .12, .80), dark * 1.15, bevel=.04, g=g)
    q = np.linspace(-1, 1, 15); M.bar("wood", np.stack([np.full(15, X + pf), Y + 2.34 + .10 * np.cos(q * np.pi / 2), Z + q * (pz + .42)], 1), .20, .30, dark * 1.12, g=g, bevel=.03); M.beam("wood", P(pf, 2.95, -pz - .5), P(pf, 2.95, pz + .5), .17, .15, dark, g=g)
    for s in (-1, 1): cap(M, (south if s > 0 else north)(*P(pf, 2.34, s * (pz + .42))), 0, 0, .20, .30, g); M.beam("wood", P(pf, 2.66, s * pz), P(xw, 2.9, s * pz), .15, .20, dark, g=g)
    M.plate("wood", west(*P(pf - .10, 0, 0)), np.array([(-.42, 0), (.42, 0), (.30, .16), (.12, .32), (0, .36), (-.12, .32), (-.30, .16)]) + [0, 2.54], .07, VERM * .9, g=g, bevel=.02); M.plate("gold", west(*P(pf - .17, 0, 0)), disc(.09, 6) + [0, 2.68], .02, GOLD, g=g, bevel=.006)
    x0, x1 = pf - .62, xw + .9; ev, rs, hw = 2.98, 1.12, 1.86
    def curved(sd):
        def at(u, v): u, v = np.broadcast_arrays(u, v); w = 1 - v; uu = u if sd < 0 else 1 - u; return np.stack([X + x0 + (x1 - x0) * uu, Y + ev + rs * cur(w), Z + sd * hw * w], -1)
        return at
    for sd in (-1, 1): f = curved(sd); M.kawara(f(0., 0.), f(1., 0.), f(1., 1.), f(0., 1.), KAWARA, g=g, pitch=.23, row=.20, thick=.09, shape=f, ends=False)
    w = np.linspace(-1, 1, 31); prof = np.stack([np.full(31, X + x0), Y + ev + rs * cur(w), Z + w * hw], 1); M.bar("wood", prof + [.06, -.15, 0], .10, .26, dark * 1.4, g=g, bevel=.015); M.bar("roof", prof + [.10, .06, 0], .22, .15, KAWARA * .95, g=g, bevel=.03); M.bar("gold", prof[13:18] + [.0, -.15, 0], .04, .20, GOLD, g=g, bevel=.006)
    [M.bar("gold", prof[k] + [.0, -.15, 0], .04, .22, GOLD, g=g, bevel=.006) for k in (slice(0, 3), slice(28, 31))]
    M.ridge(P(x0, 0, 0), P(x1, 0, 0), KAWARA, .30, .24, g=g, n=2, bend=np.stack([np.linspace(X + x0 - .02, X + x1 + .4, 7), np.full(7, Y + ev + rs - .02), np.full(7, Z)], 1)); M.plate("plaster", west(*P(pf + .02, 0, 0)), [(k * (pz + .30), ev - .02 + (rs - .22) * float(cur(np.array(k * .84)))) for k in np.linspace(-1, 1, 19)] + [(pz + .3, 2.9), (-pz - .3, 2.9)], .02, PLASTER, g=g)
    M.plate("wood", west(*P(x0 - .02, 0, 0)), np.array([(-.24, .20), (.24, .20), (.36, .02), (.14, -.10), (0, -.26), (-.14, -.10), (-.36, .02)]) + [0, ev + rs - .36], .05, dark * 1.6, g=g, bevel=.012)
    for i in range(5): M.box("wood", P(-.42 + .30 * i, .10 + .145 * i, 0), (.34, .075, 2.10), tone(PALE * .88, .07), bevel=.012, g=g, ga=2); M.box("wood", P(-.30 + .30 * i, .05 + .135 * i, 0), (.04, .13, 2.04), dark, bevel=.005, g=g, ga=2)
    for s in (-1, 1): M.beam("wood", P(-.60, .10, s * 1.08), P(1.02, .80, s * 1.08), .09, .24, dark * 1.1, g=g)
    M.box("wood", P(1.02, fl + .24, 0), (.46, .44, 1.10), dark * 1.15, bevel=.02, g=g, ga=2); [M.box("wood", P(1.02, fl + .47, -.44 + .11 * q), (.44, .03, .05), PALE * .85, bevel=.006, g=g) for q in range(9)]; [M.box("gold", P(.785, fl + .24, s * .46), (.02, .40, .07), GOLD, bevel=.004, g=g) for s in (-1, 1)]
    f = Frame(P(pf - .16, 2.08, 0), (0, 0, 1)); shimenawa(M, P(pf - .16, 2.10, -pz + .06), P(pf - .16, 2.10, pz - .06), .105, .20, g=g, papers=4, paper=.34, tassel=.26)
    for s in (-1, 1): lights.append((chochin(M, P(pf - .10, 2.24, s * (pz + .30)), .17, .44, g=g), .9, 4.2, .10))
    for s in (-1, 1): lights.append((chochin(M, P(xw - .80, top + .30, s * 2.9), .16, .40, g=g), .7, 3.8, .10))
    # thin vermilion rail round the veranda
    for a, b in ((P(xw - .70, fl, zn - .60), P(xw - .70, fl, -1.36)), (P(xw - .70, fl, 1.36), P(xw - .70, fl, zs + .60)), (P(xw - .70, fl, zs + .60), P(xe, fl, zs + .60))):
        L = np.linalg.norm(b - a); k = max(1, int(round(L / .72)))
        for hh, w in ((.14, .055), (.30, .045), (.50, .070)): M.beam("lacquer", a + UP * hh, b + UP * hh, w, w, VERM * .95, g=g, step=1)
        for i in range(k + 1): e = a + (b - a) * i / k; big = i in (0, k); M.beam("lacquer", e, e + UP * (.62 if big else .50), .085 if big else .055, .085 if big else .055, VERM * .95, g=g); (M.lathe("gold", e + UP * .62, [(0, .05), (.03, .056), (.07, .05), (.13, .006)], GOLD, 10, g=g) if big else None)
    f = west(*P(pf - .06, 0, 0)); [banner(M, f, s * .86, 2.12, .62, .52, g, crest=False) for s in (-1, 1)]
    return lights


def banner(M, f, s, y, w, h, g=None, crest=True, sway=1.0):
    """White cloth with three deep blue waves below and, on large ones, a vermilion five-petalled blossom with a golden heart."""
    nx, ny = max(8, int(w / .035)), max(8, int(h / .035)); X, Y = np.meshgrid(np.linspace(-.5, .5, nx + 1), np.linspace(0, 1, ny + 1)); P = f(s + X * w, y - Y * h, .015 + .025 * np.sin(X * 9) * Y); c = np.broadcast_to(WHITE, P.shape).copy()
    for k in range(3): yy = .68 + .10 * k + .024 * np.sin(X * w / .14 * np.pi + k * 2); c[np.abs(Y - yy) < .030] = NAVY * 1.15
    if crest: qx, qy = X * w, (Y - .36) * h; r = np.hypot(qx, qy); a = np.arctan2(qx, -qy); R0 = min(w * .34, h * .26); pet = R0 * (.42 + .58 * np.abs(np.cos(a * 2.5)) ** .6); c[r < pet] = VERM; c[r < R0 * .22] = GOLD * 1.1
    uv = np.stack([X * w, Y * h], -1)[::-1]; M.sheet("cloth", P[::-1], c[::-1], Y[::-1] * sway, g, uv=uv); M.sheet("cloth", P[::-1] - f.out * .012, c[::-1] * .8, Y[::-1] * sway, g, flip=True, uv=uv)


def gate(M, c, span=2.0, g=None):
    """神門: two great posts with props, a carved beam and a deep tiled roof, 4.7 m high. Front to the west; people walk below it."""
    o = np.asarray(c, float); dark = SUGI * 1.08; s2 = span / 2; P = lambda a, b, d: o + np.array([a, b, d]); H = 3.02
    for s in (-1, 1):
        M.box("stone", P(0, .07, s * s2), (.50, .26, .44), tone(GRANITE, .05), bevel=.04, g=g); M.lathe("wood", P(0, .1, s * s2), [(0, .175), (H - .1, .160)], dark, 18, g=g); M.lathe("gold", P(0, .24, s * s2), [(0, .182), (.10, .180)], GOLD * .85, 18, g=g, cap=(False, False))
        for e in (-1, 1): q = P(e * .78, 0, s * (s2 + .02)); M.box("stone", q + UP * .05, (.30, .2, .30), tone(GRANITE, .05), bevel=.03, g=g) if e < 0 else None; b = .1 if e < 0 else .62; M.beam("wood", q + UP * b, q + UP * (H - .55), .15, .15, dark, g=g); M.beam("wood", P(0, 1.60, s * s2), q + UP * 1.60, .08, .14, dark, g=g); M.beam("wood", P(0, H - .72, s * s2), q + UP * (H - .72), .10, .16, dark, g=g)
        M.box("gold", P(-.17, H - .34, s * s2), (.02, .20, .26), GOLD, bevel=.006, g=g)
    M.beam("wood", P(0, H - .30, -s2 - .62), P(0, H - .30, s2 + .62), .22, .32, dark * 1.08, g=g, bevel=.03); M.beam("wood", P(0, H - .72, -s2), P(0, H - .72, s2), .14, .22, dark, g=g); M.beam("wood", P(0, H + .02, -s2 - .95), P(0, H + .02, s2 + .95), .34, .16, dark * 1.1, g=g, bevel=.03)
    for s in (-1, 1): cap(M, (south if s > 0 else north)(*P(0, H - .30, s * (s2 + .62))), 0, 0, .22, .32, g)
    for zz in np.linspace(-s2 - .75, s2 + .75, 6): M.beam("wood", P(-.95, H + .16, zz), P(.95, H + .16, zz), .13, .15, dark * 1.15, g=g); M.box("wood", P(0, H + .30, zz), (.62, .16, .16), dark, bevel=.04, g=g)
    for e in (-1, 1): M.beam("wood", P(e * .88, H + .27, -s2 - .98), P(e * .88, H + .27, s2 + .98), .12, .12, dark, g=g); [M.beam("wood", P(e * 1.34, H + .24, zz), P(e * .05, H + .98, zz), .05, .065, dark * 1.4, g=g, step=3) for zz in np.linspace(-s2 - 1.0, s2 + 1.0, 17)]
    zA, zB, rt = -s2 - 1.12, s2 + 1.12, H + 1.36
    for e in (-1, 1): q = [P(e * 1.42, H + .32, e * -zB * 1.0 if e > 0 else zA), P(e * 1.42, H + .32, zA if e > 0 else zB), P(0, rt, zA if e > 0 else zB), P(0, rt, zB if e > 0 else zA)]; q[0] = P(e * 1.42, H + .32, zB if e > 0 else zA); M.kawara(*q, KAWARA, sag=.12, lift=.16, g=g, thick=.10)
    M.ridge(P(0, rt - .04, zA), P(0, rt - .04, zB), KAWARA, .42, .30, g=g, n=3, sag=.08); v = np.linspace(0, 1, 9)
    for s in (-1, 1):
        zz = (zB if s > 0 else zA) - s * .08; pr = np.concatenate([np.stack([-1.42 * (1 - v), H + .32 + (rt - H - .32) * v + .16 * (1 - v) ** 1.5 - .12 * np.sin(np.pi * v) * (1 - .35 * v) - .17, 0 * v + zz], 1), np.stack([1.42 * v, H + .32 + (rt - H - .32) * (1 - v) + .16 * v ** 1.5 - .12 * np.sin(np.pi * v) * (1 - .35 * (1 - v)) - .17, 0 * v + zz], 1)[1:]]) + o; M.bar("wood", pr, .08, .22, dark * 1.4, g=g); f = (south if s > 0 else north)(*P(0, 0, zz + s * .04)); M.plate("wood", f, np.array([(-.17, .20), (.17, .20), (.26, .02), (.10, -.10), (0, -.24), (-.10, -.10), (-.26, .02)]) + [0, rt - .48], .05, dark * 1.6, g=g, bevel=.012); M.plate("gold", f, disc(.06, 6) + [0, rt - .44], .07, GOLD, g=g, bevel=.01)
        M.plate("plaster", (south if s > 0 else north)(*P(0, 0, s * (s2 + .80))), [(-.80, H + .30), (.80, H + .30), (0, rt - .26)], .02, PLASTER, g=g)
    f = west(*P(-.20, 0, 0)); banner(M, f, 0, H - .84, 1.62, .62, g, crest=True, sway=.8); return [(chochin(M, P(-.30, H - .14, s * (s2 + .44)), .19, .48, g=g), .95, 4.6, .11) for s in (-1, 1)]


def drum(M, c, g=None):
    """潮見の櫓: the tower of the tide drum, 4.9 m high. Its four legs stand on the corners of the tile, so somebody can stand below
    the drum. The skin faces south and shows the three waves. c = middle of the tile."""
    o = np.asarray(c, float); dark = SUGI * 1.15; w, d = .50, .50; P = lambda a, b, e: o + np.array([a, b, e]); fl = 2.35
    for sx in (-1, 1):
        for sz in (-1, 1): M.box("stone", P(sx * w, .05, sz * d), (.24, .18, .24), tone(GRANITE, .06), bevel=.03, g=g); M.beam("wood", P(sx * w, 0, sz * d), P(sx * (w - .03), 3.95, sz * (d - .03)), .125, .125, tone(dark, .06), g=g)
        for h in (1.25, 2.20): M.beam("wood", P(sx * w, h, -d - .14), P(sx * w, h, d + .14), .075, .13, dark, g=g)
        M.beam("wood", P(sx * w, .35, -d), P(sx * w, 1.2, d), .05, .07, dark, g=g) if sx > 0 else None
    for sz in (-1, 1): [M.beam("wood", P(-w - .14, h, sz * d), P(w + .14, h, sz * d), .075, .13, dark, g=g) for h in (1.36, 2.28)]
    for i in range(9): M.box("wood", P(-.70 + 1.40 * (i + .5) / 9, fl + .02, 0), (1.40 / 9 - .008, .05, 1.42), tone(PALE * .8, .1), bevel=.006, g=g)
    for a, b in ((P(-.68, fl, .69), P(.68, fl, .69)), (P(-.68, fl, -.69), P(.68, fl, -.69)), (P(-.68, fl, -.69), P(-.68, fl, .69)), (P(.68, fl, -.69), P(.68, fl, .69))):
        for hh, t in ((.20, .045), (.40, .065)): M.beam("wood", a + UP * hh, b + UP * hh, t, t, dark * 1.2, g=g)
        for q in np.linspace(0, 1, 5): e = a + (b - a) * q; M.beam("wood", e, e + UP * .42, .05, .05, dark * 1.1, g=g)
    y = fl + .86; a = np.linspace(-.5, .5, 11); L = .92; M.lathe("lacquer", P(0, y, 0), np.stack([a * L, .40 + .11 * np.cos(a * np.pi)], 1), rgb("#6d2a20"), 24, rot=rx(90), g=g, cap=(False, False))
    for s in (-1, 1):
        q = P(0, y, s * L * .5); M.lathe("cloth", q, [(0, .40), (s * .014, .39)] if s > 0 else [(s * .014, .39), (0, .40)], rgb("#e9ddc2"), 24, rot=rx(90), g=g)
        for i in range(24): t = i * np.pi / 12; M.lathe("gold", P(.420 * np.cos(t), y + .420 * np.sin(t), s * (L * .5 - .05)), [(0, .022), (.018, .012)], GOLD * .85, 6, rot=rz(np.degrees(t) - 90), g=g)
        M.beam("wood", P(-.42, fl + .38, s * .30), P(.42, fl + .38, s * .30), .10, .12, dark, g=g); [M.beam("wood", P(k * .36, fl, s * .30), P(k * .30, fl + .52, s * .30), .09, .09, dark, g=g) for k in (-1, 1)]
    f = south(*P(0, y, L * .5 + .018)); th = np.linspace(0, np.pi, 9)
    for cx, cy in ((-.14, -.05), (.14, -.05), (0, .13)): M.plate("cloth", f, np.concatenate([np.stack([np.cos(th) * .14, np.sin(th) * .14], 1), np.stack([np.cos(th[::-1]) * .088, np.sin(th[::-1]) * .088], 1)]) + [cx, cy - .06], .004, NAVY * 1.1, g=g)
    e, t0 = .98, 3.92; q = lambda r, yy: [P(-r, yy, r), P(r, yy, r), P(r, yy, -r), P(-r, yy, -r)]; p, t = q(e, t0), q(.10, t0 + .66)
    [M.beam("wood", P(-w - .28, t0 - .06, s * d), P(w + .28, t0 - .06, s * d), .10, .12, dark, g=g) for s in (-1, 1)]; [M.beam("wood", P(s * w, t0 + .02, -d - .28), P(s * w, t0 + .02, d + .28), .10, .12, dark, g=g) for s in (-1, 1)]
    for i in range(4): M.kawara(p[i], p[(i + 1) % 4], t[(i + 1) % 4], t[i], KAWARA, sag=.09, lift=.12, g=g, pitch=.21, row=.23, thick=.07, ends=i in (0, 3)); M.bar("roof", np.array([p[i] + UP * .17, (p[i] + t[i]) / 2 + UP * .0, t[i] + UP * .05]), .13, .12, KAWARA * 1.0, g=g, bevel=.03)
    M.box("roof", P(0, t0 + .72, 0), (.34, .14, .34), KAWARA * .9, bevel=.03, g=g); M.lathe("gold", P(0, t0 + .78, 0), [(0, .12), (.04, .13), (.06, .06), (.10, .05), (.14, .10), (.20, .11), (.26, .07), (.34, .008)], VERDI, 14, g=g); return []


def kagura(M, c, g=None):
    """神楽の舞台: a low stage of pale boards; four fresh bamboo poles and a rope make it holy ground."""
    o = np.asarray(c, float); M.box("wood", o + UP * .045, (.98, .10, .98), SUGI, bevel=.012, g=g)
    for i in range(9): M.box("wood", o + [-.44 + .11 * i, .115, 0], (.104, .04, .98), tone(PALE * 1.05, .08), bevel=.005, g=g, ga=2)
    P = [np.array([sx * .46, 0, sz * .46]) for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for p in P:
        h = 2.35 + R.uniform(-.08, .08); n = 9; prof = []
        for k in range(n): prof += [(h * k / n, .034), (h * (k + .94) / n, .032), (h * (k + .97) / n, .039)]
        M.lathe("wood", o + p, prof, rgb("#7f9a52"), 9, g=g, cap=(False, True))
    for i in range(4):
        a, b = o + P[i] + UP * 1.86, o + P[(i + 1) % 4] + UP * 1.86; shimenawa(M, a, b, .022, .06, g, papers=3 if i in (0, 3) else 0, paper=.22, tassel=.10, thick_mid=1.1, seg=8)
    return o


# --- shore things -----------------------------------------------------------------------------------------------------------------------
def boat(M, c, L=2.2, yaw=0, tilt=0, g=None, cargo=True, lamp=False, col=WOOD, pitch=0):
    """和船: flat-bottomed skiff with a raised bow. c = middle of the keel."""
    M.at = (ry(yaw) @ rx(tilt) @ rz(pitch), np.asarray(c, float)); n = 21; s = np.linspace(-1, 1, n); k = L / 2.2; w = .40 * k * (1 - .30 * np.clip(-s, 0, 1) ** 2 - .93 * np.clip(s, 0, 1) ** 2.4); wb = w * .66; yt = .33 * k + .28 * k * np.clip(s, 0, 1) ** 2.2 + .06 * k * np.clip(-s, 0, 1) ** 2; yb = .02 + .30 * k * np.clip(s - .35, 0, 1) ** 1.6; X = s * L / 2; t = tone(col * 1.02, .04)
    side = lambda z, o=0.0: np.stack([np.stack([X + (.05 * k * s if r else 0), (yt if r else yb) + 0 * s, z * ((w if r else wb) - o)], 1) for r in (0, 1)])
    for z in (-1, 1):
        P = side(z); mid = (P[0] + P[1]) / 2 + np.stack([0 * s, 0 * s, z * .035 * k * np.ones(n)], 1); Q = np.stack([P[0], mid, P[1]]); T = np.stack([np.broadcast_to(t * q, (n, 3)) for q in (.70, .98, 1.08)]); M.sheet("wood", Q, T, .8, g, flip=z < 0); M.sheet("wood", Q - np.array([0, 0, z * .035]), T * .62, .2, g, flip=z > 0)
        M.bar("wood", P[1] + UP * .012, .060 * k ** .5, .05 * k ** .5, t * 1.2, g=g); M.bar("wood", (P[0] + P[1] * 1.6) / 2.6 + np.array([0, 0, z * .03]), .022, .035, SUGI, g=g); [M.box("wood", Q[1, i] * .5 + Q[2, i] * .5 - [0, .02, z * .05], (.045, .22 * k, .04), SUGI * 1.4, bevel=.008, g=g) for i in range(3, n - 3, 3)]
    fl = np.stack([np.stack([X, yb + .035, z * wb * .97], 1) for z in (-1, 0, 1)]); fp = np.cross(fl[0, 1] - fl[0, 0], fl[1, 0] - fl[0, 0])[1] < 0; M.sheet("wood", fl, t * .66, .2, g, flip=fp); M.sheet("wood", fl - UP * .035, t * .5, .8, g, flip=not fp)
    M.plate("wood", west(X[0], 0, 0), np.array([(-w[0], yt[0]), (w[0], yt[0]), (wb[0], yb[0]), (-wb[0], yb[0])]), .035, t * .9, g=g, back=True)
    for q in (-.55, .05, .50): i = int((q + 1) / 2 * (n - 1)); M.beam("wood", (X[i], yt[i] - .10 * k, -w[i] * .98), (X[i], yt[i] - .10 * k, w[i] * .98), .14 * k, .035, t * 1.08, g=g)
    M.beam("wood", (-L * .52, .42 * k, .10), (L * .18, .40 * k, -.16), .035, .035, PALE, g=g); M.beam("wood", (-L * .70, .30 * k, .15), (-L * .50, .42 * k, .10), .09, .025, PALE * .95, g=g)
    if cargo:
        for q, z in ((-.22, .10), (-.20, -.13)): M.lathe("wood", (q * L, .06, z * k), [(0, .10 * k), (.14 * k, .125 * k), (.15 * k, .115 * k), (.10 * k, .10 * k)], tone(PALE, .1), 14, g=g, cap=(True, False)); M.lathe("cloth", (q * L, .06 + .08 * k, z * k), [(0, .11 * k), (.03, .02)], rgb("#5f7f86"), 10, g=g, cap=(False, False))
        M.tube("straw", [(.25 * L + .10 * np.cos(u), .10 + .005 * u, .10 * np.sin(u)) for u in np.linspace(0, 18, 60)], .018, ROPE, 6, 0, g)
    r = None
    if lamp: M.beam("wood", (-L * .40, .2, 0), (-L * .40, 1.25 * k, 0), .05, .05, SUGI, g=g); M.beam("wood", (-L * .42, 1.22 * k, 0), (-L * .28, 1.22 * k, 0), .035, .035, SUGI, g=g); r = chochin(M, (-L * .30, 1.22 * k, 0), .12, .28, g=g)
    m = M.at; M.at = None; return None if r is None else m[0] @ r + m[1]


def nets(M, c, yaw=0, g="world", w=1.6, h=1.7):
    """Fishing net hung up to dry on a rack, with glass floats."""
    M.at = (ry(yaw), np.asarray(c, float)); t = tone(OLD, .06)
    for x in (-w / 2, w / 2): M.beam("wood", (x, 0, .20), (x, h, 0), .06, .06, t, g=g); M.beam("wood", (x, 0, -.20), (x, h - .04, 0), .055, .055, t, g=g)
    M.beam("wood", (-w / 2 - .12, h - .04, 0), (w / 2 + .12, h - .04, 0), .055, .055, t, g=g); nx, ny = 19, 14; X, Y = np.meshgrid(np.linspace(-w / 2 + .05, w / 2 - .05, nx), np.linspace(0, 1, ny)); P = np.stack([X, h - .06 - Y * (h - .34) - .10 * np.abs(np.sin(X * 4.6)) * Y, .04 + .24 * Y + .04 * np.sin(X * 9)], -1); c1 = rgb("#4d6470")
    for r in range(ny): M.tube("cloth", P[r], .006 if r else .02, c1, 3, 0, g)
    for q in range(nx): M.tube("cloth", P[:, q], .006, c1, 3, 0, g)
    for q in range(0, nx, 3): M.rock(P[-1, q] + [0, 0, .03], (.13, .13, .13), rgb("#7fb3ae") if q % 2 else rgb("#c98a4a"), kind="gold", sub=2, rough=.0, g=g, cuts=0)
    M.at = None


def barrel(M, c, r=.20, h=.42, g="world", water=False):
    c = np.asarray(c, float); t = tone(PALE * .95, .10); M.lathe("wood", c, [(0, r * .88), (h, r), (h, r * .92), (h - .05, r * .90)], t, 18, g=g, cap=(False, False), sharp=True)
    for q in (.18, .30, .78): M.lathe("straw", c + UP * h * q, [(0, r * (.90 + .1 * q) + .004), (.012, r * (.90 + .1 * q) + .014), (.024, r * (.90 + .1 * q) + .004)], ROPE * .75, 18, g=g, cap=(False, False))
    M.lathe("cloth", c + UP * (h * .84), [(0, r * .9), (.012, .01)], rgb("#54797f") if water else rgb("#8f9a86"), 12, g=g, cap=(False, False))


def chest(M, c, yaw=0, g="world"):
    M.at = (ry(yaw), np.asarray(c, float)); w, d, h = .50, .34, .21; t = tone(rgb("#7a4630"), .06); M.box("wood", (0, h / 2, 0), (w, h, d), t, bevel=.012, g=g, drop="D"); a = np.linspace(0, np.pi, 11); P = np.stack([np.stack([np.full(11, x), h + .14 * np.sin(a), -np.cos(a) * d / 2], 1) for x in np.linspace(-w / 2, w / 2, 4)], 1); M.sheet("wood", P, t * 1.1, g=g, flip=True)
    for s in (-1, 1): M.plate("wood", Frame((s * w / 2, 0, 0), (0, 0, -s)), np.stack([np.cos(a) * d / 2, h + .14 * np.sin(a)], 1), 0, t, g=g)
    for x in (-w / 2 + .03, 0, w / 2 - .03): Q = np.stack([np.stack([np.full(11, x + o), h + .152 * np.sin(a), -np.cos(a) * (d / 2 + .012)], 1) for o in (-.026, .026)], 1); M.sheet("gold", Q, GOLD, g=g, flip=True); M.box("gold", (x, h / 2, d / 2 + .005), (.052, h, .02), GOLD, bevel=.004, g=g)
    M.box("gold", (0, h, d / 2 + .02), (.10, .11, .035), GOLD * 1.1, bevel=.01, g=g); M.at = None


def stake(M, c, h, g="world", r=.055):
    """みおつくし: a stake that shows where the sandbar runs when it is under water; the sea leaves its marks on it."""
    c = np.asarray(c, float); rot = rx(R.uniform(-3, 3)) @ rz(R.uniform(-3, 3)); M.lathe("wood", c - UP * .3, [(0, r * 1.15), (.5, r * 1.08), (h + .3, r)], tone(OLD * .9, .08), 11, rot=rot, g=g, mask=np.array([1, 1, 0]), cap=(False, True), wob=.06); M.lathe("cloth", c + UP * (h - .18), [(0, r * 1.18), (.09, r * 1.18)], WHITE * .95, 11, rot=rot, g=g, cap=(False, False)); M.lathe("straw", c + UP * (h - .22), [(0, r * 1.1), (.02, r * 1.35), (.04, r * 1.1)], ROPE * .8, 11, rot=rot, g=g, cap=(False, False))


def crate(M, c, s=.36, yaw=0, g="world", h=None):
    M.at = (ry(yaw), np.asarray(c, float)); h = h or s * .8; t = tone(PALE * .85, .10); n = 3; M.box("wood", (0, h / 2, 0), (s - .02, h - .02, s * .8 - .02), t * .4, bevel=.0, g=g, drop="D")
    for f, L in ((south(-s / 2, 0, s * .4), s), (west(-s / 2, 0, -s * .4), s * .8), (east(s / 2, 0, s * .4), s * .8), (north(s / 2, 0, -s * .4), s)):
        for i in range(n): M.box("wood", f(L / 2, h * (i + .5) / n, -.004), (L, h / n - .010, .016), tone(t, .08), f.m, bevel=.004, g=g, drop="B")
        for a in (.030, L - .030): M.box("wood", f(a, h / 2, .010), (.046, h + .01, .018), t * 1.12, f.m, bevel=.004, g=g, drop="B")
    for i in range(3): M.box("wood", (0, h + .004, s * .8 * ((i + .5) / 3 - .5)), (s, .018, s * .8 / 3 - .008), tone(t * 1.05, .08), bevel=.004, g=g)
    M.at = None


def driftwood(M, c, L=.9, yaw=0, r=.055, g="world"):
    a = np.radians(yaw); d = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-d[2], 0, d[0]]); c = np.asarray(c, float); t = np.linspace(-.5, .5, 11); col = tone(rgb("#a4968a"), .06); M.tube("wood", c + np.outer(t * L, d) + np.outer(np.sin(t * 5) * .06, q) + np.outer(r * .7 + .05 * (t + .5) ** 2, UP), r * np.interp(t, [-.5, -.3, 0, .3, .5], [.7, 1.05, 1.0, .7, .3]), col, 10, .3, g, wob=.3); M.tube("wood", [c + d * L * .12 + UP * r, c + d * L * .24 + q * .15 + UP * (r + .11), c + d * L * .30 + q * .22 + UP * (r + .20)], [r * .6, r * .45, r * .2], col * .95, 7, .3, g)


def fence(M, a, b, h=.95, g="world", fine=True):
    """竹垣: bamboo canes on rails, tied with black rope."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = int(L / (.105 if fine else .2)); t = rgb("#8d8a5a")
    for k in range(n + 1): p = a + (b - a) * k / n; q = h * R.uniform(.92, 1.05); M.lathe("wood", p, [(-.1, .026), (q, .024)], tone(t, .16, .05), 6, g=g, cap=(False, True))
    for y in (.18, .50, .82): M.beam("wood", a + UP * h * y, b + UP * h * y, .04, .05, t * .8, g=g, bevel=.012, step=1.2)
    for k in range(0, int(L / 1.4) + 1): p = a + (b - a) * min(1, k * 1.4 / L); M.lathe("wood", p - UP * .2, [(0, .065), (h * 1.14 + .2, .058)], tone(SUGI * 1.2, .06), 9, g=g)


def tamagaki(M, a, b, h=.92, g="world"):
    """玉垣: fence of weathered posts round the holy ground."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(2, int(round(L / .30)))
    for k in range(n + 1):
        p = a + (b - a) * k / n; big = k % 5 == 0; M.box("wood", p + UP * (h * (.56 if big else .47)), (.13 if big else .075, h * (1.12 if big else .94), .13 if big else .075), tone(OLD * .82, .10), bevel=.010, g=g, drop="D")
        if big: M.box("wood", p + UP * (h * 1.14), (.18, .05, .18), tone(OLD * .6, .05), bevel=.015, g=g)
    for y in (.28, .72): M.beam("wood", a + UP * h * y, b + UP * h * y, .055, .07, OLD * .88, g=g, bevel=.01, step=1.0)


def house(M, x, z, w, d, h, y, axis="x", g="farcast", seed=0, real=False, lit=(1, 3), stairs=False, roof=KAWARA):
    """Fisherman's house or merchant's house of the harbour: charred cedar below, white plaster above, one large tiled roof."""
    r = np.random.default_rng(seed + 77); y = y - .15; H2_ = h * .56; dark = SUGI * r.uniform(.95, 1.2); x0, x1, z0, z1 = x - w / 2, x + w / 2, z - d / 2, z + d / 2
    M.box("stone", (x, y + .12, z), (w + .16, .36, d + .16), STONE * .9, bevel=.04, g=g, drop="D"); M.box("plaster", (x, y + h * .5, z), (w - .10, h - .1, d - .10), PLASTER * r.uniform(.93, 1.0), bevel=.02, g=g, drop="D")
    for f, L, see in ((south(x0, y, z1), w, 1), (west(x0, y, z0), d, 1), (east(x1, y, z1), d, 0), (north(x1, y, z0), w, 0)):
        n = max(2, int(round(L / 1.25)))
        for i in range(n + 1): M.beam("wood", f(L * i / n, .1, .0), f(L * i / n, h, .0), .13, .11, dark, up=f.out, g=g, step=2, caps=False)
        for hh in (H2_, h - .08, .34): M.beam("wood", f(0, hh, .01), f(L, hh, .01), .15, .11, dark * 1.05, up=f.out, g=g, step=2, caps=False)
        if not see: M.box("cedar", f(L / 2, H2_ / 2 + .1, .0), (L, H2_ - .2, .06), dark, f.m, bevel=.01, g=g, drop="B", ga=1); continue
        for i in range(n):
            a, b = L * i / n + .09, L * (i + 1) / n - .09; k = (i * 7 + seed * 3) % 4
            if k in lit: lattice(M, f, a, b, .78 if k == 1 else .44, H2_ - .12, 9, 3, "far" if g == "farcast" else g, dark, .55, bar=.026)
            else: boards(M, f, a, b, .36, H2_ - .08, dark, "far" if g == "farcast" else g, w=.22)
            if k == 1: boards(M, f, a, b, .36, .74, dark, "far" if g == "farcast" else g, w=.22)
            if (i + seed) % 2 == 0: lattice(M, f, a + .12, b - .12, H2_ + .28, h - .40, 10, 1, "far" if g == "farcast" else g, dark * .9, .40 if k in lit else .12, bar=.034)
        e = [f(-.25, H2_ + .02, .74), f(L + .25, H2_ + .02, .74), f(L + .25, H2_ + .34, .04), f(-.25, H2_ + .34, .04)]; M.kawara(*e, KAWARA * .95, g=g, thick=.07) if real else M.slope(*e, KAWARA * .95, g=g, nu=5, nv=2, thick=.07)
    rise_ = (d if axis == "x" else w) * .30; gable_roof(M, x0, x1, z0, z1, y + h - .02, y + h + rise_ + .22, axis, (.62, .62), g, tint=roof, sag=.14, lift=.10, real=real, both=False, fine=False, ridge=.36, barge=dark * 1.2)
    for f, L in (((west(x0, y, z0), d), (east(x1, y, z1), d)) if axis == "x" else ((south(x0, y, z1), w), (north(x1, y, z0), w))): M.plate("plaster", f, [(0, h - .1), (L, h - .1), (L / 2, h + rise_ + .02)], .0, PLASTER * .96, d0=-.03, g=g); M.beam("wood", f(L * .22, h + rise_ * .38, .0), f(L * .78, h + rise_ * .38, .0), .16, .12, dark, up=f.out, g=g); M.beam("wood", f(L / 2, h, .0), f(L / 2, h + rise_, .0), .14, .11, dark, up=f.out, g=g)


def ship(M, c, L=15.0, yaw=0, g="farcast"):
    """弁才船: a trading ship at anchor, sail furled, 13 m mast. It tells how wide the water is."""
    M.at = (ry(yaw), np.asarray(c, float)); n = 33; s = np.linspace(-1, 1, n); X = s * L / 2; w = L * .155 * np.clip(1 - .22 * np.clip(-s, 0, 1) ** 2 - .97 * np.clip(s, 0, 1) ** 2.6, .02, 1); yt = 1.15 + 1.55 * np.clip(s, 0, 1) ** 2.3 + 1.35 * np.clip(-s - .15, 0, 1) ** 1.6; yb = -.9 + 1.5 * np.clip(s - .4, 0, 1) ** 1.7 + .5 * np.clip(-s - .6, 0, 1); t = tone(WOOD * .9, .03)
    for z in (-1, 1):
        q = np.linspace(0, 1, 7)[:, None]; prof = np.sin(np.clip(q * 1.35, 0, 1) * np.pi / 2) ** .7; P = np.stack([np.broadcast_to(X, (7, n)), yb + (yt - yb) * q, z * w * (.18 + .82 * prof)], -1); T = np.broadcast_to(t, P.shape) * (.72 + .36 * q[..., None]); T = np.where((np.abs(q[..., None] - .66) < .1), SUGI * .8, T); M.sheet("wood", P, T, 0.0, g, flip=z < 0); M.sheet("wood", P - [0, 0, z * .12], T * .6, 0.0, g, flip=z > 0)
        for k in (1.0, .74, .52): M.bar("wood", P[int(k * 6)] + [0, .02, z * .03], .12, .15, t * (1.2 if k == 1 else .8), g=g)
        for i in range(2, n - 5): M.beam("wood", P[6, i] - [0, .30, -z * .02], P[6, i] + [0, .42, z * .02], .06, .07, t * 1.1, g=g, step=3); 
        M.bar("wood", P[6, 2:n - 4] + UP * .44, .10, .09, t * 1.15, g=g)
        for i in range(3, n - 6): M.beam("wood", P[6, i] + UP * .02, P[6, i + 1] + UP * .42, .03, .03, t * 1.2, g=g, step=3, caps=False); M.beam("wood", P[6, i] + UP * .42, P[6, i + 1] + UP * .02, .03, .03, t * 1.2, g=g, step=3, caps=False)
    dk = np.stack([np.stack([X, yt - .42, z * w * .98], 1) for z in (-1, 0, 1)]); M.sheet("wood", dk, PALE * .75, 0, g, flip=np.cross(dk[0, 1] - dk[0, 0], dk[1, 0] - dk[0, 0])[1] < 0)
    M.box("wood", (-L * .30, 1.95, 0), (L * .24, 1.3, L * .21), SUGI * 1.5, bevel=.03, g=g); M.box("wood", (-L * .30, 2.66, 0), (L * .27, .12, L * .24), PALE * .8, bevel=.03, g=g); lattice(M, south(-L * .40, 1.4, L * .105), .2, L * .20, .2, 1.0, 10, 3, g, SUGI, .5); lattice(M, west(-L * .42, 1.4, -L * .10), .3, L * .17, .2, 1.0, 8, 3, g, SUGI, .5)
    M.lathe("wood", (.2, .2, 0), [(0, .26), (6, .22), (12.4, .14)], PALE * .9, 12, g=g); M.beam("wood", (-.1, 6.2, -L * .22), (-.1, 6.2, L * .22), .22, .24, PALE * .8, g=g); zz = np.linspace(-L * .21, L * .21, 23); M.tube("cloth", np.stack([0 * zz + .22, 5.92 + .10 * np.sin(zz * 5), zz], 1), .30 + .05 * np.sin(zz * 7), WHITE * .92, 12, 0, g)
    for a, b in (((.2, 12.2, 0), (L * .46, 2.9, 0)), ((.2, 12.2, 0), (-L * .46, 2.9, 0)), ((.2, 12.0, 0), (-.6, 1.4, L * .14)), ((.2, 12.0, 0), (-.6, 1.4, -L * .14)), ((-.1, 6.2, L * .21), (-L * .3, 2.7, L * .1)), ((-.1, 6.2, -L * .21), (-L * .3, 2.7, -L * .1))): M.beam("straw", a, b, .035, .035, ROPE * .8, g=g, bend=.25, step=2, caps=False, bevel=.005)
    M.beam("wood", (-L * .47, 1.6, 0), (-L * .54, -.9, 0), .55, .14, t * .9, up=(1, 0, 0), g=g); p = [chochin(M, (-L * .47, 3.7, s * .7), .20, .5, g=g) for s in (-1, 1)]; [M.beam("wood", (-L * .47, 2.4, s * .7), (-L * .47, 3.75, s * .7), .06, .06, SUGI, g=g) for s in (-1, 1)]
    M.tube("cloth", np.stack([np.linspace(L * .49, L * .505, 9), 2.9 - np.linspace(0, 1.4, 9), 0 * zz[:9]], 1), .16, rgb("#2a2320"), 9, 0, g); m = M.at; M.at = None; return [m[0] @ q + m[1] for q in p]
