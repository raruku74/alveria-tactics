"""Alveria Tactics - procedural HD-2D terrain pixel tiles (64 texels = 1 m, 2 m x 2 m repeat).

Texel density matches the 64 px / ~1 m character cell, so ground, walls and
sprites share one pixel grain. Deterministic: same seed -> same PNG.
"""

from pathlib import Path

import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parents[1] / "godot_project" / "assets" / "terrain"
SIZE = 128  # 2 m

STONE = [(92, 86, 88), (108, 101, 100), (122, 114, 109), (135, 126, 117), (114, 100, 92), (100, 98, 106)]
MORTAR = (50, 45, 52)
MOSS = [(66, 76, 50), (82, 92, 56)]


def put(img: np.ndarray, x: int, y: int, col: np.ndarray) -> None:
    img[y % SIZE, x % SIZE] = np.clip(col, 0, 255)


def draw_block(img: np.ndarray, rng: np.random.Generator, x0: int, y0: int, w: int, h: int, moss: float) -> None:
    base = np.array(STONE[rng.integers(len(STONE))], dtype=np.float32) * rng.uniform(0.92, 1.06)
    for y in range(h):
        for x in range(w):
            corner = (x in (0, w - 1)) and (y in (0, h - 1))
            if corner:
                continue  # rounded stone corner -> mortar shows through
            c = base.copy()
            if y == 0:
                c *= 1.20
            elif x == 0:
                c *= 1.10
            elif y == h - 1:
                c *= 0.72
            elif x == w - 1:
                c *= 0.84
            put(img, x0 + x, y0 + y, c)
    # hand-placed looking clusters instead of per-pixel noise (noise reads as blur, clusters read as pixel art)
    for _ in range(max(1, w * h // 70)):
        cx, cy = rng.integers(2, max(3, w - 4)), rng.integers(2, max(3, h - 2))
        k = 0.86 if rng.random() < 0.6 else 1.12
        for dx in range(int(rng.integers(2, 5))):
            if cx + dx < w - 1:
                put(img, x0 + cx + dx, y0 + cy, base * k)
    if rng.random() < 0.16:  # crack
        cx, cy = int(rng.integers(3, max(4, w - 3))), 1
        while cy < h - 1:
            put(img, x0 + cx, y0 + cy, base * 0.58)
            cx = int(np.clip(cx + rng.integers(-1, 2), 1, w - 2))
            cy += 1
    if rng.random() < moss:  # moss creeping from the lower joint
        for x in range(w):
            for y in range(int(rng.integers(0, 4))):
                put(img, x0 + x, y0 + h - 1 - y, np.array(MOSS[rng.integers(2)], dtype=np.float32))


def tile(seed: int, row_h: int, widths: tuple[int, ...], moss: float) -> Image.Image:
    rng = np.random.default_rng(seed)
    img = np.empty((SIZE, SIZE, 3), dtype=np.float32)
    img[:] = MORTAR
    for r, y0 in enumerate(range(0, SIZE, row_h)):
        # Random partition of the row that sums exactly to SIZE keeps the tile seamless.
        row: list[int] = []
        while sum(row) < SIZE:
            row.append(int(rng.choice(widths)))
        overflow = sum(row) - SIZE
        row[-1] -= overflow
        if row[-1] < min(widths) // 2 + 2 and len(row) > 1:
            last = row.pop()
            row[-1] += last
        x = (r % 2) * (row_h // 2) + int(rng.integers(0, 6))
        for w in row:
            draw_block(img, rng, x, y0, w - 1, row_h - 1, moss)
            x += w
    return Image.fromarray(img.astype(np.uint8), "RGB")


def fbm_noise(seed: int, size: int = 256) -> Image.Image:
    """Seamless value-noise fBm used by clouds, ridges, mist and flames."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float64)
    amp = 1.0
    for cells in (4, 8, 16, 32, 64):
        lattice = rng.random((cells, cells))
        t = np.arange(size) * cells / size
        i = t.astype(int)
        f = t - i
        f = f * f * (3.0 - 2.0 * f)
        j = (i + 1) % cells
        rows = lattice[i] * (1 - f)[:, None] + lattice[j] * f[:, None]
        acc += amp * (rows[:, i] * (1 - f) + rows[:, j] * f)
        amp *= 0.5
    acc = (acc - acc.min()) / (acc.max() - acc.min())
    return Image.fromarray((acc * 255).astype(np.uint8), "L")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tile(4201, 16, (16, 20, 24), 0.10).save(OUT_DIR / "terrain_cobble_64ppm.png")
    tile(977, 16, (24, 28, 32, 36), 0.13).save(OUT_DIR / "terrain_ashlar_64ppm.png")
    fbm_noise(31).save(OUT_DIR / "noise_fbm_256.png")
    print(f"wrote 3 textures -> {OUT_DIR}")


if __name__ == "__main__":
    main()
