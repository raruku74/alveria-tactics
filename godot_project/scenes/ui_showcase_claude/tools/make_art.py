"""Draws the suite's own icons, scrollwork and cloth, and prepares the two backdrops and the map copy.
python tools/make_art.py <out_dir> <camp.png> <talk.png>      then: tools/pack.gd -- <out_dir>
Everything here is original geometry; nothing is traced from the reference screenshots."""
import math, sys, json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
N, S = 128, 8            # final cell, supersampling
K = N * S / 100.0        # icons are written in a 100 x 100 space


class Pen:
    def __init__(self):
        self.im = Image.new("L", (N * S, N * S), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, v=255): self.d.polygon([(x * K, y * K) for x, y in pts], fill=v)
    def disc(self, x, y, r, v=255): self.d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=v)
    def oval(self, x, y, rx, ry, v=255): self.d.ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], fill=v)
    def ring(self, x, y, r, w, v=255): self.disc(x, y, r, v); self.disc(x, y, r - w, 0)

    def line(self, pts, w, v=255):
        self.d.line([(x * K, y * K) for x, y in pts], fill=v, width=int(w * K), joint="curve")
        for x, y in (pts[0], pts[-1]): self.disc(x, y, w / 2, v)

    def arc(self, x, y, r, a, b, w, v=255):
        self.line([(x + r * math.cos(math.radians(t)), y + r * math.sin(math.radians(t))) for t in np.linspace(a, b, 48)], w, v)

    def turned(self, deg, dx=0, dy=0):
        self.im = self.im.rotate(-deg, Image.BICUBIC, translate=(int(dx * K), int(dy * K))); self.d = ImageDraw.Draw(self.im); return self

    def plus(self, o):
        self.im = Image.fromarray(np.maximum(np.asarray(self.im), np.asarray(o.im))); self.d = ImageDraw.Draw(self.im); return self


def curve(p0, p1, p2, p3, n=40):
    t = np.linspace(0, 1, n)[:, None]; p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return [tuple(p) for p in (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3]


I = {}
def icon(f): I[f.__name__.strip("_")] = f; return f

def blade(p):
    p.poly([(50, 3), (58, 14), (57, 64), (43, 64), (42, 14)]); p.line([(50, 16), (50, 60)], 2.4, 90)
    p.poly([(28, 63), (72, 63), (75, 69), (68, 72), (32, 72), (25, 69)]); p.poly([(46, 72), (54, 72), (54, 88), (46, 88)]); p.disc(50, 92, 6)
@icon
def sword(p): blade(p); p.turned(45)
@icon
def battle(p):
    blade(p); p.turned(45); q = Pen(); blade(q); q.turned(-45); p.plus(q)
@icon
def lance(p):
    p.poly([(50, 1), (60, 24), (54, 34), (46, 34), (40, 24)]); p.line([(50, 8), (50, 30)], 2.4, 90)
    p.poly([(47, 33), (53, 33), (53, 99), (47, 99)]); p.poly([(38, 36), (62, 36), (59, 42), (41, 42)]); p.turned(45)
@icon
def axe(p):
    p.poly([(47, 6), (53, 6), (54, 97), (46, 97)]); b = curve((54, 16), (66, 16), (78, 8), (86, 2)) + curve((86, 2), (97, 22), (97, 38), (86, 58)) + curve((86, 58), (78, 50), (66, 44), (54, 44))
    p.poly(b); p.poly([(46, 20), (30, 26), (30, 34), (46, 40)]); p.turned(24, -6, 0)
@icon
def bow(p):
    p.line(curve((26, 6), (88, 14), (88, 86), (26, 94)), 7); p.line([(26, 6), (26, 94)], 2.4, 190); p.line([(8, 50), (84, 50)], 4); p.poly([(96, 50), (82, 42), (82, 58)]); p.poly([(4, 42), (16, 50), (4, 58)])
@icon
def staff(p):
    p.poly([(47, 38), (53, 38), (53, 98), (47, 98)]); p.ring(50, 22, 19, 5); p.disc(50, 22, 8); p.poly([(38, 41), (62, 41), (56, 48), (44, 48)]); p.turned(30)
@icon
def tome(p):
    p.poly([(16, 12), (78, 8), (84, 84), (22, 90)]); p.poly([(26, 17), (29, 17), (34, 84), (31, 84)], 70); p.poly([(56, 28), (68, 47), (59, 68), (46, 49)], 70); p.poly([(56.5, 38), (62, 48), (58, 58), (52, 49)])
@icon
def fire(p):
    p.poly(curve((52, 3), (58, 26), (88, 40), (82, 68)) + curve((82, 68), (78, 92), (60, 97), (50, 97)) + curve((50, 97), (30, 97), (16, 82), (18, 62)) + curve((18, 62), (20, 46), (32, 42), (32, 26)) + curve((32, 26), (42, 32), (44, 40), (43, 48)) + curve((43, 48), (54, 36), (56, 20), (52, 3)))
    p.poly(curve((52, 54), (56, 68), (68, 70), (64, 82)) + curve((64, 82), (60, 92), (40, 92), (37, 80)) + curve((37, 80), (36, 68), (50, 66), (52, 54)), 90)
@icon
def wind(p):
    p.line([(8, 36), (60, 36)], 8); p.arc(60, 22, 14, 90, -150, 8); p.line([(8, 54), (78, 54)], 8); p.arc(78, 66, 12, -90, 140, 8); p.line([(20, 72), (50, 72)], 8); p.arc(50, 82, 10, -90, 130, 8)
@icon
def thunder(p): p.poly([(60, 2), (22, 54), (46, 54), (34, 98), (80, 40), (54, 40)])
@icon
def ice(p):
    for a in range(0, 180, 60):
        q = Pen(); q.line([(50, 5), (50, 95)], 6)
        for s in (1, -1):
            y = 50 - 30 * s; q.line([(50, y), (36, y - 12 * s)], 5); q.line([(50, y), (64, y - 12 * s)], 5)
        p.plus(q.turned(a))
@icon
def light(p):
    p.disc(50, 50, 17)
    for a in range(0, 360, 45):
        q = Pen(); r = 2 if a % 90 == 0 else 12; q.poly([(50, r), (55, 28), (45, 28)]); p.plus(q.turned(a))
@icon
def dark(p): p.disc(46, 50, 42); p.disc(62, 42, 34, 0); p.disc(70, 60, 8)
@icon
def shield(p):
    e = [(50, 4)] + curve((50, 4), (62, 14), (76, 17), (88, 16)) + curve((88, 16), (90, 56), (76, 82), (50, 97)) + curve((50, 97), (24, 82), (10, 56), (12, 16)) + curve((12, 16), (24, 17), (38, 14), (50, 4))
    p.poly(e); c = lambda k: [(50 + (x - 50) * k, 50 + (y - 50) * k) for x, y in e]; p.poly(c(.80), 80); p.poly(c(.66))
@icon
def broken(p):
    shield(p); p.line([(58, 0), (44, 26), (60, 44), (40, 66), (54, 100)], 9, 0)
@icon
def ring(p): p.ring(50, 62, 33, 9); p.poly([(50, 4), (66, 18), (50, 36), (34, 18)]); p.poly([(50, 11), (58, 18), (50, 28), (42, 18)], 110)
@icon
def hourglass(p):
    p.poly([(20, 4), (80, 4), (80, 14), (20, 14)]); p.poly([(20, 86), (80, 86), (80, 96), (20, 96)])
    g = curve((28, 14), (28, 40), (46, 42), (46, 50)) + curve((46, 50), (46, 58), (28, 60), (28, 86)) + [(72, 86)] + curve((72, 86), (72, 60), (54, 58), (54, 50)) + curve((54, 50), (54, 42), (72, 40), (72, 14)); p.poly(g)
    p.poly([(35, 17), (65, 17), (63, 27), (37, 27)], 0); p.poly(curve((34, 80), (38, 66), (62, 66), (66, 80)) , 0)
@icon
def danger(p):
    p.ring(50, 50, 40, 7); p.ring(50, 50, 20, 6); p.disc(50, 50, 6)
    for a in range(0, 360, 90): q = Pen(); q.poly([(46, 0), (54, 0), (54, 22), (46, 22)]); p.plus(q.turned(a))
@icon
def moon(p): p.disc(46, 52, 42); p.disc(64, 38, 36, 0); p.poly([(74, 16), (78, 26), (88, 30), (78, 34), (74, 44), (70, 34), (60, 30), (70, 26)])
@icon
def back(p): p.line([(26, 40), (62, 40)], 9); p.arc(62, 60, 20, -90, 90, 9); p.line([(62, 80), (34, 80)], 9); p.poly([(6, 40), (32, 19), (32, 61)])
@icon
def log(p):
    for y in (18, 40, 62, 84): p.line([(30, y), (90, y)], 8); p.disc(12, y, 6)
@icon
def auto(p): p.arc(50, 50, 36, -50, 250, 9); p.poly([(80, 2), (84, 34), (54, 26)]); p.poly([(41, 34), (68, 50), (41, 66)])
@icon
def skip(p): p.poly([(8, 16), (46, 50), (8, 84)]); p.poly([(44, 16), (82, 50), (44, 84)]); p.poly([(82, 16), (92, 16), (92, 84), (82, 84)])
@icon
def helm(p):
    p.poly(curve((14, 58), (12, 8), (88, 8), (86, 58)) + [(84, 86), (62, 96), (56, 62), (44, 62), (38, 96), (16, 86)]); p.poly([(22, 48), (46, 54), (46, 60), (24, 58)], 0); p.poly([(78, 48), (54, 54), (54, 60), (76, 58)], 0); p.poly([(47, 2), (53, 2), (54, 50), (46, 50)]); p.line([(43, 14), (43, 48)], 2, 0); p.line([(57, 14), (57, 48)], 2, 0)
@icon
def star(p):
    for a in (0, 90, 180, 270): q = Pen(); q.poly([(50, 2), (59, 41), (50, 50), (41, 41)]); p.plus(q.turned(a))
    for a in (45, 135, 225, 315): q = Pen(); q.poly([(50, 20), (56, 44), (50, 50), (44, 44)], 170); p.plus(q.turned(a))
@icon
def talk(p):
    p.poly([(8, 12), (74, 12), (80, 18), (80, 52), (74, 58), (38, 58), (20, 76), (22, 58), (8, 58), (2, 52), (2, 18)]); p.poly([(88, 34), (98, 40), (98, 76), (92, 82), (84, 82), (84, 96), (68, 82), (46, 82), (46, 66), (82, 66), (88, 58)], 190)
    for x in (22, 41, 60): p.disc(x, 35, 5, 0)
@icon
def map_(p):
    p.poly([(4, 18), (34, 8), (66, 18), (96, 8), (96, 82), (66, 92), (34, 82), (4, 92)]); p.line([(34, 12), (34, 80)], 3, 60); p.line([(66, 20), (66, 88)], 3, 60); p.line([(16, 70), (28, 52)], 5, 0); p.line([(42, 44), (56, 52)], 5, 0); p.line([(74, 42), (84, 30)], 5, 0)
@icon
def bag(p): p.poly(curve((30, 34), (0, 60), (6, 96), (50, 96)) + curve((50, 96), (94, 96), (100, 60), (70, 34))); p.poly([(28, 6), (72, 6), (66, 24), (34, 24)]); p.poly([(30, 26), (70, 26), (70, 32), (30, 32)], 170); p.poly([(50, 50), (62, 66), (50, 82), (38, 66)], 60)
@icon
def next_(p): p.poly([(26, 6), (76, 50), (26, 94), (38, 50)])
@icon
def prev(p): p.poly([(74, 6), (24, 50), (74, 94), (62, 50)])
@icon
def up(p): p.poly([(50, 8), (90, 60), (62, 54), (62, 92), (38, 92), (38, 54), (10, 60)])
@icon
def down(p): p.poly([(50, 92), (90, 40), (62, 46), (62, 8), (38, 8), (38, 46), (10, 40)])
@icon
def check(p): p.line([(12, 54), (38, 80), (88, 20)], 15)
@icon
def cross(p): p.line([(18, 18), (82, 82)], 14); p.line([(82, 18), (18, 82)], 14)
@icon
def flag(p): p.poly([(16, 4), (24, 4), (24, 98), (16, 98)]); p.poly([(26, 8), (92, 14), (76, 34), (90, 56), (26, 54)])
@icon
def crown(p): p.poly([(8, 26), (30, 48), (50, 10), (70, 48), (92, 26), (84, 78), (16, 78)]); p.poly([(16, 84), (84, 84), (84, 94), (16, 94)])
@icon
def fist(p):
    for x in (18, 36, 54, 72): p.d.rounded_rectangle([x * K, 20 * K, (x + 15) * K, 60 * K], 7 * K, fill=255)
    p.d.rounded_rectangle([14 * K, 48 * K, 88 * K, 84 * K], 12 * K, fill=255); p.line([(20, 62), (56, 62)], 4, 60)
@icon
def hidden(p):
    for a in range(0, 360, 90): q = Pen(); q.poly([(50, 2), (64, 40), (50, 50), (40, 40)]); p.plus(q.turned(a))
    p.disc(50, 50, 7, 0)
@icon
def boot(p): p.poly([(26, 6), (62, 6), (60, 50), (92, 66), (94, 84), (22, 84)]); p.poly([(22, 88), (94, 88), (94, 96), (22, 96)], 180); p.line([(28, 22), (60, 22)], 4, 60)
@icon
def restart(p): p.arc(50, 52, 36, -40, 230, 10); p.poly([(88, 6), (88, 42), (54, 30)])

names = list(I)
cols = 8; rows = -(-len(names) // cols)
sheet = Image.new("L", (cols * N, rows * N), 0)
for i, n in enumerate(names):
    p = Pen(); I[n](p)
    cell = Image.new("L", (N, N), 0); cell.paste(p.im.resize((N - 12, N - 12), Image.LANCZOS), (6, 6))
    sheet.paste(cell, ((i % cols) * N, (i // cols) * N))
rgba = Image.new("RGBA", sheet.size, (255, 255, 255, 255)); rgba.putalpha(sheet); rgba.save(OUT / "icons.png")
(OUT / "icons.json").write_text(json.dumps({"cell": N, "cols": cols, "names": names}))


def scroll(size=512):
    """A corner of vine scrollwork growing from the top-left: tapering spirals with leaf buds."""
    s = 4; im = Image.new("L", (size * s, size * s), 0); d = ImageDraw.Draw(im); u = size * s / 100
    def spiral(cx, cy, r, a0, turns, w, direction=1):
        for t in np.linspace(0, 1, 420):
            a = math.radians(a0) + direction * t * turns * 2 * math.pi; q = r * (1 - t) ** 1.15; k = w * (1 - .72 * t) / 2
            x, y = cx + q * math.cos(a), cy + q * math.sin(a); d.ellipse([(x - k) * u, (y - k) * u, (x + k) * u, (y + k) * u], fill=255)
        d.ellipse([(cx - w * .8) * u, (cy - w * .8) * u, (cx + w * .8) * u, (cy + w * .8) * u], fill=255)
    def vine(p0, p1, p2, p3, w0, w1):
        pts = curve(p0, p1, p2, p3, 300)
        for i, (x, y) in enumerate(pts): k = (w0 + (w1 - w0) * i / 299) / 2; d.ellipse([(x - k) * u, (y - k) * u, (x + k) * u, (y + k) * u], fill=255)
    def leaf(x, y, l, a):
        a = math.radians(a); c, s_ = math.cos(a), math.sin(a); f = lambda px, py: ((x + px * c - py * s_) * u, (y + px * s_ + py * c) * u)
        pts = curve((0, 0), (l * .3, -l * .34), (l * .7, -l * .26), (l, 0)) + curve((l, 0), (l * .7, l * .1), (l * .3, l * .16), (0, 0)); d.polygon([f(*q) for q in pts], fill=255)
    vine((4, 4), (4, 40), (14, 58), (30, 60), 3.2, 2.2); vine((4, 4), (40, 4), (58, 14), (60, 30), 3.2, 2.2)
    spiral(30, 46, 14, 90, 1.7, 2.3, -1); spiral(46, 30, 14, 0, 1.7, 2.3, 1)
    vine((6, 30), (8, 60), (10, 78), (5, 95), 2.2, .6); vine((30, 6), (60, 8), (78, 10), (95, 5), 2.2, .6)
    for l in [(9, 62, 15, 40), (62, 9, 15, 50), (7, 78, 10, 60), (78, 7, 10, 30), (17, 17, 17, 45), (12, 40, 10, 10), (40, 12, 10, 80)]: leaf(*l)
    a = im.resize((size // 2, size // 2), Image.LANCZOS); o = Image.new("RGBA", a.size, (255, 255, 255, 255)); o.putalpha(a); o.save(OUT / "scroll.png")
scroll()

# Woven damask that tiles: two interleaved lozenge flowers
n = 128; y, x = np.mgrid[0:n, 0:n] / n
def flower(cx, cy):
    dx = (x - cx + .5) % 1 - .5; dy = ((y - cy + .5) % 1 - .5); r = np.hypot(dx, dy * .8); a = np.arctan2(dy * .8, dx)
    return np.clip((.21 + .055 * np.cos(4 * a) - r) * 60, 0, 1) * (1 - np.clip((.13 + .04 * np.cos(4 * a + math.pi) - r) * 60, 0, 1)) + np.clip((.05 - r) * 60, 0, 1)
w = np.clip(flower(.5, .5) + flower(0, 0), 0, 1); loz = np.abs(((x + y) * 2) % 1 - .5) < .02; loz2 = np.abs(((x - y) * 2) % 1 - .5) < .02
w = np.maximum(w, (loz | loz2) * .5) * (.8 + .2 * ((np.arange(n)[:, None] // 2 + np.arange(n)[None] // 2) % 2))
c = Image.new("RGBA", (n, n), (255, 255, 255, 255)); c.putalpha(Image.fromarray((w * 255).astype("uint8"))); c.save(OUT / "cloth.png")

# Soft round glow and a streak for the phase band
g = 256; y, x = (np.mgrid[0:g, 0:g] + .5) / g * 2 - 1; r = np.hypot(x, y); a = np.clip(1 - r, 0, 1) ** 2.4
a = np.maximum(a, np.clip(1 - np.abs(x), 0, 1) ** 1.6 * np.exp(-(y * 34) ** 2)); a = np.maximum(a, np.clip(1 - np.abs(y), 0, 1) ** 3 * np.exp(-(x * 40) ** 2) * .8)
o = Image.new("RGBA", (g, g), (255, 255, 255, 255)); o.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"))); o.save(OUT / "flare.png")

if len(sys.argv) > 3:
    Image.open(sys.argv[2]).convert("RGB").filter(ImageFilter.GaussianBlur(1.2)).save(OUT / "camp.png")
    Image.open(sys.argv[3]).convert("RGB").filter(ImageFilter.GaussianBlur(3.0)).save(OUT / "talk.png")
Image.open(Path(__file__).parent.parent / "art/alveria_world_map_v4_copy.jpg").convert("RGB").save(OUT / "map.png")
print(len(names), "icons")
