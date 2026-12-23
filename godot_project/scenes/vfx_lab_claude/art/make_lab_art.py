"""Draws the art that only this test range needs. No image generation; deterministic.

  alma_idle_4f.png / alma_cast_4f.png   4-cell sheets derived from the official alma_ref1_se.png (breathing, wind in the cape)
  *_n.png                               relight normals for hd2d_sprite_pixel.gdshader (Alma, Celia)
  far_city.png / near_bridge.png        two painted parallax layers beyond the canal

Run from anywhere:  python make_lab_art.py      The official sheets are only read.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
SPRITES = HERE.parents[2] / "assets" / "sprites"
N = 64


def normals(sheet: Image.Image, name: str) -> None:
    out = np.zeros((sheet.height, sheet.width, 4), np.uint8)
    for i in range(sheet.width // N):
        cell = np.asarray(sheet.crop((i * N, 0, i * N + N, N)).convert("RGBA"), np.float32)
        a = cell[..., 3] > 127
        lum = cell[..., :3].mean(-1) / 255.0 * a
        blur = lambda m, r: np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255.0
        gy, gx = np.gradient(blur(a.astype(np.float32), 3.0) * 7.0 + blur(lum, 1.0) * 1.3)
        n = np.dstack([-gx, gy, np.full_like(gx, 0.9)])
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        out[:, i * N:i * N + N, :3] = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
        out[:, i * N:i * N + N, 3] = a * 255
    Image.fromarray(out, "RGBA").save(HERE / f"{name}_n.png")


# --- Alma -------------------------------------------------------------------------------------------

def breathe(px: np.ndarray, waist: int) -> np.ndarray:
    """Upper body sinks one pixel: the row at the waist is dropped, the feet never move."""
    out = px.copy()
    out[1:waist + 1] = px[0:waist]
    out[0] = 0
    return out


def cape(px: np.ndarray, lift: float, phase: float) -> np.ndarray:
    """Wind takes the free tail of the cape (left of the body). Whole pixels only."""
    out = px.copy()
    top, bottom, edge = 30, 50, 22
    out[top:bottom + 1, :edge] = 0
    for y in range(top, bottom + 1):
        k = (y - top) / (bottom - top)
        dx = int(round(lift * k * (1.0 + 0.35 * math.sin(phase + k * 4.0))))
        dy = int(round(lift * 0.55 * k))
        row = px[y, :edge]
        for x in range(edge):
            if row[x, 3] > 0 and 0 <= x - dx and y - dy > 0:
                out[y - dy, x - dx] = row[x]
        # close the seam with the nearest cape colour
        solid = np.nonzero(row[:, 3])[0]
        if len(solid) and k < 0.70:
            for x in range(max(0, edge - dx), edge):
                if out[y - dy, x, 3] == 0:
                    out[y - dy, x] = px[y, edge - 1] if px[y, edge - 1, 3] else row[solid[-1]]
    return out


def alma() -> None:
    ref = np.asarray(Image.open(SPRITES / "alma" / "alma_ref1_se.png").convert("RGBA"))
    ref = ref.copy()
    ref[ref[..., 3] < 128] = 0
    low = breathe(ref, 44)
    for name, cells in {
        "alma_idle_4f": [ref, ref, low, low],
        "alma_cast_4f": [cape(ref, a, p) for a, p in ((2.0, 0.0), (3.4, 1.6), (4.4, 3.1), (3.0, 4.7))],
    }.items():
        sheet = Image.new("RGBA", (N * 4, N))
        for i, c in enumerate(cells):
            sheet.paste(Image.fromarray(c, "RGBA"), (i * N, 0))
        sheet.save(HERE / f"{name}.png")
        normals(sheet, name)


# --- Backdrop layers --------------------------------------------------------------------------------

def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


class Layer:
    def __init__(self, w: int, h: int, seed: int):
        self.im = Image.new("RGBA", (w, h))
        self.d = ImageDraw.Draw(self.im)
        self.rng = np.random.default_rng(seed)
        self.w, self.h = w, h

    def r(self, a, b):
        return int(self.rng.integers(a, b + 1))

    def window(self, x, y, lit, tall=3):
        if lit:
            self.d.rectangle((x, y, x + 1, y + tall - 1), fill=(255, 176, 86))
            self.d.point((x, y), fill=(255, 224, 150))
        else:
            self.d.rectangle((x, y, x + 1, y + tall - 1), fill=(26, 24, 52))

    def house(self, x, w, h, wall, roof, lit=0.34):
        b = self.h
        top = b - h
        rise = max(5, int(w * self.rng.uniform(0.42, 0.66)))
        self.d.rectangle((x, top, x + w, b), fill=wall)
        self.d.rectangle((x + int(w * 0.62), top, x + w, b), fill=shade(wall, 0.82))
        self.d.line((x, top, x, b), fill=shade(wall, 1.30))
        apex = x + w // 2 + self.r(-1, 1)
        self.d.polygon([(x - 2, top), (apex, top - rise), (x + w + 2, top)], fill=roof)
        self.d.polygon([(apex, top - rise), (x + w + 2, top), (apex + 1, top)], fill=shade(roof, 0.78))
        self.d.line((x - 2, top, apex, top - rise), fill=shade(roof, 1.65))
        if self.rng.random() < 0.6:
            cx = x + self.r(2, max(3, w // 3))
            self.d.rectangle((cx, top - rise // 2 - 5, cx + 2, top - 2), fill=shade(roof, 0.9))
            self.d.point((cx, top - rise // 2 - 5), fill=shade(roof, 1.8))
        for wy in range(top + 4, b - 5, 8):
            for wx in range(x + 3, x + w - 3, 6):
                self.window(wx, wy, self.rng.random() < lit)

    def spire(self, x, w, h, wall, roof, cap, lit=0.4):
        b = self.h
        top = b - h
        self.d.rectangle((x, top, x + w, b), fill=wall)
        self.d.rectangle((x + int(w * 0.6), top, x + w, b), fill=shade(wall, 0.80))
        self.d.line((x, top, x, b), fill=shade(wall, 1.35))
        self.d.rectangle((x - 1, top, x + w + 1, top + 1), fill=shade(wall, 1.2))
        mid = x + w // 2
        self.d.polygon([(x - 1, top), (mid, top - cap), (x + w + 1, top)], fill=roof)
        self.d.polygon([(mid, top - cap), (x + w + 1, top), (mid + 1, top)], fill=shade(roof, 0.75))
        self.d.line((x - 1, top, mid, top - cap), fill=shade(roof, 1.7))
        self.d.line((mid, top - cap - 4, mid, top - cap), fill=shade(roof, 1.5))
        for wy in range(top + 5, b - 6, 11):
            self.window(mid - 1, wy, self.rng.random() < lit, 4)

    def haze(self, col, start, power=1.4, most=0.9):
        """Mist climbing from the water, in ordered-dither steps."""
        a = np.asarray(self.im).astype(np.float32).copy()
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
        k = np.clip((yy - start) / (self.h - start), 0, 1) ** power * most
        k = np.clip(np.floor(k * 7 + bayer[yy % 4, xx % 4]) / 7, 0, 1)[..., None]
        warm = (a[..., 0:1] > 200)
        k = k * np.where(warm, 0.45, 1.0)
        a[..., :3] = a[..., :3] * (1 - k) + np.array(col, np.float32) * k
        self.im = Image.fromarray(a.astype(np.uint8), "RGBA")


def far_city() -> None:
    L = Layer(960, 104, 11)
    wall, roof = (62, 54, 104), (45, 40, 86)
    x = -6
    while x < L.w:          # rear rank, taller and paler
        w = L.r(13, 24)
        L.house(x, w, L.r(26, 44), shade(wall, 1.12), shade(roof, 1.15), 0.12)
        x += w + L.r(-3, 4)
    for x, w, h, cap in [(60, 9, 56, 24), (150, 7, 48, 22), (232, 12, 60, 30), (250, 12, 60, 30), (330, 7, 46, 20),
                         (408, 8, 50, 22), (560, 8, 52, 26), (636, 13, 58, 34), (700, 7, 46, 20), (760, 9, 54, 26),
                         (836, 11, 60, 30), (905, 7, 47, 21)]:
        L.spire(x, w, h, shade(wall, 0.92), shade(roof, 0.86), cap)
    x = -10
    while x < L.w:          # front rank
        w = L.r(15, 30)
        L.house(x, w, L.r(12, 28), shade(wall, 0.72), shade(roof, 0.70), 0.42)
        x += w + L.r(-2, 5)
    L.haze((104, 82, 140), 46, 1.5, 0.80)
    L.im.save(HERE / "far_city.png")


def near_bridge() -> None:
    """A long low bridge. The arches are open, so the lit harbour shows through."""
    L = Layer(960, 64, 5)
    stone, deck = (45, 42, 78), 26
    im = np.zeros((L.h, L.w, 4), np.uint8)
    span = 96
    for x in range(L.w):
        k = (x - L.w / 2) / (L.w / 2)
        top = int(deck + 9 * k * k)
        im[top:, x] = (*stone, 255)
        im[top, x] = (*shade(stone, 1.75), 255)
        im[top + 1, x] = (*shade(stone, 1.25), 255)
        im[top + 6, x] = (*shade(stone, 0.66), 255)
        im[top + 7, x] = (*shade(stone, 1.35), 255)
        u = ((x + span // 2) % span - span / 2) / 37.0
        if abs(u) < 1.0:
            crown = int(L.h - 25 * math.sqrt(1 - u * u))
            im[crown:, x] = 0
            im[max(0, crown - 3):crown, x] = (*shade(stone, 1.28 if (x // 4) % 2 else 1.05), 255)
    rng = np.random.default_rng(3)
    for _ in range(620):    # coursed blocks
        x, y = int(rng.integers(0, L.w - 8)), int(rng.integers(deck + 9, L.h - 1))
        w = int(rng.integers(4, 9))
        row = y // 4 * 4
        if row + 3 < L.h and im[row:row + 4, x:x + w, 3].all():
            im[row:row + 3, x:x + w, :3] = shade(stone, rng.uniform(0.82, 1.16))
    L.im = Image.fromarray(im, "RGBA")
    L.d = ImageDraw.Draw(L.im)
    for x in range(0, L.w, span):   # a lamp on every pier
        k = (x - L.w / 2) / (L.w / 2)
        y = int(deck + 9 * k * k)
        L.d.rectangle((x - 3, y - 2, x + 3, L.h), fill=shade(stone, 0.88))
        L.d.line((x - 3, y - 2, x - 3, L.h), fill=shade(stone, 1.5))
        L.d.line((x, y - 13, x, y - 2), fill=(20, 18, 38))
        L.d.rectangle((x - 2, y - 17, x + 2, y - 13), fill=(255, 184, 92))
        L.d.rectangle((x - 1, y - 16, x + 1, y - 14), fill=(255, 236, 178))
        L.d.line((x - 3, y - 18, x + 3, y - 18), fill=(20, 18, 38))
        L.d.point((x, y - 19), fill=(20, 18, 38))
    L.haze((70, 58, 112), 34, 1.6, 0.62)
    L.im.save(HERE / "near_bridge.png")


if __name__ == "__main__":
    alma()
    for f in ("celia_idle_se_4f", "celia_attack_se_4f"):
        normals(Image.open(SPRITES / "celia" / f"{f}.png"), f)
    far_city()
    near_bridge()
