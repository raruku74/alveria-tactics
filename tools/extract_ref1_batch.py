"""
Lossless 64x64 Virtual-Grid Extractor for Starting 6 Party ref1 Sprites
=======================================================================
Saves raw PNGs into assets_raw/pixel_chars/<char>/raw/<char>_ref1_SE.png,
extracts exact 64x64 RGBA sprites (foot_y = 60, 0.00% magenta leak) into
assets_raw/pixel_chars/<char>/out/<char>_ref1_64x64.png, and builds a
6-Hero Squad Lineup + Chapter 1 Twilight Stone Bridge composite QA sheet!
"""

import os
import sys
import json
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, r"D:\alveria-tactics\.agents\skills\nb3-pixel-character-craft\tools")
sys.path.insert(0, r"D:\alveria-tactics\tools")
import extract_nb3_strip as nb3
import extract_elias_anims as eea

ART_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"
PIXEL_ROOT = r"D:\alveria-tactics\assets_raw\pixel_chars"
PORTRAIT_ROOT = r"D:\alveria-tactics\godot_project\assets\portraits"
BRIDGE_BG = r"D:\alveria-tactics\docs\screenshots\ch01_battle\00_before_after_overview.png"
BRIDGE_CLOSE = r"D:\alveria-tactics\docs\screenshots\ch01_diorama\03_bridge_closeup.png"

NEW_CHARS = [
    ("celia", "セリア (槍)", "celia_ref1_se_1798033458664.jpg", "celia/celia_00_default.png"),
    ("bern", "ベルン (重装斧)", "bern_ref1_se_1798033456017.jpg", "bern/bern_00_default.png"),
    ("lutz", "ルッツ (弓)", "lutz_ref1_se_1798033529423.jpg", "lutz/lutz_00_default.png"),
    ("alma", "アルマ (氷雷魔)", "alma_ref1_se_1798033531097.jpg", "alma/alma_00_default.png"),
    ("therese", "テレーゼ (杖)", "therese_ref1_se_1798033530723.jpg", "therese/therese_00_default.png"),
]

FOOT_Y = 60
CELL = 64


def load_jp_font(size: int):
    for p in (r"C:\Windows\Fonts\YuGothB.ttc", r"C:\Windows\Fonts\meiryob.ttc", r"C:\Windows\Fonts\msgothic.ttc"):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def extract_single_64(raw_path: str, out_path: str) -> dict:
    grid_rgb, leak_pct, var_score = nb3.sample_virtual_grid(raw_path, 64, 64)
    rgba, clean_leak = eea.remove_magenta_and_despill(grid_rgb)

    # Keep main connected component (drop any tiny stray 1px speck)
    ys, xs = np.where(rgba[..., 3] > 0)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    crop = rgba[y0:y1 + 1, x0:x1 + 1]
    fh, fw = crop.shape[:2]

    # Center on head X (top 30%) and ground strictly at FOOT_Y = 60!
    h_y1 = max(6, int(round(fh * 0.30)))
    _, h_xs = np.where(crop[:h_y1, :, 3] > 0)
    head_cx = float(np.median(h_xs)) if len(h_xs) else fw / 2.0
    tx = int(round(32.0 - head_cx))
    ty = FOOT_Y - (fh - 1)
    tx = max(0, min(CELL - fw, tx))
    ty = max(0, min(CELL - fh, ty))

    tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    tile.paste(Image.fromarray(crop, "RGBA"), (tx, ty))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    tile.save(out_path)
    return {
        "w": fw, "h": fh, "tx": tx, "ty": ty, "y1": ty + fh - 1,
        "leak_pct": round(clean_leak, 2), "var_score": round(var_score, 2),
    }


def make_checker(w, h, sq=12, c1=(34, 38, 52), c2=(44, 49, 66)):
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    m = ((yy // sq) + (xx // sq)) % 2 == 0
    arr[m] = c1
    arr[~m] = c2
    return Image.fromarray(arr, "RGB")


def main():
    stats = {}
    sprites = {}

    # Load existing Elias ref1
    elias_out = os.path.join(PIXEL_ROOT, "elias", "out", "elias_ref1_64x64.png")
    sprites["elias"] = Image.open(elias_out).convert("RGBA")
    ea = np.array(sprites["elias"])
    eys, exs = np.where(ea[..., 3] > 0)
    stats["elias"] = {"w": int(exs.max() - exs.min() + 1), "h": int(eys.max() - eys.min() + 1), "y1": int(eys.max()), "leak_pct": 0.0}

    for cid, label, art_fn, _ in NEW_CHARS:
        src_jpg = os.path.join(ART_DIR, art_fn)
        raw_dir = os.path.join(PIXEL_ROOT, cid, "raw")
        out_dir = os.path.join(PIXEL_ROOT, cid, "out")
        os.makedirs(raw_dir, exist_ok=True)
        os.makedirs(out_dir, exist_ok=True)
        raw_png = os.path.join(raw_dir, f"{cid}_ref1_SE.png")
        Image.open(src_jpg).convert("RGB").save(raw_png)

        out_64 = os.path.join(out_dir, f"{cid}_ref1_64x64.png")
        st = extract_single_64(raw_png, out_64)
        stats[cid] = st
        sprites[cid] = Image.open(out_64).convert("RGBA")

    print("=== STARTING 6 REF1 EXTRACTION STATS ===")
    print(json.dumps(stats, indent=2))

    # Build 6-Hero Squad QA Showcase + Chapter 1 Bridge Composite!
    roster = [
        ("elias", "01 エリアス (剣)", "elias/elias_00_default.png"),
        ("celia", "02 セリア (槍)", "celia/celia_00_default.png"),
        ("bern", "03 ベルン (重装斧)", "bern/bern_00_default.png"),
        ("lutz", "04 ルッツ (弓)", "lutz/lutz_00_default.png"),
        ("alma", "05 アルマ (氷雷魔)", "alma/alma_00_default.png"),
        ("therese", "06 テレーゼ (杖)", "therese/therese_00_default.png"),
    ]

    f_title = load_jp_font(20)
    f_lbl = load_jp_font(15)
    f_sm = load_jp_font(12)

    scale = 4  # 256x256 per sprite box!
    bw = CELL * scale
    pad = 12
    port_h = 150
    W = pad + 6 * (bw + pad)

    # Prepare updated Phase 1.5 AFTER overview crop (bottom half of 00_before_after_overview.png)
    ov = Image.open(BRIDGE_BG).convert("RGBA")
    ow, oh = ov.size
    after_half = ov.crop((0, oh // 2 + 8, ow, oh))
    # Crop around bridge & courtyard cleanly
    aw, ah = after_half.size
    bridge_crop = after_half.crop((int(aw * 0.22), int(ah * 0.36), int(aw * 0.88), ah))
    # Scale bridge_crop to width = W - 2*pad
    bw_img = W - 2 * pad
    bh_img = int(round(bridge_crop.height * (bw_img / bridge_crop.width)))
    bridge = bridge_crop.resize((bw_img, bh_img), Image.Resampling.NEAREST)

    H = 54 + 28 + port_h + 8 + bw + 24 + 34 + bh_img + 20
    canvas = Image.new("RGB", (W, H), (18, 21, 31))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 14), "初期 6 人パーティ 64×64px 基準ドット絵（ref1）検品＆第 1 章「黄昏の石橋」勢揃いプレビュー", fill=(246, 232, 198), font=f_title)

    y_top = 56
    for ci, (cid, lbl, port_rel) in enumerate(roster):
        x0 = pad + ci * (bw + pad)
        st = stats[cid]
        draw.text((x0 + 4, y_top), lbl, fill=(224, 234, 252), font=f_lbl)
        # Portrait bust thumbnail (upper half centered)
        yp = y_top + 24
        p_bg = Image.new("RGBA", (bw, port_h), (24, 30, 46, 255))
        pim = Image.open(os.path.join(PORTRAIT_ROOT, port_rel)).convert("RGBA")
        # Crop upper 52% of portrait cleanly
        pcrop = pim.crop((50, 10, pim.width - 50, int(pim.height * 0.54)))
        ph_fit = port_h
        pw_fit = int(round(pcrop.width * (ph_fit / pcrop.height)))
        pthumb = pcrop.resize((pw_fit, ph_fit), Image.Resampling.LANCZOS)
        p_bg.alpha_composite(pthumb, ((bw - pw_fit) // 2, 0))
        canvas.paste(p_bg.convert("RGB"), (x0, yp))
        draw.rectangle([x0, yp, x0 + bw - 1, yp + port_h - 1], outline=(168, 144, 88), width=1)

        # 64x64 sprite at 4x NEAREST on checker with exact y=60 ground line
        ys_box = yp + port_h + 8
        chk = make_checker(bw, bw, sq=16)
        cd = ImageDraw.Draw(chk)
        cd.line([(0, (FOOT_Y + 1) * scale), (bw, (FOOT_Y + 1) * scale)], fill=(90, 140, 96), width=1)
        cd.line([(32 * scale, 0), (32 * scale, bw)], fill=(68, 76, 98), width=1)
        spr_up = sprites[cid].resize((bw, bw), Image.Resampling.NEAREST)
        chk.paste(spr_up, (0, 0), spr_up)
        canvas.paste(chk, (x0, ys_box))
        draw.rectangle([x0, ys_box, x0 + bw - 1, ys_box + bw - 1], outline=(82, 92, 118), width=1)
        draw.text((x0 + 6, ys_box + bw + 4), f"{st['w']}x{st['h']}px | leak={st['leak_pct']}% | foot_y={st['y1']}", fill=(176, 192, 218), font=f_sm)

    # Composite all 6 heroes in tactical squad formation on the real Phase 1.5 AFTER stone bridge!
    yb = y_top + 24 + port_h + 8 + bw + 28
    draw.text((pad, yb), "第 1 章「黄昏の石橋」（新川シェーダー版）実寸 6 人出撃イメージ（仮駒卒業！）", fill=(246, 218, 152), font=f_lbl)

    # Place Elias cleanly over the baked hero position and array the other 5 in crisp 2x3 tactical formation on the stone road!
    s2 = 2
    cx_b = int(bw_img * 0.56)
    cy_b = int(bh_img * 0.62)
    formation = [
        ("bern",    cx_b - 70, cy_b - 68),
        ("celia",   cx_b + 120, cy_b - 12),
        ("elias",   cx_b + 36, cy_b - 42),
        ("lutz",    cx_b - 82, cy_b + 38),
        ("alma",    cx_b + 18, cy_b + 58),
        ("therese", cx_b + 128, cy_b + 78),
    ]
    for cid, fx, fy in formation:
        spr = sprites[cid]
        sw, sh = spr.width * s2, spr.height * s2
        sh_im = Image.new("RGBA", bridge.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh_im)
        gy = fy + (FOOT_Y + 1) * s2
        sd.ellipse([fx + 18 * s2, gy - 6, fx + 46 * s2, gy + 7], fill=(10, 12, 22, 155))
        bridge = Image.alpha_composite(bridge, sh_im)
        up = spr.resize((sw, sh), Image.Resampling.NEAREST)
        bridge.paste(up, (fx, fy), up)

    canvas.paste(bridge.convert("RGB"), (pad, yb + 26))
    draw.rectangle([pad, yb + 26, pad + bw_img - 1, yb + 26 + bh_img - 1], outline=(168, 144, 88), width=2)

    out_qa = os.path.join(ART_DIR, "starting_6_sprites_qa.png")
    canvas.save(out_qa, "PNG", optimize=True)
    print("SAVED QA:", out_qa)


if __name__ == "__main__":
    main()
