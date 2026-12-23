"""Draws the stand-in battle units, badges and pixel glyphs for Chapter 1 (no image generation involved).

Every unit is a 64x64 cell (feet at y = 60, facing SE like the official Elias sheets) in one 12 x 1 sheet:
idle x 4 | walk x 4 | attack x 4 (hit frame = 2). Shapes are shaded from their own blurred silhouette, which
also yields the normal map used by hd2d_sprite_pixel.gdshader.

Run from anywhere:  python generate_battle_sprites.py [--preview out.png]
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ELIAS = HERE.parents[2] / "assets" / "sprites" / "elias"
N = 64
INK = (22, 16, 32)
EXPOSURE = np.array([0.80, 0.80, 0.84])  # leaves headroom for torch light, like the official Elias sheets

RAMP = {
    "blue": ["#14204a", "#264a9c", "#3f7ad2", "#8cc0f4"], "red": ["#3c0e1a", "#7c1e2a", "#b83834", "#ea7c58"],
    "crimson": ["#22060f", "#541020", "#8a1a2a", "#c43c3a"], "steel": ["#232a3e", "#4e5a74", "#8794ac", "#dae4ea"],
    "dark": ["#14131f", "#2b2a3d", "#48475f", "#77768c"], "gold": ["#4c2a12", "#9c6620", "#dea43e", "#ffe690"],
    "leather": ["#2a1714", "#5a3322", "#8a5634", "#ba8454"], "skin": ["#7a3b2a", "#c47a55", "#efb488", "#ffdab2"],
    "white": ["#454766", "#8a8cac", "#cdcad8", "#f8f2e8"], "wood": ["#2e1a14", "#66401f", "#97642f", "#c9964e"],
    "blonde": ["#5a3414", "#a8702a", "#dda845", "#f8dc82"], "brown": ["#24130f", "#4c2a1c", "#74442a", "#a06a40"],
    "black": ["#12101c", "#262238", "#3c3854", "#625e80"], "teal": ["#10303a", "#1f5c62", "#3a918a", "#86d2b4"],
    "blade": ["#3c4660", "#8c9cb6", "#ccd8e4", "#ffffff"], "fire": ["#7c1c10", "#d8481c", "#ff9a34", "#ffe89a"],
}
RAMP = {k: [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in v] for k, v in RAMP.items()}


class Canvas:
    def __init__(self):
        self.rgb = np.zeros((N, N, 3), np.uint8)
        self.a = np.zeros((N, N), bool)
        self.nrm = np.zeros((N, N, 3), np.float32)
        self.nrm[..., 2] = 1.0

    def mask(self, draw):
        im = Image.new("L", (N, N), 0)
        draw(ImageDraw.Draw(im))
        return np.asarray(im) > 127

    def part(self, m, ramp, soft=2.2, seam=True, bias=0.0):
        """Paints a silhouette with three tones and a dark seam where it overlaps older parts."""
        if not m.any():
            return
        r = RAMP[ramp]
        blur = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(soft)), np.float32) / 255.0
        gy, gx = np.gradient(blur)
        nx, ny = -gx * soft * 2.4, -gy * soft * 2.4
        light = -0.55 * nx - 0.80 * ny + bias
        tone = np.where(light > 0.30, 3, np.where(light > -0.24, 2, 1))
        for i in range(1, 4):
            self.rgb[m & (tone == i)] = r[i]
        nz = np.sqrt(np.clip(1.0 - nx ** 2 - ny ** 2, 0.12, 1.0))
        self.nrm[m] = np.stack([nx, -ny, nz], -1)[m]
        if seam:
            up = np.pad(m, 1)
            ring = (up[:-2, 1:-1] | up[2:, 1:-1] | up[1:-1, :-2] | up[1:-1, 2:]) & ~m & self.a
            self.rgb[ring] = (np.array(r[0]) * 0.85).astype(np.uint8)
        self.a |= m

    # shape helpers ---------------------------------------------------------------------------
    def poly(self, pts, ramp, **k):
        self.part(self.mask(lambda d: d.polygon([(round(x), round(y)) for x, y in pts], fill=255)), ramp, **k)

    def ell(self, cx, cy, rx, ry, ramp, **k):
        self.part(self.mask(lambda d: d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)), ramp, **k)

    def line(self, pts, w, ramp, **k):
        self.part(self.mask(lambda d: d.line([(round(x), round(y)) for x, y in pts], fill=255, width=w, joint="curve")), ramp, **k)

    def dots(self, pts, ramp, tone):
        for x, y in pts:
            x, y = int(round(x)), int(round(y))
            if 0 <= x < N and 0 <= y < N:
                self.rgb[y, x] = RAMP[ramp][tone] if ramp != "ink" else INK
                self.a[y, x] = True

    def finish(self):
        up = np.pad(self.a, 1)
        ring = (up[:-2, 1:-1] | up[2:, 1:-1] | up[1:-1, :-2] | up[1:-1, 2:]) & ~self.a
        self.rgb[ring] = INK
        a = self.a | ring
        rgba = np.dstack([(self.rgb * EXPOSURE).astype(np.uint8), (a * 255).astype(np.uint8)])
        n = self.nrm / np.linalg.norm(self.nrm, axis=-1, keepdims=True)
        nm = np.dstack([((n * 0.5 + 0.5) * 255).astype(np.uint8), (a * 255).astype(np.uint8)])
        return Image.fromarray(rgba, "RGBA"), Image.fromarray(nm, "RGBA")


def rot(p, deg):
    a = math.radians(deg)
    return p[0] * math.cos(a) - p[1] * math.sin(a), p[0] * math.sin(a) + p[1] * math.cos(a)


def shape(c, hand, deg, pts, ramp, **k):
    """Polygon in weapon space: +x runs along the shaft away from the hand; deg 0 = right, -90 = up."""
    c.poly([(hand[0] + rot(p, deg)[0], hand[1] + rot(p, deg)[1]) for p in pts], ramp, **k)


def weapon(c, kind, hand, deg, off=0):
    """off slides a shaft through the hand, so a thrust stays inside the cell."""
    if kind == "sword":
        shape(c, hand, deg, [(4, -1.4), (21, -1.4), (24, 0), (21, 1.4), (4, 1.4)], "blade", soft=1.0)
        shape(c, hand, deg, [(2, -4), (4, -4), (4, 4), (2, 4)], "gold", soft=1.0)
        shape(c, hand, deg, [(-3, -1), (2, -1), (2, 1), (-3, 1)], "leather", soft=1.0)
    elif kind == "katana":
        shape(c, hand, deg, [(3, -1), (14, -2.4), (25, -6), (24, -3.4), (14, 0.4), (3, 1)], "blade", soft=1.0)
        shape(c, hand, deg, [(1.4, -3), (3.4, -3), (3.4, 3), (1.4, 3)], "gold", soft=1.0)
        shape(c, hand, deg, [(-5, -1), (1.4, -1), (1.4, 1), (-5, 1)], "dark", soft=1.0)
    elif kind == "lance":
        shape(c, hand, deg, [(-20 + off, -1), (22 + off, -1), (22 + off, 1), (-20 + off, 1)], "wood", soft=1.0)
        shape(c, hand, deg, [(21 + off, -1.5), (24 + off, -3.6), (33 + off, 0), (24 + off, 3.6), (21 + off, 1.5)], "blade", soft=1.2)
        shape(c, hand, deg, [(18 + off, -2), (21 + off, -2), (21 + off, 2), (18 + off, 2)], "gold", soft=1.0)
    elif kind in ("axe", "greataxe"):
        s = 1.0 if kind == "axe" else 1.3
        L = 17 * (1.0 if kind == "axe" else 1.25)
        shape(c, hand, deg, [(-8, -1), (L + 2, -1), (L + 2, 1), (-8, 1)], "wood", soft=1.0)
        shape(c, hand, deg, [(L - 5 * s, 1), (L - 7 * s, 8 * s), (L, 10 * s), (L + 6 * s, 7 * s), (L + 2 * s, 1)], "steel" if s == 1 else "blade", soft=1.8)
        shape(c, hand, deg, [(L - 3 * s, -1), (L - 4 * s, -5 * s), (L + 2 * s, -5 * s), (L + 1 * s, -1)], "steel" if s == 1 else "gold", soft=1.4)
    elif kind == "staff":
        shape(c, hand, deg, [(-18, -1), (17, -1), (17, 1), (-18, 1)], "wood", soft=1.0)
        x, y = rot((22, 0), deg)
        x, y = hand[0] + x, hand[1] + y
        c.ell(x, y, 5, 5, "gold", soft=1.2)
        c.ell(x, y, 2.4, 2.4, "teal", soft=1.0, bias=0.3)


def bow(c, hand, draw):
    """Vertical bow in front of the body; draw 0..1 bends it and pulls the string back."""
    x, y = hand
    b = 5 - 2 * draw
    c.line([(x - b, y - 17), (x - 1, y - 12), (x + 2, y - 5), (x + 2, y + 5), (x - 1, y + 12), (x - b, y + 17)], 3, "wood", soft=1.0)
    sx = x - b - 11 * draw
    m = c.mask(lambda d: d.line([(x - b, y - 16), (sx, y), (x - b, y + 16)], fill=255, width=1))
    c.rgb[m] = RAMP["white"][3]
    c.a |= m
    if draw > 0.2:
        c.line([(sx, y), (x + 7, y)], 1, "blade", seam=False)
        c.poly([(x + 6, y - 2), (x + 10, y), (x + 6, y + 2)], "steel", soft=0.8)


POSES = []
for i in range(4):  # idle: slow breath
    b = [0, 0, 1, 1][i]
    POSES.append(dict(bob=b, leg=0, lean=0, hand=(0, b), ang=0, cape=[0, 1, 1, 0][i], act=0.0, phase="idle"))
for i in range(4):  # walk: contact, pass, contact, pass
    POSES.append(dict(bob=[1, 0, 1, 0][i], leg=[5, 1, -5, -1][i], lean=1, hand=([1, 0, -1, 0][i], [1, 0, 1, 0][i]), ang=[4, 0, -4, 0][i], cape=[2, 3, 2, 3][i], act=0.0, phase="walk"))
POSES += [
    dict(bob=1, leg=3, lean=0, hand=(0, 0), ang=-10, cape=1, act=0.35, phase="ready"),
    dict(bob=2, leg=4, lean=-3, hand=(-7, -9), ang=-75, cape=0, act=1.0, phase="windup"),
    dict(bob=2, leg=8, lean=5, hand=(7, 3), ang=62, cape=5, act=0.0, phase="strike"),
    dict(bob=1, leg=5, lean=2, hand=(3, 2), ang=38, cape=3, act=0.0, phase="recover"),
]


def legs(c, p, ramp, boot, x=32, w=3.4, top=43, spread=4):
    s = p["leg"]
    for side in (-1, 1):  # far leg first
        dx = spread * -side * -1 * 0.9 + s * side
        lift = 2 if (p["phase"] == "walk" and abs(s) < 3 and side * s > 0) else 0
        fx = x + (spread if side > 0 else -spread) * 0.9 + s * side * 0.9
        hx = x + side * spread * 0.6
        c.poly([(hx - w, top), (hx + w, top), (fx + w * 0.9, 54 - lift), (fx - w * 0.9, 54 - lift)], ramp, bias=-0.25 if side < 0 else 0.0)
        c.poly([(fx - w, 52 - lift), (fx + w, 52 - lift), (fx + w + 3, 59 - lift), (fx - w, 59 - lift)], boot, bias=-0.2 if side < 0 else 0.0)


def face(c, x, y, fem=False):
    c.ell(x + 1.5, y + 2, 7, 7, "skin", soft=3.0, bias=0.34)
    c.dots([(x + 2, y + 2), (x + 2, y + 3), (x + 7, y + 2), (x + 7, y + 3)], "ink", 0)
    if fem:
        c.dots([(x + 1, y + 1), (x + 8, y + 1)], "ink", 0)


def cape(c, p, ramp, x, top, length, w):
    k = p["cape"]
    c.poly([(x - w * 0.5, top), (x + w * 0.4, top), (x + w * 0.2, top + length), (x - w * 0.6 - k, top + length + 1 - k * 0.6), (x - w * 0.9 - k * 1.5, top + length - 3 - k)], ramp, soft=3.0)


def draw_unit(kind, team, wpn, p):
    c = Canvas()
    T = "blue" if team == "player" else "red"
    b, lean = p["bob"], p["lean"]
    x = 32 + lean * 0.6
    hx, hy = 32 + lean, 17 + b           # head centre
    hand = (41 + lean + p["hand"][0], 38 + p["hand"][1])
    off, wide = 0, 4
    rest = {"sword": 25, "katana": 25, "lance": -78, "axe": -74, "greataxe": -82, "staff": -86}.get(wpn, 0)
    ang = rest + p["ang"]
    if wpn in ("lance",):                 # thrust instead of a swing
        ang = {"ready": -30, "windup": -12, "strike": 8, "recover": -8}.get(p["phase"], rest + p["ang"] * 0.4)
        hand = {"windup": (32, 36), "strike": (44, 38), "recover": (40, 38)}.get(p["phase"], hand)
        off = {"ready": -8, "windup": -12, "strike": -15, "recover": -12}.get(p["phase"], 0)
        wide = 0 if p["phase"] in ("ready", "windup", "strike", "recover") else 4
    elif wpn == "staff":
        ang = {"windup": -100, "strike": -62, "recover": -74}.get(p["phase"], rest + p["ang"] * 0.3)
        hand = {"windup": (39, 31), "strike": (46, 32)}.get(p["phase"], hand)
    elif wpn in ("sword", "katana") and p["phase"] == "windup":
        ang, hand = -152, (30, 28 + b)
    elif wpn in ("axe", "greataxe"):
        ang = {"ready": -70, "windup": -150, "strike": 62, "recover": 34}.get(p["phase"], ang)
        hand = {"windup": (30, 28 + b), "strike": (45, 34), "recover": (42, 36)}.get(p["phase"], hand)
        wide = 0 if p["phase"] in ("windup", "strike", "recover") else 3
    back_weapon = p["phase"] == "windup" and wpn not in ("bow", "tome", "staff", "lance")
    if back_weapon:
        weapon(c, wpn, hand, ang, off)

    if kind == "soldier":
        cape(c, p, T, x - 2, 28 + b, 17, 13)
        legs(c, p, "dark", "steel")
        c.poly([(x - 8, 27 + b), (x + 8, 27 + b), (x + 9, 42), (x + 10, 48), (x - 9, 48), (x - 9, 42)], T)
        c.poly([(x - 1, 28 + b), (x + 5, 28 + b), (x + 6, 48), (x - 1, 48)], "white", soft=1.6)
        c.poly([(x - 9, 40), (x + 9, 40), (x + 9, 42), (x - 9, 42)], "leather", soft=1.0)
        c.ell(x - 8, 30 + b, 5, 4, "steel")
        face(c, hx, hy)
        c.poly([(hx - 10, hy + 1), (hx - 8, hy - 8), (hx, hy - 11), (hx + 8, hy - 8), (hx + 11, hy + 1), (hx + 6, hy - 1), (hx - 4, hy - 1), (hx - 6, hy + 8), (hx - 10, hy + 7)], "steel", soft=2.6)
        c.poly([(hx - 1, hy - 10), (hx - 5, hy - 15), (hx - 12, hy - 14 + p["cape"]), (hx - 14, hy - 7 + p["cape"]), (hx - 8, hy - 9)], T, soft=1.8)
        weapon(c, wpn, hand, ang, off)
        c.line([(x + 6, 31 + b), hand], 5, "steel", soft=1.4)
        c.ell(x - 9, 41 + b * 0.5, 6.5, 7.5, T, soft=2.4)
        c.ell(x - 9, 41 + b * 0.5, 2.2, 2.6, "gold", soft=1.0)
    elif kind == "armor_knight":
        legs(c, p, "steel", "steel", w=5, spread=7, top=44)
        c.poly([(x - 14, 26 + b), (x + 14, 26 + b), (x + 15, 40), (x + 11, 50), (x - 11, 50), (x - 15, 40)], "steel", soft=4.0)
        c.poly([(x - 4, 27 + b), (x + 8, 27 + b), (x + 8, 52), (x + 2, 55), (x - 4, 52)], T, soft=2.4)
        c.poly([(x - 14, 40), (x + 14, 40), (x + 14, 43), (x - 14, 43)], "gold", soft=1.0)
        c.poly([(hx - 9, hy - 7), (hx - 4, hy - 11), (hx + 5, hy - 11), (hx + 10, hy - 7), (hx + 10, hy + 7), (hx + 5, hy + 11), (hx - 5, hy + 11), (hx - 9, hy + 7)], "steel", soft=3.4)
        c.poly([(hx - 3, hy), (hx + 10, hy), (hx + 10, hy + 2), (hx - 3, hy + 2)], "black", soft=1.0, bias=-0.6)
        c.line([(hx + 4, hy - 10), (hx + 4, hy + 10)], 2, "gold", soft=0.8)
        c.poly([(hx - 1, hy - 11), (hx + 4, hy - 16), (hx - 5, hy - 16), (hx - 11, hy - 10), (hx - 9, hy - 4)], T, soft=1.8)
        c.ell(x + 13, 30 + b, 6, 5.5, "steel")
        weapon(c, wpn, (hand[0] + wide, hand[1]), ang, off)
        c.line([(x + 14, 32 + b), (hand[0] + wide, hand[1])], 6, "steel", soft=1.6)
        c.ell(x - 13, 30 + b, 7, 6, "steel")
        c.poly([(x - 21, 32 + b), (x - 5, 32 + b), (x - 5, 48), (x - 13, 57), (x - 21, 48)], T, soft=3.4)
        c.line([(x - 13, 34 + b), (x - 13, 53)], 2, "gold", soft=0.8)
        c.line([(x - 19, 41), (x - 7, 41)], 2, "gold", soft=0.8)
    elif kind == "archer":
        cape(c, p, T, x - 1, 27 + b, 16, 16)
        c.poly([(x - 15, 22 + b), (x - 9, 19 + b), (x - 4, 38), (x - 10, 41)], "leather", soft=1.6)
        c.dots([(x - 14, 19 + b), (x - 12, 18 + b), (x - 10, 17 + b), (x - 13, 20 + b), (x - 11, 19 + b)], "white", 3)
        legs(c, p, "brown", "leather", w=3)
        c.poly([(x - 7, 27 + b), (x + 7, 27 + b), (x + 7, 40), (x + 9, 47), (x - 8, 47), (x - 7, 40)], T)
        c.line([(x - 6, 28 + b), (x + 6, 40)], 2, "leather", soft=0.8)
        c.poly([(x - 8, 39), (x + 8, 39), (x + 8, 41), (x - 8, 41)], "leather", soft=1.0)
        face(c, hx, hy)
        c.poly([(hx - 10, hy + 9), (hx - 11, hy - 3), (hx - 6, hy - 10), (hx + 2, hy - 11), (hx + 9, hy - 6), (hx + 10, hy - 1), (hx + 3, hy - 3), (hx - 3, hy + 2), (hx - 3, hy + 9)], T, soft=2.6)
        c.poly([(hx - 4, hy - 9), (hx - 13, hy - 14), (hx - 11, hy - 8)], "white", soft=1.0)
        bh = (46 + lean, 36 + b)
        d = {"ready": 0.4, "windup": 1.0}.get(p["phase"], 0.0)
        bow(c, bh, d)
        c.line([(x + 5, 31 + b), bh], 4, "white", soft=1.2)
        c.line([(x - 5, 31 + b), (x - 8 + 2 * (1 - d), 36 + b), (bh[0] - 5 - 11 * d, bh[1])], 4, "white", soft=1.2)
    elif kind == "mage":
        fem = team == "player"
        hair = "blonde" if fem else "black"
        cape(c, p, "dark" if not fem else T, x, 28 + b, 24, 17)
        if fem:
            c.poly([(hx - 10, hy), (hx - 3, hy), (hx - 4, hy + 20), (hx - 12 - p["cape"], hy + 21)], hair, soft=2.0)
        c.poly([(x - 6, 27 + b), (x + 6, 27 + b), (x + 7, 40), (x + 12 + p["leg"] * 0.3, 57), (x + 5, 59), (x - 7, 59), (x - 12 - p["leg"] * 0.3, 57), (x - 7, 40)], T, soft=3.2)
        c.poly([(x + 1, 29 + b), (x + 4, 29 + b), (x + 7, 58), (x + 2, 58)], "gold", soft=1.0)
        c.poly([(x - 7, 38), (x + 7, 38), (x + 7, 41), (x - 7, 41)], "leather", soft=1.0)
        face(c, hx, hy, fem)
        c.poly([(hx - 9, hy + 5), (hx - 9, hy - 6), (hx + 8, hy - 6), (hx + 3, hy - 1), (hx - 3, hy), (hx - 5, hy + 6)], hair, soft=1.8)
        c.poly([(hx - 7, hy - 5), (hx - 5, hy - 12), (hx - 9, hy - 15 + p["cape"] * 0.4), (hx + 1, hy - 14), (hx + 7, hy - 5)], T, soft=2.4)
        c.ell(hx, hy - 4.5, 14, 3, T, soft=1.4, bias=0.1)
        c.poly([(hx - 7, hy - 7), (hx + 7, hy - 7), (hx + 7, hy - 5.4), (hx - 7, hy - 5.4)], "gold", soft=0.8)
        up = {"windup": -10, "strike": -4}.get(p["phase"], 0)
        th = (44 + lean, 36 + b + up * 0.4)
        c.line([(x + 5, 31 + b), th], 5, T, soft=1.4)
        c.poly([(th[0] - 4, th[1] - 5), (th[0] + 6, th[1] - 7), (th[0] + 7, th[1] + 4), (th[0] - 3, th[1] + 6)], "crimson" if fem else "teal", soft=1.6)
        c.poly([(th[0] - 2, th[1] - 6), (th[0] + 5, th[1] - 8), (th[0] + 5, th[1] - 6), (th[0] - 2, th[1] - 4)], "white", soft=0.8)
        c.dots([(th[0] + 1, th[1] - 1), (th[0] + 2, th[1] - 1), (th[0] + 1, th[1]), (th[0] + 2, th[1])], "gold", 3)
        oh = {"windup": (x - 12, 24 + b), "strike": (x + 17, 25 + b), "ready": (x - 9, 34 + b)}.get(p["phase"], (x - 9, 42 + b))
        c.line([(x - 5, 31 + b), oh], 5, T, soft=1.4)
        c.ell(oh[0], oh[1], 2.2, 2.2, "skin", soft=1.0)
        if p["phase"] in ("windup", "strike"):
            c.ell(oh[0] + 2, oh[1] - 6, 4, 4, "fire" if fem else "teal", soft=1.4, bias=0.3)
    elif kind == "cleric":
        cape(c, p, "white", x, 24 + b, 28, 17)
        c.poly([(x - 6, 27 + b), (x + 6, 27 + b), (x + 7, 40), (x + 11 + p["leg"] * 0.3, 57), (x + 5, 59), (x - 7, 59), (x - 11 - p["leg"] * 0.3, 57), (x - 7, 40)], "white", soft=3.2)
        c.poly([(x, 28 + b), (x + 5, 28 + b), (x + 7, 58), (x + 1, 58)], T, soft=1.4)
        c.poly([(x - 7, 38), (x + 7, 38), (x + 7, 40), (x - 7, 40)], "gold", soft=1.0)
        face(c, hx, hy, True)
        c.poly([(hx - 4, hy - 4), (hx + 7, hy - 4), (hx + 3, hy - 1), (hx - 2, hy + 1), (hx - 3, hy + 6), (hx - 5, hy + 6)], "blonde" if T == "blue" else "brown", soft=1.4)
        c.poly([(hx - 10, hy + 14), (hx - 11, hy - 2), (hx - 6, hy - 10), (hx + 2, hy - 11), (hx + 9, hy - 6), (hx + 10, hy - 2), (hx + 2, hy - 5), (hx - 4, hy), (hx - 4, hy + 13)], "white", soft=2.6)
        c.line([(hx - 7, hy - 7), (hx + 2, hy - 8), (hx + 9, hy - 4)], 2, T, soft=0.8)
        weapon(c, wpn, hand, ang, off)
        c.line([(x + 5, 31 + b), hand], 5, "white", soft=1.4)
        c.line([(x - 5, 31 + b), (x - 6, 40 + b)], 5, "white", soft=1.4)
    elif kind == "fighter":
        legs(c, p, "brown", "leather", w=4.2, spread=5)
        c.poly([(x - 10, 27 + b), (x + 10, 27 + b), (x + 8, 40), (x + 9, 48), (x - 9, 48), (x - 8, 40)], T, soft=3.0)
        c.poly([(x - 6, 28 + b), (x + 7, 28 + b), (x + 3, 36)], "skin", soft=1.8)
        c.poly([(x - 9, 40), (x + 9, 40), (x + 9, 43), (x - 9, 43)], "leather", soft=1.0)
        c.ell(x + 1, 27 + b, 11, 4, "brown", soft=1.8)
        face(c, hx, hy)
        c.poly([(hx - 9, hy + 6), (hx - 10, hy - 3), (hx - 7, hy - 9), (hx - 2, hy - 13), (hx + 4, hy - 11), (hx + 9, hy - 7), (hx + 8, hy - 2), (hx + 2, hy - 2), (hx - 4, hy - 1), (hx - 5, hy + 5)], "brown", soft=2.0)
        c.poly([(hx - 10, hy - 4), (hx + 9, hy - 4), (hx + 9, hy - 2), (hx - 10, hy - 2)], T, soft=0.8)
        c.poly([(hx, hy + 6), (hx + 8, hy + 6), (hx + 5, hy + 11), (hx + 1, hy + 10)], "brown", soft=1.4)
        if not back_weapon:
            weapon(c, wpn, hand, ang, off)
        c.line([(x + 9, 31 + b), hand], 6, "skin", soft=1.8)
        c.line([(x - 9, 31 + b), (x - 12, 38 + b), (x - 8, 43 + b)], 6, "skin", soft=1.8)
        c.ell(x - 9, 43 + b, 3, 3, "leather", soft=1.2)
        c.ell(x - 9, 30 + b, 5.5, 4.5, "steel")
    elif kind in ("myrmidon", "mercenary"):
        myr = kind == "myrmidon"
        if myr:
            c.poly([(hx - 7, hy - 8), (hx - 16 - p["cape"], hy - 4), (hx - 19 - p["cape"], hy + 10), (hx - 13, hy + 6), (hx - 8, hy)], "black", soft=2.0)
        else:
            cape(c, p, "dark", x - 1, 28 + b, 20, 14)
        legs(c, p, "dark" if myr else "brown", "leather", w=3.2)
        c.poly([(x - 7, 27 + b), (x + 7, 27 + b), (x + 7, 40), (x + 10, 50), (x + 2, 47), (x - 9 - p["cape"], 51), (x - 7, 40)], T)
        if not myr:
            c.poly([(x - 6, 28 + b), (x + 8, 28 + b), (x + 7, 38), (x - 5, 38)], "steel", soft=2.4)
        else:
            c.poly([(x - 4, 27 + b), (x + 7, 27 + b), (x + 1, 38)], "white", soft=1.4)
        c.poly([(x - 8, 39), (x + 8, 39), (x + 8, 41), (x - 8, 41)], "gold" if myr else "leather", soft=1.0)
        face(c, hx, hy)
        if myr:
            c.poly([(hx - 9, hy + 6), (hx - 10, hy - 3), (hx - 6, hy - 10), (hx + 2, hy - 11), (hx + 9, hy - 6), (hx + 10, hy), (hx + 6, hy - 3), (hx + 4, hy + 1), (hx, hy - 3), (hx - 4, hy + 1), (hx - 5, hy + 6)], "black", soft=2.2)
            c.line([(hx - 9, hy - 5), (hx - 6, hy - 9)], 3, T, soft=0.8)
        else:
            c.poly([(hx - 9, hy + 8), (hx - 10, hy - 3), (hx - 6, hy - 10), (hx + 2, hy - 11), (hx + 9, hy - 6), (hx + 9, hy - 2), (hx - 2, hy - 2), (hx - 4, hy + 8)], "steel", soft=2.4)
            c.poly([(hx - 10, hy - 3), (hx + 9, hy - 3), (hx + 9, hy - 1), (hx - 10, hy - 1)], T, soft=0.8)
        c.poly([(x - 8, 25 + b), (x + 7, 25 + b), (x + 6, 30 + b), (x - 7, 31 + b)], T, soft=1.6, bias=0.1)
        if not back_weapon:
            weapon(c, wpn, hand, ang, off)
        c.line([(x + 6, 31 + b), hand], 5, "white" if myr else "leather", soft=1.4)
        c.line([(x - 6, 31 + b), (x - 9, 38 + b), (x - 5, 42 + b)], 5, "white" if myr else "leather", soft=1.4)
        if not myr:
            c.ell(x - 7, 30 + b, 5.5, 4.5, "steel")
    elif kind == "boss":
        hy -= 1
        k = p["cape"]
        c.poly([(x - 14, 24 + b), (x + 12, 24 + b), (x + 8, 56), (x - 12 - k, 60), (x - 22 - k * 1.4, 56 - k), (x - 18, 38)], "crimson", soft=4.0)
        legs(c, p, "dark", "dark", w=5.4, spread=7, top=44)
        c.poly([(x - 14, 25 + b), (x + 14, 25 + b), (x + 14, 40), (x + 11, 51), (x - 11, 51), (x - 14, 40)], "dark", soft=4.0, bias=0.06)
        c.poly([(x - 5, 26 + b), (x + 8, 26 + b), (x + 9, 53), (x + 2, 57), (x - 5, 53)], "crimson", soft=2.4)
        c.line([(x - 5, 27 + b), (x - 5, 53), (x + 2, 57), (x + 9, 53), (x + 8, 27 + b)], 1, "gold", soft=0.6, seam=False)
        c.poly([(x - 14, 39), (x + 14, 39), (x + 14, 43), (x - 14, 43)], "gold", soft=1.2)
        c.poly([(hx - 10, hy - 5), (hx - 4, hy - 10), (hx + 5, hy - 10), (hx + 11, hy - 5), (hx + 10, hy + 7), (hx + 5, hy + 11), (hx - 5, hy + 11), (hx - 10, hy + 7)], "dark", soft=3.2, bias=0.10)
        c.poly([(hx - 2, hy + 1), (hx + 11, hy + 1), (hx + 10, hy + 4), (hx - 2, hy + 4)], "black", soft=1.0, bias=-0.6)
        c.dots([(hx + 2, hy + 2), (hx + 3, hy + 2), (hx + 8, hy + 2), (hx + 9, hy + 2)], "fire", 3)
        c.poly([(hx - 11, hy - 3), (hx - 12, hy - 13), (hx - 6, hy - 8), (hx - 2, hy - 15), (hx + 2, hy - 8), (hx + 6, hy - 15), (hx + 8, hy - 8), (hx + 13, hy - 12), (hx + 12, hy - 3)], "gold", soft=1.8, bias=0.08)
        c.dots([(hx + 2, hy - 6), (hx + 3, hy - 6), (hx + 2, hy - 5), (hx + 3, hy - 5)], "red", 2)
        c.ell(x + 14, 29 + b, 7, 6, "dark", bias=0.1)
        if not back_weapon:
            weapon(c, wpn, (hand[0] + wide, hand[1]), ang, off)
        c.line([(x + 14, 31 + b), (hand[0] + wide, hand[1])], 7, "dark", soft=1.8, bias=0.1)
        c.line([(x - 14, 31 + b), (x - 16, 39 + b), (x - 10, 44 + b)], 7, "dark", soft=1.8)
        c.ell(x - 14, 29 + b, 8, 7, "dark", bias=0.12)
        c.poly([(x - 21, 27 + b), (x - 8, 27 + b), (x - 8, 29 + b), (x - 21, 29 + b)], "gold", soft=0.8)
        c.poly([(x + 8, 27 + b), (x + 20, 27 + b), (x + 20, 29 + b), (x + 8, 29 + b)], "gold", soft=0.8)
    if back_weapon:                       # hands stay in front of the raised weapon
        c.ell(hand[0], hand[1], 2.6, 2.6, "leather", soft=1.0)
    return c.finish()


UNITS = {  # file -> class shape, side, weapon
    "ally_soldier": ("soldier", "player", "lance"), "ally_armor": ("armor_knight", "player", "axe"),
    "ally_archer": ("archer", "player", "bow"), "ally_mage": ("mage", "player", "tome"),
    "ally_cleric": ("cleric", "player", "staff"),
    "enemy_soldier": ("soldier", "enemy", "lance"), "enemy_armor": ("armor_knight", "enemy", "lance"),
    "enemy_archer": ("archer", "enemy", "bow"), "enemy_mage": ("mage", "enemy", "tome"),
    "enemy_cleric": ("cleric", "enemy", "staff"), "enemy_fighter": ("fighter", "enemy", "axe"),
    "enemy_myrmidon": ("myrmidon", "enemy", "katana"), "enemy_mercenary": ("mercenary", "enemy", "sword"),
    "enemy_boss": ("boss", "enemy", "greataxe"),
}


def elias_normals():
    """Rounded relight normals for the official sheets (the sheets themselves stay untouched)."""
    for f in ("elias_idle_se_4f", "elias_walk_se_8f", "elias_attack_se_4f"):
        im = Image.open(ELIAS / f"{f}.png").convert("RGBA")
        out = np.zeros((im.height, im.width, 4), np.uint8)
        for i in range(im.width // N):
            cell = np.asarray(im.crop((i * N, 0, i * N + N, N)), np.float32)
            a = cell[..., 3] > 127
            lum = cell[..., :3].mean(-1) / 255.0 * a
            h = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.0)), np.float32) / 255.0
            d = np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255.0
            gy, gx = np.gradient(h * 7.0 + d * 1.3)
            n = np.dstack([-gx, gy, np.full_like(gx, 0.9)])
            n /= np.linalg.norm(n, axis=-1, keepdims=True)
            out[:, i * N:i * N + N, :3] = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
            out[:, i * N:i * N + N, 3] = a * 255
        Image.fromarray(out, "RGBA").save(HERE / f"{f}_n.png")


# --- 11x11 badges and 5x7 glyphs ----------------------------------------------------------------
BADGES = {
    "sword": ["........##.", ".......###.", "......###..", ".....###...", "....###....", ".#.###.....", ".####......", "..###......", ".#.##......", "#...#......", "..........."],
    "lance": [".......####", "......#####", ".....#####.", "......###..", ".....#.#...", "....#......", "...#.......", "..#........", ".#.........", "#..........", "..........."],
    "axe": ["...##.##...", "..###.###..", ".####.####.", ".####.####.", ".####.####.", "..###.###..", ".....#.....", ".....#.....", ".....#.....", ".....#.....", ".....#....."],
    "bow": ["..####.....", ".....##....", "..#...##...", "...#...#...", "....#..##..", "########## ", "....#..##..", "...#...#...", "..#...##...", ".....##....", "..####....."],
    "fire": [".....#.....", "....##.....", "....###....", "...####.#..", "..#####.##.", ".########..", ".####.####.", ".###...###.", ".###...###.", "..###.###..", "...#####..."],
    "wind": ["...####....", "..#....#...", ".......#...", "#######....", "...........", "##########.", "..........#", ".........#.", "######.....", "......#....", "....##....."],
    "thunder": ["......###..", ".....###...", "....###....", "...###.....", "..#######..", "....####...", "....###....", "...###.....", "...##......", "..##.......", "..#........"],
    "staff": ["...####....", "..#....#...", ".#..##..#..", ".#..##..#..", "..#....#...", "...####....", "....##.....", "....##.....", "....##.....", "....##.....", "....##....."],
    "shield": ["###########", "###########", "###########", "###########", "###########", "###########", ".#########.", ".#########.", "..#######..", "...#####...", ".....#....."],
    "crown": ["...........", "#....#....#", "##..###..##", "##..###..##", "###########", "###########", "###########", "...........", "###########", "###########", "..........."],
}
GLYPHS = {
    "0": "01110 11011 11011 11011 11011 11011 01110", "1": "00110 01110 00110 00110 00110 00110 01111",
    "2": "11110 00011 00011 00110 01100 11000 11111", "3": "11110 00011 00011 01110 00011 00011 11110",
    "4": "00110 01110 11010 11010 11111 00010 00010", "5": "11111 11000 11110 00011 00011 00011 11110",
    "6": "01110 11000 11110 11011 11011 11011 01110", "7": "11111 00011 00110 00110 01100 01100 01100",
    "8": "01110 11011 11011 01110 11011 11011 01110", "9": "01110 11011 11011 01111 00011 00011 01110",
    "A": "01110 11011 11011 11111 11011 11011 11011", "B": "11110 11011 11011 11110 11011 11011 11110",
    "C": "01111 11000 11000 11000 11000 11000 01111", "D": "11110 11011 11011 11011 11011 11011 11110",
    "E": "11111 11000 11000 11110 11000 11000 11111", "H": "11011 11011 11011 11111 11011 11011 11011",
    "I": "01110 00100 00100 00100 00100 00100 01110", "K": "11011 11011 11110 11100 11110 11011 11011",
    "L": "11000 11000 11000 11000 11000 11000 11111", "M": "10001 11011 11111 11111 11011 11011 11011",
    "N": "11011 11011 11111 11111 11111 11011 11011", "P": "11110 11011 11011 11110 11000 11000 11000",
    "R": "11110 11011 11011 11110 11110 11011 11011", "S": "01111 11000 11000 01110 00011 00011 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "!": "00100 01110 01110 00100 00100 00000 00100",
    "+": "00000 00100 00100 11111 00100 00100 00000", "-": "00000 00000 00000 11111 00000 00000 00000",
}


def atlases():
    im = Image.new("RGBA", (11 * len(BADGES), 11))
    for i, rows in enumerate(BADGES.values()):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row[:11]):
                if ch == "#":
                    im.putpixel((i * 11 + x, y), (255, 255, 255, 255))
    im.save(HERE / "badges.png")
    im = Image.new("RGBA", (7 * len(GLYPHS), 9))  # 1 px margin holds the dark outline
    for i, rows in enumerate(GLYPHS.values()):
        g = np.zeros((9, 7), bool)
        for y, row in enumerate(rows.split()):
            for x, ch in enumerate(row):
                g[y + 1, x + 1] = ch == "1"
        o = np.zeros_like(g)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                o |= np.roll(np.roll(g, dy, 0), dx, 1)
        for y in range(9):
            for x in range(7):
                if g[y, x]:
                    im.putpixel((i * 7 + x, y), (255, 255, 255, 255))
                elif o[y, x]:
                    im.putpixel((i * 7 + x, y), (20, 12, 28, 255))
    im.save(HERE / "glyphs.png")
    print("badges:", ",".join(BADGES))
    print("glyphs:", "".join(GLYPHS))


def main():
    prev = Image.new("RGBA", (N * 12, N * len(UNITS)), (74, 70, 92, 255))
    for r, (name, spec) in enumerate(UNITS.items()):
        sheet, normal = Image.new("RGBA", (N * 12, N)), Image.new("RGBA", (N * 12, N))
        for i, pose in enumerate(POSES):
            a, n = draw_unit(*spec, pose)
            sheet.paste(a, (i * N, 0))
            normal.paste(n, (i * N, 0))
        sheet.save(HERE / f"{name}.png")
        normal.save(HERE / f"{name}_n.png")
        prev.alpha_composite(sheet, (0, r * N))
    elias_normals()
    atlases()
    if "--preview" in sys.argv:
        prev.convert("RGB").resize((prev.width * 2, prev.height * 2), 0).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
