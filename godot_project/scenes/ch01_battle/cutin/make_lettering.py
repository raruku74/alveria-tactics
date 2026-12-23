"""Paints the two kanji of the critical cut-in: no font, every stroke is a brush path below.

Output (R = when the brush passes, 0..1 over the whole word; A = ink):
  brush_hitsu.png, brush_satsu.png   1024 x 1024 dry-brush characters for pattern C
Also bakes the refined Mincho version used by A and B from the installed Yu Mincho Demibold:
  mincho_hitsu.png, mincho_satsu.png  512 x 512, A = ink

Run:  python make_lettering.py [--preview out.png]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
N = 1024
rng = np.random.default_rng(1226)

# (points [x, y, half width], dryness)   canvas 1000 x 1000, y down
HITSU = [
    ([(405, 70, 14), (455, 120, 44), (520, 205, 50), (548, 262, 20)], 0.15),
    ([(806, 110, 18), (752, 222, 58), (606, 470, 44), (398, 704, 34), (190, 866, 20), (24, 950, 3)], 0.85),
    ([(250, 322, 14), (280, 392, 50), (288, 560, 38), (322, 744, 42), (436, 846, 56), (604, 866, 66), (742, 826, 58), (800, 738, 28), (812, 590, 3)], 0.70),
    ([(152, 455, 8), (134, 540, 34), (92, 650, 46), (40, 722, 12)], 0.25),
    ([(812, 372, 12), (890, 450, 46), (956, 560, 56), (972, 640, 20)], 0.35),
]
SATSU = [
    ([(440, 48, 26), (360, 150, 40), (240, 272, 30), (70, 380, 4)], 0.45),
    ([(120, 118, 12), (220, 176, 36), (350, 268, 46), (430, 330, 18)], 0.35),
    ([(48, 500, 18), (160, 486, 34), (330, 462, 32), (468, 446, 22)], 0.40),
    ([(262, 352, 20), (274, 460, 40), (276, 700, 38), (270, 880, 44), (212, 916, 16), (150, 872, 3)], 0.72),
    ([(232, 540, 26), (178, 640, 30), (100, 742, 20), (20, 818, 3)], 0.60),
    ([(322, 548, 10), (382, 604, 38), (438, 676, 34), (452, 716, 12)], 0.25),
    ([(604, 82, 22), (606, 190, 36), (578, 310, 28), (500, 424, 4)], 0.45),
    ([(606, 104, 22), (720, 90, 32), (806, 86, 40), (800, 210, 34), (806, 322, 34), (872, 352, 38), (950, 330, 30), (972, 240, 4)], 0.35),
    ([(528, 520, 18), (650, 500, 34), (806, 476, 46), (770, 590, 38), (662, 752, 34), (540, 872, 24), (400, 956, 4)], 0.65),
    ([(540, 588, 10), (640, 690, 34), (770, 822, 56), (880, 900, 70), (996, 936, 5)], 0.75),
]


def spline(pts, step=5.0):
    p = np.array(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        n = max(4, int(np.hypot(*(p[i + 1, :2] - p[i, :2])) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - 3 * c + d - a) * t ** 3))
    out = np.vstack(out + [p[-2][None]])
    out[:, 2] = np.maximum(out[:, 2], 1.0)
    return out


def smooth_noise(shape, cells, seed):
    """Value noise, cells = (rows, columns) of the coarse grid."""
    r = np.random.default_rng(seed).random((cells[0] + 1, cells[1] + 1)).astype(np.float32)
    return np.asarray(Image.fromarray(r).resize((shape[1], shape[0]), Image.BICUBIC))


def paint(strokes, name):
    ink = np.zeros((N, N), np.float32)
    when = np.zeros((N, N), np.float32)
    total = sum(len(spline(s)) for s, _ in strokes) + 26 * len(strokes)
    clock = 0
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    for k, (pts, dry) in enumerate(strokes):
        path = spline(pts)
        path[:, :2] = path[:, :2] * (N - 60) / 1000 + 30
        path[:, 2] *= N / 1000
        tang = np.gradient(path[:, :2], axis=0)
        tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-6
        arc = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path[:, :2], axis=0).T))])
        # nearest path sample per pixel, inside the stroke's box
        pad = path[:, 2].max() + 24
        x0, y0 = np.maximum(path[:, :2].min(0) - pad, 0).astype(int)
        x1, y1 = np.minimum(path[:, :2].max(0) + pad, N).astype(int)
        bx, by = xx[y0:y1, x0:x1], yy[y0:y1, x0:x1]
        best = np.full(bx.shape, 1e9, np.float32)
        idx = np.zeros(bx.shape, np.int32)
        for i in range(len(path)):
            d = ((bx - path[i, 0]) ** 2 + (by - path[i, 1]) ** 2) / path[i, 2] ** 2
            m = d < best
            best[m], idx[m] = d[m], i
        rel_x, rel_y = bx - path[idx, 0], by - path[idx, 1]
        side = (rel_x * -tang[idx, 1] + rel_y * tang[idx, 0]) / path[idx, 2]   # -1..1 across
        dist = np.sqrt(best)
        u = arc[idx] / arc[-1]
        # bristles: noise that is long along the stroke and fine across it
        hair = smooth_noise((256, 512), (46, 7), 100 + k + len(name) * 31)
        hair2 = smooth_noise((256, 512), (110, 16), 300 + k + len(name) * 31)
        hv = np.clip((side * 0.5 + 0.5) * 255, 0, 255).astype(int)
        hu = np.clip(u * 511, 0, 511).astype(int)
        bristle = 0.62 * hair[hv, hu] + 0.38 * hair2[hv, hu]
        starve = dry * np.clip((u - 0.16) / 0.84, 0, 1) ** 1.05          # the brush runs out of ink
        starve += 0.16 * dry * np.clip(np.abs(side) - 0.45, 0, 1)
        edge = smooth_noise((2, 512), (1, 150), 500 + k)[(side > 0).astype(int), hu] - 0.5     # frayed along each flank
        edge += 0.8 * (smooth_noise((2, 512), (1, 26), 700 + k)[(side > 0).astype(int), hu] - 0.5)
        body = np.clip((1.02 + (0.05 + 0.14 * u * dry) * edge - dist) * path[idx, 2] * 0.55 + 0.5, 0, 1)
        gate = np.clip((bristle - starve * 1.02) * 8.0 + 0.5, 0, 1)
        a = body * gate
        t = (clock + idx) / total
        fresh = a > ink[y0:y1, x0:x1]
        first = ink[y0:y1, x0:x1] < 0.04
        when[y0:y1, x0:x1] = np.where(fresh & first, t, when[y0:y1, x0:x1])
        ink[y0:y1, x0:x1] = np.maximum(ink[y0:y1, x0:x1], a)
        # flecks thrown forward from the end of fast strokes
        for _ in range(int(16 * dry) + 3):
            i = int(rng.uniform(0.55, 1.0) * (len(path) - 1))
            f = rng.uniform(0.6, 2.6) * path[i, 2] + rng.uniform(4, 26)
            q = path[i, :2] + tang[i] * rng.uniform(0, 40) + np.array([-tang[i, 1], tang[i, 0]]) * f * rng.choice([-1, 1])
            r = rng.uniform(1.4, 6.0) * rng.random() + 1.2
            cx, cy = np.clip(q, 10, N - 11).astype(int)
            w = np.s_[cy - 10:cy + 10, cx - 10:cx + 10]
            spot = np.clip(r - np.hypot(xx[w] - q[0], (yy[w] - q[1]) * 1.25) + 0.5, 0, 1)
            when[w] = np.where((spot > ink[w]) & (ink[w] < 0.04), (clock + i) / total, when[w])
            ink[w] = np.maximum(ink[w], spot)
        clock += len(path) + 26
    # spread the time value past the edge, so filtering never mixes in zeros
    hole = ink < 0.04
    w = Image.fromarray((when * 255).astype(np.uint8))
    grown = np.asarray(w.filter(ImageFilter.MaxFilter(5)))
    when8 = np.where(hole, grown, np.asarray(w)).astype(np.uint8)
    out = np.dstack([when8, when8, when8, (ink * 255).astype(np.uint8)])
    Image.fromarray(out, "RGBA").save(HERE / f"{name}.png", optimize=True)
    return ink


def mincho(ch, name):
    ft = ImageFont.truetype("C:/Windows/Fonts/yumindb.ttf", 470)
    im = Image.new("L", (512, 512), 0)
    box = ft.getbbox(ch)
    ImageDraw.Draw(im).text((256 - (box[0] + box[2]) / 2, 256 - (box[1] + box[3]) / 2), ch, font=ft, fill=255)
    a = np.asarray(im)
    Image.fromarray(np.dstack([np.full_like(a, 255)] * 3 + [a]), "RGBA").save(HERE / f"{name}.png", optimize=True)


if __name__ == "__main__":
    a, b = paint(HITSU, "brush_hitsu"), paint(SATSU, "brush_satsu")
    mincho("必", "mincho_hitsu")
    mincho("殺", "mincho_satsu")
    if "--preview" in sys.argv:
        Image.fromarray(255 - (np.hstack([a, b]) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--preview") + 1])
