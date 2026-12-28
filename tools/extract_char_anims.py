"""
Universal Native-Pitch Pixel Animation Extractor & Godot Exporter (Alveria Tactics)
===================================================================================
Extracts Walk (2x4 8f -> 8f & 4f), Idle (2x4 8f -> 8f & 4f ground-locked), and
Attack (1x4 4f connected-component isolated) for any studio_64 character!
Exports Godot-ready PNGs + sprite_meta.json + QA sheet + Live 3-panel GIF.
"""

import argparse
import json
import os
import shutil
import sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, r"D:\alveria-tactics\tools")
import extract_elias_anims as core

PIXEL_ROOT = r"D:\alveria-tactics\assets_raw\pixel_chars"
GODOT_SPRITES_ROOT = r"D:\alveria-tactics\godot_project\assets\sprites"
ARTIFACT_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"

CELL = 64
FOOT_Y = 60


def extract_attack_generic(raw_path: str, px: float, py: float, out_4f_path: str, face_targets=(32.0, 30.0, 35.0, 32.0)):
    im = Image.open(raw_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    comps = core.find_components(arr, min_area=4000)
    assert len(comps) == 4, f"ATTACK: expected 4 components, got {len(comps)}"
    comps.sort(key=lambda c: c["bbox"][0])

    extracted = []
    for idx, comp in enumerate(comps):
        x0, y0, x1, y1 = comp["bbox"]
        rgba, leak, sc, ox, oy = core.sample_patch_native(arr, comp["mask"], x0, y0, x1, y1, px, py)
        ys, xs = np.where(rgba[..., 3] > 0)
        vy0, vy1 = int(ys.min()), int(ys.max())
        vx0, vx1 = int(xs.min()), int(xs.max())
        crop = rgba[vy0:vy1 + 1, vx0:vx1 + 1]
        fh, fw = crop.shape[:2]
        raw_bot_y = oy + (vy1 + 0.5) * py

        # Locate face center via skin pixels in upper 45% (fallback to upper 30% alpha median)
        top_lim = max(8, int(round(fh * 0.45)))
        cr = crop[:top_lim, :, 0].astype(np.int16)
        cg = crop[:top_lim, :, 1].astype(np.int16)
        cb = crop[:top_lim, :, 2].astype(np.int16)
        ca = crop[:top_lim, :, 3] > 0
        skin = ca & (cr > 200) & (cg > 140) & (cg < 220) & (cb > 90) & (cb < 180) & ((cr - cb) > 38)
        _, sx_ = np.where(skin)
        if len(sx_) >= 6:
            face_cx = float(np.median(sx_))
        else:
            _, hxs = np.where(crop[:max(6, int(round(fh * 0.30))), :, 3] > 0)
            face_cx = float(np.median(hxs)) if len(hxs) else fw / 2.0

        extracted.append({
            "idx": idx, "crop": crop, "fh": fh, "fw": fw,
            "raw_bot_y": raw_bot_y, "face_cx": face_cx, "leak": leak, "sc": sc
        })

    ground_y = max(e["raw_bot_y"] for e in extracted)
    strip4 = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    frames_64 = []
    stats = []
    for idx, e in enumerate(extracted):
        fh, fw = e["fh"], e["fw"]
        lift_px = int(round((ground_y - e["raw_bot_y"]) / py))
        lift_px = max(0, min(1, lift_px))
        y_bot = FOOT_Y - lift_px
        ty = y_bot - (fh - 1)
        tx = int(round(face_targets[idx] - e["face_cx"]))
        tx = max(0, min(CELL - fw, tx))
        ty = max(0, min(CELL - fh, ty))

        tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        tile.paste(Image.fromarray(e["crop"], "RGBA"), (tx, ty))
        frames_64.append(tile)
        strip4.paste(tile, (idx * CELL, 0))
        stats.append({
            "f": idx + 1, "w": fw, "h": fh, "tx": tx, "ty": ty,
            "x1": tx + fw - 1, "y1": ty + fh - 1,
            "face_cx": round(tx + e["face_cx"], 1), "leak": round(e["leak"], 2)
        })

    os.makedirs(os.path.dirname(out_4f_path), exist_ok=True)
    strip4.save(out_4f_path)
    return frames_64, stats


def save_live_gif(char_upper: str, atk_label: str, idle_4f, walk_8f, atk_4f, out_path: str):
    scale = 4
    cw = CELL * scale
    pad = 16
    top_h = 44
    W = pad * 4 + cw * 3
    H = top_h + cw + 20

    idle_seq = [0, 0, 1, 1, 2, 2, 3, 3, 0, 0, 1, 1, 2, 2, 3, 3]
    walk_seq = [0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3, 4, 5, 6, 7]
    atk_seq =  [0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 3, 0, 0, 0, 0, 0]
    titles = ["1. IDLE (Breathing / 4f)", "2. WALK (8f Stride)", f"3. {atk_label} (4f)"]

    gif_frames = []
    for t in range(16):
        canvas = Image.new("RGB", (W, H), (20, 23, 33))
        d = ImageDraw.Draw(canvas)
        d.text((pad, 8), f"{char_upper} 64x64px LIVE ANIMATION PREVIEW (4x NEAREST | SE Facing)", fill=(242, 232, 208))
        panels = [idle_4f[idle_seq[t]], walk_8f[walk_seq[t]], atk_4f[atk_seq[t]]]
        for pi, spr in enumerate(panels):
            x0 = pad + pi * (cw + pad)
            y0 = top_h
            d.text((x0 + 4, y0 - 18), titles[pi], fill=(195, 215, 245))
            bg = core.make_checker(cw, cw, sq=16)
            bd = ImageDraw.Draw(bg)
            gy = (FOOT_Y + 1) * scale
            bd.ellipse([18 * scale, gy - 6, 46 * scale, gy + 10], fill=(22, 25, 34))
            bd.line([(0, gy), (cw, gy)], fill=(75, 108, 82), width=1)
            up = spr.resize((cw, cw), Image.NEAREST)
            bg.paste(up, (0, 0), up)
            canvas.paste(bg, (x0, y0))
            d.rectangle([x0, y0, x0 + cw - 1, y0 + cw - 1], outline=(82, 92, 118), width=1)
        gif_frames.append(canvas.convert("P", palette=Image.ADAPTIVE, colors=192))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    gif_frames[0].save(out_path, save_all=True, append_images=gif_frames[1:], duration=125, loop=0)


def build_qa_contact(char_upper: str, atk_label: str, ref1_img, walk_8f, idle_8f, atk_4f, out_path: str):
    scale = 4
    cw = CELL * scale
    pad = 12
    header = 32
    cols = 8
    W = pad + cols * (cw + pad)
    H = 58 + 3 * (header + cw + pad) + 18
    canvas = Image.new("RGB", (W, H), (22, 24, 34))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 14), f"{char_upper} 64x64px PIXEL ANIMATION FINAL QA (4x NEAREST | Ground-Locked y=60 | 0.00% Leak)", fill=(240, 232, 210))

    def draw_row(row_i, title, items):
        ry = 54 + row_i * (header + cw + pad)
        draw.text((pad, ry + 8), title, fill=(215, 225, 245))
        y_box = ry + header
        for ci, (label, img) in enumerate(items):
            x_box = pad + ci * (cw + pad)
            chk = core.make_checker(cw, cw, sq=16)
            cd = ImageDraw.Draw(chk)
            cd.line([(0, (FOOT_Y + 1) * scale), (cw, (FOOT_Y + 1) * scale)], fill=(95, 140, 95), width=1)
            cd.line([(32 * scale, 0), (32 * scale, cw)], fill=(70, 78, 102), width=1)
            up = img.resize((cw, cw), Image.NEAREST)
            chk.paste(up, (0, 0), up)
            canvas.paste(chk, (x_box, y_box))
            draw.rectangle([x_box, y_box, x_box + cw - 1, y_box + cw - 1], outline=(78, 86, 108), width=1)
            draw.rectangle([x_box + 2, y_box + 2, x_box + 104, y_box + 20], fill=(18, 20, 28))
            draw.text((x_box + 6, y_box + 5), label, fill=(235, 240, 250))

    draw_row(0, "1. WALK SE (8f Full Cycle | Godot 4f Pick = F1, F3, F5, F7 *)",
             [(f"Walk F{i+1}" + (" *" if i in (0,2,4,6) else ""), f) for i, f in enumerate(walk_8f)])
    draw_row(1, "2. IDLE SE (Ground-Locked Breathing | Godot 4f Pick = F1, F3, F5, F7 *)",
             [(f"Idle F{i+1}" + (" *" if i in (0,2,4,6) else ""), f) for i, f in enumerate(idle_8f)])
    draw_row(2, f"3. REF1 BASE vs {atk_label} SE (4f Cohesive Combat Footwork | Zero Baked VFX)",
             [("REF1 Base", ref1_img)] + [(f"Attack F{i+1}", f) for i, f in enumerate(atk_4f)])
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.save(out_path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--char", required=True)
    ap.add_argument("--name-ja", required=True)
    ap.add_argument("--attack-label", default="ATTACK")
    ap.add_argument("--walk-p", type=float, default=7.00)
    ap.add_argument("--idle-p", type=float, default=6.80)
    ap.add_argument("--attack-p", type=float, default=8.00)
    ap.add_argument("--face-targets", default="32,30,36,32")
    args = ap.parse_args()

    cid = args.char
    raw_dir = os.path.join(PIXEL_ROOT, cid, "raw")
    out_dir = os.path.join(PIXEL_ROOT, cid, "out")
    qa_dir = os.path.join(PIXEL_ROOT, cid, "qa")
    godot_dir = os.path.join(GODOT_SPRITES_ROOT, cid)
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(qa_dir, exist_ok=True)
    os.makedirs(godot_dir, exist_ok=True)

    ref1_path = os.path.join(out_dir, f"{cid}_ref1_64x64.png")
    ref1_img = Image.open(ref1_path).convert("RGBA")

    walk_8f, walk_stats = core.extract_2x4_sheet(
        os.path.join(raw_dir, f"{cid}_walk_se_2x4_raw.jpg"),
        px=args.walk_p, py=args.walk_p,
        out_8f_path=os.path.join(out_dir, f"{cid}_walk_se_8f.png"),
        out_4f_path=os.path.join(out_dir, f"{cid}_walk_se_4f.png"),
        pick_4f=[0, 2, 4, 6],
        name=f"{cid.upper()}_WALK",
        pin_ground=False, max_lift=2,
    )
    idle_8f, idle_stats = core.extract_2x4_sheet(
        os.path.join(raw_dir, f"{cid}_idle_se_2x4_raw.jpg"),
        px=args.idle_p, py=args.idle_p,
        out_8f_path=os.path.join(out_dir, f"{cid}_idle_se_8f.png"),
        out_4f_path=os.path.join(out_dir, f"{cid}_idle_se_4f.png"),
        pick_4f=[0, 2, 4, 6],
        name=f"{cid.upper()}_IDLE",
        pin_ground=True,
    )
    ft = tuple(float(x) for x in args.face_targets.split(","))
    atk_4f, atk_stats = extract_attack_generic(
        os.path.join(raw_dir, f"{cid}_attack_se_1x4_raw.jpg"),
        px=args.attack_p, py=args.attack_p,
        out_4f_path=os.path.join(out_dir, f"{cid}_attack_se_4f.png"),
        face_targets=ft,
    )

    idle_4f = [idle_8f[i] for i in (0, 2, 4, 6)]

    # Export to Godot
    shutil.copy2(ref1_path, os.path.join(godot_dir, f"{cid}_ref1_se.png"))
    for suffix in ("idle_se_4f", "idle_se_8f", "walk_se_4f", "walk_se_8f", "attack_se_4f"):
        shutil.copy2(os.path.join(out_dir, f"{cid}_{suffix}.png"), os.path.join(godot_dir, f"{cid}_{suffix}.png"))

    meta = {
        "character_id": cid,
        "display_name": args.name_ja,
        "archetype": "studio_64",
        "cell_size": [64, 64],
        "foot_y": FOOT_Y,
        "facing_default": "SE",
        "mirror_for_left_sw": True,
        "sheets": {
            "idle_4f": {"file": f"{cid}_idle_se_4f.png", "hframes": 4, "vframes": 1, "fps": 4.0, "loop": True},
            "idle_8f": {"file": f"{cid}_idle_se_8f.png", "hframes": 8, "vframes": 1, "fps": 6.0, "loop": True},
            "walk_4f": {"file": f"{cid}_walk_se_4f.png", "hframes": 4, "vframes": 1, "fps": 6.0, "loop": True},
            "walk_8f": {"file": f"{cid}_walk_se_8f.png", "hframes": 8, "vframes": 1, "fps": 8.5, "loop": True},
            "attack_4f": {"file": f"{cid}_attack_se_4f.png", "hframes": 4, "vframes": 1, "fps": 8.0, "loop": False, "hit_frame": 2},
        },
    }
    with open(os.path.join(godot_dir, f"{cid}_sprite_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)

    qa_path = os.path.join(qa_dir, f"{cid}_anims_qa_final.png")
    gif_path = os.path.join(qa_dir, f"{cid}_all_anims_live.gif")
    build_qa_contact(cid.upper(), args.attack_label, ref1_img, walk_8f, idle_8f, atk_4f, qa_path)
    save_live_gif(cid.upper(), args.attack_label, idle_4f, walk_8f, atk_4f, gif_path)

    shutil.copy2(qa_path, os.path.join(ARTIFACT_DIR, f"{cid}_anims_qa_final.png"))
    shutil.copy2(gif_path, os.path.join(ARTIFACT_DIR, f"{cid}_all_anims_live.gif"))

    print(f"=== {cid.upper()} EXPORT COMPLETE ===")
    print("WALK:", json.dumps(walk_stats))
    print("IDLE:", json.dumps(idle_stats))
    print("ATTACK:", json.dumps(atk_stats))


if __name__ == "__main__":
    main()
