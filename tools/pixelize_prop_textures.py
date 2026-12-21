"""Alveria Tactics — Reusable HD-2D Prop Texture Tone-Fix & Pixelizer.

Converts raw Tripo 3D 1024x1024 textures into texel-density-matched, crisp
Octopath Traveler / Triangle Strategy style pixel-art textures (lossless PNG)
while preserving original smooth masters untouched.
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

PROPS_DIR = Path(r"d:\alveria-tactics\godot_project\assets\props")
OUT_PIXEL_DIR = PROPS_DIR / "pixel_tex"
OUT_SMOOTH_DIR = PROPS_DIR / "tuned_smooth"

# Target pixel atlas resolution matched to ~48-60 texels/meter (1:1 parity with 48px 2D hero)
PROP_CONFIGS = {
    "prop_lantern_post_01": {"size": 160, "colors": 48, "contrast": 1.10},
    "prop_wooden_barricade_01": {"size": 128, "colors": 48, "contrast": 1.12},
    "prop_treasure_chest_01_hd": {"size": 128, "colors": 48, "contrast": 1.12},
    "prop_fortress_gate_01_hd": {"size": 256, "colors": 48, "contrast": 1.14},
    "prop_iron_brazier_01": {"size": 128, "colors": 48, "contrast": 1.12},
    "prop_wooden_ladder_01": {"size": 128, "colors": 40, "contrast": 1.12},
    "prop_stone_rubble_pillar_01": {"size": 128, "colors": 44, "contrast": 1.12, "antique_moss_fix": True},
}


def find_albedo_texture(prop_stem: str) -> Path:
    # Tripo extracts BaseColor as *_0_0.jpg (avoid *_0_3.jpg which is Normal map on H3.0)
    matches = sorted(PROPS_DIR.glob(f"{prop_stem}_tripo_image_*_0_0.jpg"))
    if not matches:
        raise FileNotFoundError(f"BaseColor texture not found for {prop_stem}")
    return matches[0]


def rgb_to_hsv_np(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    v = maxc
    deltac = maxc - minc
    s = np.where(maxc > 1e-6, deltac / np.maximum(maxc, 1e-6), 0.0)
    h = np.zeros_like(maxc)
    mask = deltac > 1e-6
    r_eq = mask & (maxc == r)
    g_eq = mask & (maxc == g) & (~r_eq)
    b_eq = mask & (~r_eq) & (~g_eq)
    h[r_eq] = ((g[r_eq] - b[r_eq]) / deltac[r_eq]) % 6.0
    h[g_eq] = ((b[g_eq] - r[g_eq]) / deltac[g_eq]) + 2.0
    h[b_eq] = ((r[b_eq] - g[b_eq]) / deltac[b_eq]) + 4.0
    h = (h / 6.0) % 1.0  # [0, 1)
    return h, s, v


def hsv_to_rgb_np(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h6 = (h % 1.0) * 6.0
    i = np.floor(h6).astype(np.int32)
    f = h6 - i
    p = v * (1.0 - s)
    q = v * (1.0 - s * f)
    t = v * (1.0 - s * (1.0 - f))
    i_mod = i % 6
    r = np.select([i_mod == 0, i_mod == 1, i_mod == 2, i_mod == 3, i_mod == 4, i_mod == 5], [v, q, p, p, t, v])
    g = np.select([i_mod == 0, i_mod == 1, i_mod == 2, i_mod == 3, i_mod == 4, i_mod == 5], [t, v, v, q, p, p])
    b = np.select([i_mod == 0, i_mod == 1, i_mod == 2, i_mod == 3, i_mod == 4, i_mod == 5], [p, p, t, v, v, q])
    return np.stack([r, g, b], axis=-1)


def apply_antique_stone_and_moss_fix(im: Image.Image) -> Image.Image:
    """Shift neon lime-green moss -> muted dark olive-forest moss, and bright white stone -> antique fortress grey-brown."""
    arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    h, s, v = rgb_to_hsv_np(arr)

    # Identify yellowish-green / lime moss pixels (Hue ~ 48deg..135deg => 0.13..0.38)
    hue_in_green = np.clip(1.0 - np.abs(h - 0.23) / 0.13, 0.0, 1.0)
    sat_mask = np.clip((s - 0.14) / 0.20, 0.0, 1.0)
    moss_w = hue_in_green * sat_mask

    # 1) Stone pixels: antique aged fortress stone matching #04 Gate (warm muted taupe-grey)
    stone_rgb = arr.copy()
    stone_rgb[..., 0] *= 0.80
    stone_rgb[..., 1] *= 0.77
    stone_rgb[..., 2] *= 0.71
    # Gentle S-curve contrast around mid-grey so carved cracks remain crisp
    stone_rgb = np.clip((stone_rgb - 0.45) * 1.12 + 0.43, 0.0, 1.0)

    # 2) Moss pixels: shift slightly cooler toward deep forest-olive, drop saturation & value strongly
    h_moss = np.clip(h + 0.048, 0.22, 0.36)
    s_moss = s * 0.44
    v_moss = v * 0.46
    moss_rgb = hsv_to_rgb_np(h_moss, s_moss, v_moss)
    # Blend slightly with warm earthy shadow so moss sits naturally in stone crevices
    moss_rgb[..., 0] *= 0.96
    moss_rgb[..., 2] *= 0.90

    w = moss_w[..., None]
    out = stone_rgb * (1.0 - w) + moss_rgb * w
    out_u8 = np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return Image.fromarray(out_u8, mode="RGB")


def pixelize_image(im: Image.Image, target_size: int, num_colors: int, contrast: float) -> Image.Image:
    # Mild edge crispness before downscaling preserves brick joints, iron bands, rope strands
    work = im.convert("RGB")
    work = work.filter(ImageFilter.UnsharpMask(radius=1.8, percent=115, threshold=3))
    work = ImageEnhance.Contrast(work).enhance(contrast)

    # Downscale with LANCZOS to exact pixel-art resolution
    small = work.resize((target_size, target_size), Image.Resampling.LANCZOS)

    # Clean adaptive palette quantization (FASTOCTREE preserves small accent hues like doors, embers, brass)
    quant = small.quantize(
        colors=num_colors,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGB")
    return quant


def main() -> None:
    OUT_PIXEL_DIR.mkdir(parents=True, exist_ok=True)
    OUT_SMOOTH_DIR.mkdir(parents=True, exist_ok=True)

    for prop_stem, cfg in PROP_CONFIGS.items():
        src_path = find_albedo_texture(prop_stem)
        im = Image.open(src_path).convert("RGB")

        if cfg.get("antique_moss_fix", False):
            im = apply_antique_stone_and_moss_fix(im)
            smooth_out = OUT_SMOOTH_DIR / f"{prop_stem}_antique_smooth.png"
            im.save(smooth_out, format="PNG")
            print(f"[SMOOTH FIX] {smooth_out.name} ({im.size[0]}x{im.size[1]})")

        pix = pixelize_image(im, int(cfg["size"]), int(cfg["colors"]), float(cfg["contrast"]))
        pix_out = OUT_PIXEL_DIR / f"{prop_stem}_pixel.png"
        pix.save(pix_out, format="PNG")
        print(f"[PIXELIZED ] {pix_out.name} ({pix.size[0]}x{pix.size[1]}, {cfg['colors']} colors)")


if __name__ == "__main__":
    main()
