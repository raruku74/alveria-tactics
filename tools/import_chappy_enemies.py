"""
Import & Standardize Chappy Empire_Battle 9-Enemy Animation Packs (Alveria Tactics)
===================================================================================
Converts left-facing (SW) 128x64 Chappy sheets into our unified right-facing (SE)
foot_y=60 Godot standard under:
  D:/alveria-tactics/godot_project/assets/sprites/enemies/enemy_<id>/

Preserves 100% hard alpha (0/255), zero pixel distortion, and full 14f idle/walk/compat-attack
plus 32f dedicated attack sheets with exact per-class fps / released_frame / hit_frame metadata.
"""

import json
import os
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SRC_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f\scratch\empire_battle\empire"
RAW_ARCHIVE = r"D:\alveria-tactics\assets_raw\pixel_chars\enemies_chappy"
OUT_ROOT = r"D:\alveria-tactics\godot_project\assets\sprites\enemies"
VERIFY_IMG = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f\scratch\empire_exported_se_verify.png"

CELL_W = 128
CELL_H = 64

# (uid, display_ja, atk32_fps, released_frame, impact_frame, weapon_family)
UNITS = [
    ("soldier",   "帝国槍兵",       30.0, 18, 18, "lance"),
    ("fighter",   "帝国斧戦士",     26.0, 20, 20, "axe"),
    ("armor",     "帝国重装騎士",   22.0, 21, 21, "axe"),
    ("mercenary", "帝国傭兵",       30.0, 18, 18, "sword"),
    ("myrmidon",  "帝国剣士",       32.0, 18, 18, "sword"),
    ("archer",    "帝国弓兵",       24.0, 20, 25, "bow"),
    ("mage",      "帝国魔道士",     16.0, 20, 25, "tome"),
    ("cleric",    "帝国従軍司祭",   18.0, 19, 21, "staff"),
    ("boss",      "帝国砦守備隊長", 21.0, 20, 20, "axe"),
]


def flip_and_shift_frames(strip_im: Image.Image, n_frames: int, dy: int) -> tuple[Image.Image, dict]:
    """Flip each 128x64 cell horizontally (SW -> SE) and shift vertically by dy (safe check)."""
    arr = np.array(strip_im.convert("RGBA"))
    assert arr.shape == (CELL_H, n_frames * CELL_W, 4), f"Unexpected shape {arr.shape}"
    out = np.zeros_like(arr)
    y_mins, y_maxs = [], []
    semi_total = 0
    for i in range(n_frames):
        cell = arr[:, i * CELL_W:(i + 1) * CELL_W].copy()
        # Enforce hard alpha
        cell[..., 3] = np.where(cell[..., 3] >= 128, 255, 0)
        # Flip horizontally (SW -> SE)
        cell = cell[:, ::-1, :]
        ys, xs = np.where(cell[..., 3] > 0)
        if len(ys):
            # Shift down by dy only if bottom row allows without clipping bottom (y<=63)
            shift = dy if (ys.max() + dy < CELL_H) else 0
            shifted = np.zeros_like(cell)
            if shift > 0:
                shifted[shift:] = cell[:-shift]
            elif shift < 0:
                shifted[:shift] = cell[-shift:]
            else:
                shifted = cell
            cell = shifted
            ys2, _ = np.where(cell[..., 3] > 0)
            y_mins.append(int(ys2.min()))
            y_maxs.append(int(ys2.max()))
        semi_total += int(((cell[..., 3] > 0) & (cell[..., 3] < 255)).sum())
        out[:, i * CELL_W:(i + 1) * CELL_W] = cell
    stats = {
        "y_min": min(y_mins) if y_mins else -1,
        "y_max": max(y_maxs) if y_maxs else -1,
        "semi": semi_total,
    }
    return Image.fromarray(out, "RGBA"), stats


def main():
    # Archive raw Chappy files cleanly
    os.makedirs(RAW_ARCHIVE, exist_ok=True)
    for fn in os.listdir(SRC_DIR):
        shutil.copy2(os.path.join(SRC_DIR, fn), os.path.join(RAW_ARCHIVE, fn))

    # Wipe old kitbashed enemy directories cleanly
    if os.path.exists(OUT_ROOT):
        shutil.rmtree(OUT_ROOT)
    os.makedirs(OUT_ROOT, exist_ok=True)

    manifest = {
        "standard": "chappy_empire_128x64_se",
        "cell_size": [CELL_W, CELL_H],
        "pivot_x": CELL_W // 2,
        "foot_y": 60,
        "feet_px": 4.0,
        "facing_default": "SE",
        "mirror_for_left_sw": True,
        "note": "All 9 universal Imperial enemies + Ch.1 Boss. Idle/Walk/Compat-Attack are 14f (128x64); Dedicated Attack is 32f (128x64). Center 64px (x=32..96) is the logical tile body.",
        "enemies": {},
    }

    verify_tiles = []

    for uid, name_ja, atk32_fps, rel_f, hit_f, weapon_fam in UNITS:
        eid = f"enemy_{uid}"
        out_dir = os.path.join(OUT_ROOT, eid)
        os.makedirs(out_dir, exist_ok=True)

        base_im = Image.open(os.path.join(SRC_DIR, f"{uid}.png")).convert("RGBA")
        atk32_im = Image.open(os.path.join(SRC_DIR, f"{uid}_attack.png")).convert("RGBA")

        idle_raw = base_im.crop((0, 0, 14 * CELL_W, CELL_H))
        walk_raw = base_im.crop((0, CELL_H, 14 * CELL_W, 2 * CELL_H))
        atk14_raw = base_im.crop((0, 2 * CELL_H, 14 * CELL_W, 3 * CELL_H))

        # Shift +1px downward (foot_y 59 -> 60) to match hero sprites identically!
        idle_se, s_idle = flip_and_shift_frames(idle_raw, 14, dy=1)
        walk_se, s_walk = flip_and_shift_frames(walk_raw, 14, dy=1)
        atk14_se, s_atk14 = flip_and_shift_frames(atk14_raw, 14, dy=1)
        atk32_se, s_atk32 = flip_and_shift_frames(atk32_im, 32, dy=1)

        # Save all sheets
        idle_se.save(os.path.join(out_dir, f"{eid}_idle_se_14f.png"))
        walk_se.save(os.path.join(out_dir, f"{eid}_walk_se_14f.png"))
        atk14_se.save(os.path.join(out_dir, f"{eid}_attack_se_14f.png"))
        atk32_se.save(os.path.join(out_dir, f"{eid}_attack_se_32f.png"))

        # Save 64x64 center ref1_se standing icon/fallback
        ref1_64 = idle_se.crop((32, 0, 96, 64))
        ref1_64.save(os.path.join(out_dir, f"{eid}_ref1_se.png"))

        meta = {
            "character_id": eid,
            "display_name": name_ja,
            "weapon_family": weapon_fam,
            "archetype": "chappy_empire_128x64",
            "cell_size": [CELL_W, CELL_H],
            "pivot_x": CELL_W // 2,
            "foot_y": 60,
            "facing_default": "SE",
            "mirror_for_left_sw": True,
            "ref1_64x64": f"{eid}_ref1_se.png",
            "sheets": {
                "idle_14f": {
                    "file": f"{eid}_idle_se_14f.png",
                    "cell_size": [CELL_W, CELL_H],
                    "hframes": 14, "vframes": 1, "fps": 9.0, "loop": True,
                },
                "walk_14f": {
                    "file": f"{eid}_walk_se_14f.png",
                    "cell_size": [CELL_W, CELL_H],
                    "hframes": 14, "vframes": 1, "fps": 18.0, "loop": True,
                },
                "attack_14f": {
                    "file": f"{eid}_attack_se_14f.png",
                    "cell_size": [CELL_W, CELL_H],
                    "hframes": 14, "vframes": 1, "fps": 20.0, "loop": False,
                    "released_frame": 7, "hit_frame": 7,
                },
                "attack_32f": {
                    "file": f"{eid}_attack_se_32f.png",
                    "cell_size": [CELL_W, CELL_H],
                    "hframes": 32, "vframes": 1, "fps": atk32_fps, "loop": False,
                    "released_frame": rel_f, "hit_frame": hit_f,
                },
            },
        }
        with open(os.path.join(out_dir, f"{eid}_sprite_meta.json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)

        manifest["enemies"][eid] = {
            "display_name": name_ja,
            "weapon_family": weapon_fam,
            "dir": f"res://assets/sprites/enemies/{eid}/",
            "meta": f"res://assets/sprites/enemies/{eid}/{eid}_sprite_meta.json",
            "attack_32f_fps": atk32_fps,
            "released_frame": rel_f,
            "hit_frame": hit_f,
        }

        print(
            f"{eid:16s} ({name_ja:7s}) | "
            f"idle y={s_idle['y_min']:2d}..{s_idle['y_max']:2d} | "
            f"walk y={s_walk['y_min']:2d}..{s_walk['y_max']:2d} | "
            f"atk14 y={s_atk14['y_min']:2d}..{s_atk14['y_max']:2d} | "
            f"atk32 y={s_atk32['y_min']:2d}..{s_atk32['y_max']:2d} | "
            f"semi={s_idle['semi']+s_walk['semi']+s_atk14['semi']+s_atk32['semi']}"
        )

        # Save SE-facing Idle F0 and Atk32 hit frame for quick visual sanity check
        verify_tiles.append((
            eid, name_ja,
            idle_se.crop((0, 0, CELL_W, CELL_H)),
            atk32_se.crop((hit_f * CELL_W, 0, (hit_f + 1) * CELL_W, CELL_H)),
        ))

    with open(os.path.join(OUT_ROOT, "enemies_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    # Render quick SE-facing verification strip (Idle SE + Attack Hit SE for all 9)
    sc = 2
    pw, ph = CELL_W * sc, CELL_H * sc
    pad = 6
    W = pad + 2 * (pw + pad)
    H = 34 + 9 * (ph + pad) + 6
    vc = Image.new("RGB", (W, H), (20, 22, 32))
    vd = ImageDraw.Draw(vc)
    vd.text((pad, 8), "EXPORTED SE-FACING VERIFY (foot_y=60 green line | 0 semi-alpha)", fill=(242, 232, 208))
    for i, (eid, _, im_i, im_a) in enumerate(verify_tiles):
        y0 = 32 + i * (ph + pad)
        for ci, im_t in enumerate((im_i, im_a)):
            x0 = pad + ci * (pw + pad)
            bg = Image.new("RGB", (pw, ph), (34, 38, 52))
            bd = ImageDraw.Draw(bg)
            bd.line([(0, 61 * sc), (pw, 61 * sc)], fill=(80, 150, 90))
            bd.line([(64 * sc, 0), (64 * sc, ph)], fill=(70, 82, 110))
            up = im_t.resize((pw, ph), Image.NEAREST)
            bg.paste(up, (0, 0), up)
            vc.paste(bg, (x0, y0))
            vd.rectangle([x0, y0, x0 + pw - 1, y0 + ph - 1], outline=(80, 88, 112))
            vd.text((x0 + 4, y0 + 3), f"{eid} {'IDLE' if ci == 0 else 'HIT'}", fill=(235, 240, 250))
    vc.save(VERIFY_IMG)
    print("EXPORT COMPLETE & VERIFY SHEET SAVED:", VERIFY_IMG)


if __name__ == "__main__":
    main()
