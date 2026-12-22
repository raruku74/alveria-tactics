"""Chapter 1 diorama - procedural pixel-art textures (64 texels = 1 m). Deterministic.

ch01_grass / ch01_dirt / ch01_rock : seamless 2 m tiles for hd2d_diorama_terrain.gdshader
ch01_foliage_atlas                 : 4 x 2 cells of 64 px cut-out cards for hd2d_foliage.gdshader
    row 0: bush A | bush B | bush C | fern
    row 1: grass tuft A | grass tuft B | reeds | hanging ivy
"""

from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent
SIZE = 128


def rgb(*hexes: str) -> np.ndarray:
    return np.array([[int(h[i : i + 2], 16) for i in (0, 2, 4)] for h in hexes], dtype=np.float32)


GRASS = rgb("2f3a2b", "3d4a30", "4f5c36", "66713f", "828850")
DIRT = rgb("4a3c38", "5a4840", "6b564a", "7d6756", "927a64")
ROCK = rgb("3b3640", "4c4650", "5f5860", "756c70", "8d8280", "a59890")
LEAF = rgb("1d2a26", "2a3d2c", "3c5433", "55703c", "75904a", "9caf5c")
IVY = rgb("1e2c28", "2c4230", "3f5b36", "587641", "7a9650")


def tileable_noise(rng: np.random.Generator, cells: tuple[int, ...], size: int = SIZE) -> np.ndarray:
    acc = np.zeros((size, size))
    amp = 1.0
    for c in cells:
        lat = rng.random((c, c))
        t = np.arange(size) * c / size
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        j = (i + 1) % c
        rows = lat[i] * (1 - f)[:, None] + lat[j] * f[:, None]
        acc += amp * (rows[:, i] * (1 - f) + rows[:, j] * f)
        amp *= 0.55
    return (acc - acc.min()) / (acc.max() - acc.min())


def grass() -> None:
    rng = np.random.default_rng(71)
    n = tileable_noise(rng, (4, 8, 16))
    img = GRASS[np.clip((n * 2.6).astype(int), 0, 2)]
    # short blade clusters: dark root, lit tip
    for _ in range(1150):
        x, y = rng.integers(0, SIZE, 2)
        lvl = int(np.clip(n[y, x] * 3.2 + rng.uniform(0.2, 1.4), 1, 4))
        h = int(rng.integers(2, 5))
        for k in range(h):
            img[(y - k) % SIZE, (x + (k // 2) * (1 if rng.random() < 0.5 else 0)) % SIZE] = GRASS[max(0, lvl - (1 if k == 0 else 0))]
        img[(y + 1) % SIZE, x] = GRASS[0]
    Image.fromarray(img.astype(np.uint8), "RGB").save(OUT / "ch01_grass_64ppm.png")


def dirt() -> None:
    rng = np.random.default_rng(72)
    n = tileable_noise(rng, (4, 8, 16, 32))
    img = DIRT[np.clip((n * 3.4 + 0.3).astype(int), 0, 3)]
    for _ in range(150):  # pebbles: lit top-left, dark bottom
        x, y = rng.integers(0, SIZE, 2)
        w, h = int(rng.integers(2, 6)), int(rng.integers(2, 4))
        tone = int(rng.integers(2, 5))
        for dy in range(h):
            for dx in range(w):
                t = min(4, tone + 1) if dy == 0 else (max(0, tone - 2) if dy == h - 1 else tone)
                img[(y + dy) % SIZE, (x + dx) % SIZE] = DIRT[t]
    Image.fromarray(img.astype(np.uint8), "RGB").save(OUT / "ch01_dirt_64ppm.png")


def rock() -> None:
    """Chunky fractured facets: a stretched toroidal Voronoi with one lit and one shaded edge per facet."""
    rng = np.random.default_rng(73)
    pts = rng.random((44, 2)) * SIZE
    tone = rng.integers(1, 5, len(pts))
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    warp = tileable_noise(rng, (4, 8)) * 14
    d = np.full((len(pts), SIZE, SIZE), 1e9, dtype=np.float32)
    for i, (px, py) in enumerate(pts):
        dx = np.abs((xx + warp) % SIZE - px)
        dy = np.abs(yy - py)
        d[i] = np.hypot(np.minimum(dx, SIZE - dx) * 1.35, np.minimum(dy, SIZE - dy) * 0.80)
    owner = d.argmin(0)
    up, dn = np.roll(owner, 1, 0), np.roll(owner, -1, 0)
    lf, rt = np.roll(owner, 1, 1), np.roll(owner, -1, 1)
    t = tone[owner].astype(int)
    cy = pts[:, 1][owner]
    rel = ((yy - cy + SIZE / 2) % SIZE) - SIZE / 2
    t = t - (rel > 7).astype(int)
    t = np.where((up != owner) | (lf != owner), t + 1, t)
    t = np.where((dn != owner) | (rt != owner), 0, t)
    img = ROCK[np.clip(t, 0, 5)]
    for _ in range(170):
        x, y = rng.integers(0, SIZE, 2)
        k = 0.84 if rng.random() < 0.6 else 1.13
        for dx in range(int(rng.integers(2, 6))):
            img[y, (x + dx) % SIZE] *= k
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(OUT / "ch01_rock_64ppm.png")


class Cell:
    def __init__(self) -> None:
        self.a = np.zeros((64, 64, 4), dtype=np.uint8)

    def px(self, x: float, y: float, c: np.ndarray) -> None:
        xi, yi = int(round(x)), int(round(y))
        if 1 <= xi < 63 and 1 <= yi < 64:
            self.a[yi, xi] = (*np.clip(c, 0, 255).astype(np.uint8), 255)

    def outline(self, c: np.ndarray) -> None:
        m = self.a[..., 3] > 0
        e = np.zeros_like(m)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            e |= np.roll(m, (dy, dx), (0, 1))
        self.a[e & ~m] = (*c.astype(np.uint8), 255)


LEAF_SHAPE = [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (3, 1), (1, 2), (2, 2), (1, -1)]


def bush(seed: int, blobs: list[tuple[float, float, float, float]]) -> Cell:
    rng = np.random.default_rng(seed)
    c = Cell()
    leaves = []
    for bi, (bx, by, rx, ry) in enumerate(blobs):
        for _ in range(int(rx * ry * 0.42)):
            a, r = rng.uniform(0, 2 * np.pi), np.sqrt(rng.random())
            ux, uy = np.cos(a) * r, np.sin(a) * r
            light = 0.50 - 0.50 * uy - 0.30 * ux + rng.normal(0, 0.10)
            leaves.append((bi + light * 0.9, bx + ux * rx, by + uy * ry, light))
    leaves.sort(key=lambda v: v[0])
    for _, x, y, light in leaves:
        lvl = int(np.clip(light * 5.0, 0, 5))
        flip = rng.random() < 0.5
        for lx, ly in LEAF_SHAPE:
            shade = lvl if ly <= 0 else max(0, lvl - 1)
            c.px(x + (3 - lx if flip else lx) - 1.5, min(62, y + ly - 1), LEAF[shade])
    c.outline(rgb("141a20")[0])
    return c


def blades(seed: int, count: int, h_rng: tuple[int, int], spread: float, pal: np.ndarray, reed: bool = False) -> Cell:
    rng = np.random.default_rng(seed)
    c = Cell()
    order = sorted(range(count), key=lambda _: rng.random())
    for k, _ in enumerate(order):
        x0 = 32 + rng.normal(0, spread * 0.45)
        h = int(rng.integers(*h_rng))
        lean = (x0 - 32) / max(spread, 1) * rng.uniform(4, 10) + rng.normal(0, 2)
        base = 0 if k < count * 0.35 else 1
        for i in range(h):
            t = i / h
            x, y = x0 + lean * t * t, 62 - i
            col = pal[min(len(pal) - 1, base + int(t * (len(pal) - 1.6)))]
            c.px(x, y, col)
            if t < 0.55:
                c.px(x + 1, y, pal[max(0, base + int(t * 3) - 1)])
        if reed and rng.random() < 0.5:
            for i in range(7):
                for dx in (0, 1):
                    c.px(x0 + lean + dx, 62 - h - i + 2, rgb("6a4a3a", "4c342e")[dx])
    return c


def ivy(seed: int) -> Cell:
    rng = np.random.default_rng(seed)
    c = Cell()
    for sx in np.linspace(8, 56, 9):
        length = int(rng.integers(24, 60))
        x = float(sx)
        for y in range(0, length, 3):
            x += rng.normal(0, 0.9)
            for _ in range(3):
                ox, oy = rng.integers(-3, 4), rng.integers(-1, 2)
                lvl = int(np.clip(3.4 - y / 22 - ox * 0.25 + rng.normal(0, 0.6), 0, 4))
                for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 0)):
                    c.px(x + ox + dx, 1 + y + oy + dy, IVY[max(0, lvl - dy)])
    c.outline(rgb("16201f")[0])
    return c


def fern(seed: int) -> Cell:
    rng = np.random.default_rng(seed)
    c = Cell()
    for a in np.linspace(-1.25, 1.25, 11):
        ln = rng.uniform(20, 30)
        for t in np.linspace(0, 1, 26):
            x = 32 + np.sin(a) * ln * t
            y = 61 - np.cos(a) * ln * t * 0.95 + 9 * t * t
            lvl = int(np.clip(1 + 3.4 * t - a * 0.5, 0, 5))
            w = int(round(3.4 * (1 - t) + 1))
            for k in range(-w, w + 1):
                c.px(x + k * np.cos(a) * 0.9, y + abs(k) * 0.6, LEAF[max(0, lvl - (abs(k) > 1))])
    return c


def atlas() -> None:
    cells = [
        bush(1, [(20, 48, 17, 13), (45, 47, 16, 14), (32, 36, 19, 16), (31, 52, 24, 10)]),
        bush(2, [(24, 44, 20, 17), (46, 52, 14, 10), (15, 54, 12, 8), (38, 53, 18, 9)]),
        bush(3, [(42, 41, 17, 19), (20, 50, 15, 12), (34, 54, 24, 8)]),
        fern(4),
        blades(5, 26, (12, 26), 15, GRASS),
        blades(6, 16, (8, 17), 11, GRASS),
        blades(7, 15, (26, 48), 10, GRASS, reed=True),
        ivy(8),
    ]
    out = np.zeros((128, 256, 4), dtype=np.uint8)
    for i, c in enumerate(cells):
        out[(i // 4) * 64 : (i // 4) * 64 + 64, (i % 4) * 64 : (i % 4) * 64 + 64] = c.a
    Image.fromarray(out, "RGBA").save(OUT / "ch01_foliage_atlas.png")


def runner() -> None:
    """Worn red runner between the gate and the throne (0.72 m x 1.98 m)."""
    rng = np.random.default_rng(74)
    w, h = 48, 128
    red = rgb("5e1a22", "7c2229", "962c30", "ab3a37")
    gold = rgb("8a6432", "b98a46")
    n = tileable_noise(rng, (4, 8, 16))[:h, :w]
    img = red[np.clip((n * 3.0 + 0.6).astype(int), 0, 3)]
    img[::2, ::2] *= 0.93  # weave
    for x in (3, 4, w - 5, w - 4):
        img[:, x] = gold[1 if x in (3, w - 5) else 0]
    for y in range(6, h - 8, 16):  # plain diamonds, no heraldry
        for k in range(5):
            for x in (w // 2 - k, w // 2 + k - 1):
                img[y + k, x] = gold[1]
                img[y + 9 - k, x] = gold[0]
    for y in (0, 1, h - 2, h - 1):
        img[y] = gold[0] * (0.8 + 0.4 * rng.random((w, 1)))
    for _ in range(26):  # scuffs
        x, y = int(rng.integers(5, w - 8)), int(rng.integers(2, h - 2))
        img[y, x : x + int(rng.integers(2, 6))] *= 0.72
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(OUT / "ch01_runner.png")


if __name__ == "__main__":
    runner()
    grass()
    dirt()
    rock()
    atlas()
    print("wrote 5 textures ->", OUT)
