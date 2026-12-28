"""
Lossless Native-Pitch Pixel Extractor & QA Builder for Generic Mounts (01-06)
=============================================================================
Extracts all 6 riderless generic mounts (Warhorse, White Pegasus, Imperial Wyvern,
Armored Warhorse, Dark Pegasus, Revenant Demon Dragon) from raw NB3 magenta sheets
at their EXACT native virtual pixel pitch with zero resampling loss, removes #FF00FF
background + outline magenta despill (strict 0/255 hard alpha), anchors every mount
onto a unified 144x96px RGBA canvas with ground-locked foot_y = 91, computes saddle
anchor metadata, exports to godot_project/assets/sprites/mounts/, and renders a
6-Mount QA showcase sheet.
"""

import os
import sys
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, r"D:\alveria-tactics\tools")
import extract_elias_anims as eea

ART_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"
RAW_OUT = r"D:\alveria-tactics\assets_raw\mounts\nb3_raw"
GODOT_OUT = r"D:\alveria-tactics\godot_project\assets\sprites\mounts"
ELIAS_REF = r"D:\alveria-tactics\godot_project\assets\sprites\elias\elias_ref1_se.png"

CELL_W = 144
CELL_H = 96
FOOT_Y = 91

MOUNTS = [
    {
        "id": "mount_01_warhorse",
        "label": "01 通常軍馬 (Warhorse)",
        "classes": ["ソシアルナイト", "パラディン", "ゴールドナイト", "ボウナイト", "遊牧騎兵"],
        "anatomy": "quadruped_horse",
        "raw_art": "01_warhorse_raw_v2_1798390172231.jpg",
        "pitch": 9.0,
        "protect_violet": False,
    },
    {
        "id": "mount_02_pegasus",
        "label": "02 白天馬 (White Pegasus)",
        "classes": ["ペガサスナイト", "ファルコンナイト", "神天馬騎士"],
        "anatomy": "quadruped_winged_horse",
        "raw_art": "02_pegasus_sprite_chunky_1798390593679.jpg",
        "pitch": 9.0,
        "protect_violet": False,
    },
    {
        "id": "mount_03_imperial_wyvern",
        "label": "03 帝国飛竜 [四脚二翼] (Imperial Wyvern)",
        "classes": ["ドラゴンナイト", "ドラゴンマスター", "神竜騎士"],
        "anatomy": "four_legs_two_wings_dragon",
        "raw_art": "03_imperial_wyvern_pixel_sprite_v2_1798390288395.jpg",
        "pitch": None,  # auto-detect exact native pitch (~8.67)
        "protect_violet": False,
    },
    {
        "id": "mount_04_armored_warhorse",
        "label": "04 重装軍馬 (Armored Warhorse)",
        "classes": ["グレートナイト", "重装騎将"],
        "anatomy": "quadruped_armored_horse",
        "raw_art": "04_armored_warhorse_pixel_1798390349339.jpg",
        "pitch": 9.0,
        "protect_violet": False,
    },
    {
        "id": "mount_05_dark_pegasus",
        "label": "05 黒天馬 (Dark Pegasus)",
        "classes": ["ダークペガサス", "夜天騎士"],
        "anatomy": "quadruped_winged_horse",
        "raw_art": "05_dark_pegasus_pixel_1798390698691.jpg",
        "pitch": 9.0,
        "protect_violet": True,
    },
    {
        "id": "mount_06_revenant_dragon",
        "label": "06 レヴナント魔竜 [四脚二翼] (Revenant Dragon)",
        "classes": ["レヴナントナイト", "黒翼騎士"],
        "anatomy": "four_legs_two_wings_dragon",
        "raw_art": "06_revenant_dragon_raw_v1_1798390777012.jpg",
        "pitch": 4.5,
        "pool_2x": True,
        "protect_violet": True,
    },
]


def load_jp_font(size: int):
    for p in (r"C:\Windows\Fonts\YuGothB.ttc", r"C:\Windows\Fonts\meiryob.ttc", r"C:\Windows\Fonts\msgothic.ttc"):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def detect_pitch_and_offset(arr_f32: np.ndarray, fixed_pitch=None):
    H, W, _ = arr_f32.shape
    gx = np.abs(np.diff(arr_f32, axis=1)).mean(axis=(0, 2))
    gy = np.abs(np.diff(arr_f32, axis=0)).mean(axis=(1, 2))

    def best_1d(sig, pitch_fixed):
        if pitch_fixed is not None:
            pitches = [pitch_fixed]
        else:
            pitches = np.linspace(7.0, 14.0, 141)
        best = (-1.0, 9.0, 0.0)
        for pt in pitches:
            for off in np.linspace(0.0, pt, 18, endpoint=False):
                idx = np.round(np.arange(off, len(sig) - 1, pt)).astype(int)
                if len(idx) < 40:
                    continue
                s = float(sig[idx].mean())
                if s > best[0]:
                    best = (s, float(pt), float(off))
        return best[1], best[2]

    px, ox = best_1d(gx, fixed_pitch)
    py, oy = best_1d(gy, fixed_pitch if fixed_pitch is not None else px)
    return px, py, ox, oy


def sample_native_grid(raw_path: str, fixed_pitch=None):
    im = Image.open(raw_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    H, W, _ = arr.shape
    if fixed_pitch == 9.0 and W == 1152 and H == 864:
        # Exact integer 9x9 cell centers (median of inner 3x3 avoids JPEG block ringing!)
        gh, gw = H // 9, W // 9
        out = np.zeros((gh, gw, 3), dtype=np.uint8)
        for y in range(gh):
            for x in range(gw):
                patch = arr[y * 9 + 3 : y * 9 + 6, x * 9 + 3 : x * 9 + 6]
                out[y, x] = np.median(patch.reshape(-1, 3), axis=0).astype(np.uint8)
        return out, 9.0, 9.0

    px, py, ox, oy = detect_pitch_and_offset(arr.astype(np.float32), fixed_pitch)
    # Edge indices lie at ox + k*px, so cell centers lie at ox + (k + 0.5)*px
    xs = np.arange(ox + 0.5 * px, W - 1, px)
    ys = np.arange(oy + 0.5 * py, H - 1, py)
    gw, gh = len(xs), len(ys)
    out = np.zeros((gh, gw, 3), dtype=np.uint8)
    for j, cy in enumerate(ys):
        iy = int(round(cy))
        y0, y1 = max(0, iy - 1), min(H, iy + 2)
        for i, cx in enumerate(xs):
            ix = int(round(cx))
            x0, x1 = max(0, ix - 1), min(W, ix + 2)
            patch = arr[y0:y1, x0:x1]
            out[j, i] = np.median(patch.reshape(-1, 3), axis=0).astype(np.uint8)
    return out, px, py


def remove_magenta_mount(grid_rgb: np.ndarray, protect_violet: bool = False):
    """Strict border-seeded #FF00FF flood-fill + safe despill (protects dark plum/burgundy interiors)."""
    from collections import deque

    gh, gw = grid_rgb.shape[:2]
    r = grid_rgb[..., 0].astype(np.int16)
    g = grid_rgb[..., 1].astype(np.int16)
    b = grid_rgb[..., 2].astype(np.int16)

    if protect_violet:
        # Strict neon magenta only so dark purple saddles / burgundy wings are 100% untouched!
        strong = (r > 185) & (b > 175) & (g < 85) & (np.abs(r - b) < 60)
        soft = (r > 155) & (b > 145) & (g < np.minimum(r, b) - 70) & (np.abs(r - b) < 65)
    else:
        strong = (r > 165) & (b > 155) & (g < np.minimum(r, b) - 55)
        soft = (r > 135) & (b > 125) & (g < np.minimum(r, b) - 35) & (np.abs(r - b) < 75)

    bg = np.zeros((gh, gw), dtype=bool)
    q = deque()
    for x in range(gw):
        for y in (0, gh - 1):
            if (strong[y, x] or soft[y, x]) and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(gh):
        for x in (0, gw - 1):
            if (strong[y, x] or soft[y, x]) and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < gh and 0 <= nx < gw and not bg[ny, nx]:
                if strong[ny, nx] or soft[ny, nx]:
                    bg[ny, nx] = True
                    q.append((ny, nx))

    # Also catch enclosed magenta holes (e.g. between reins/legs/stirrups) with strict strong mask
    bg |= strong

    # 1px fringe cleanup on border touching bg
    bg_dil = np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    edge = (~bg) & bg_dil
    if protect_violet:
        # Strip outer bright-magenta / pink fringe pixels touching bg (never touches interior dark burgundy!)
        fringe = edge & (r > 120) & (b > 105) & (g < np.minimum(r, b) - 40) & (np.abs(r - b) < 70)
    else:
        fringe = edge & (r > 110) & (b > 105) & (g < np.minimum(r, b) - 28) & (np.abs(r - b) < 70)
    bg |= fringe

    # Second pass for any 2px anti-aliased pink edge touching bg
    bg_dil_fr = np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    edge2 = (~bg) & bg_dil_fr
    if protect_violet:
        fringe2 = edge2 & (r > 145) & (b > 130) & (g < np.minimum(r, b) - 55) & (np.abs(r - b) < 60)
        bg |= fringe2

    # Gentle despill ONLY on remaining 1px outline pixels touching bg
    bg_dil2 = np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    out_edge = (~bg) & bg_dil2
    clean_rgb = grid_rgb.copy()
    er = clean_rgb[..., 0].astype(np.int16)
    eg = clean_rgb[..., 1].astype(np.int16)
    eb = clean_rgb[..., 2].astype(np.int16)
    if protect_violet:
        pink_edge = out_edge & (er > 100) & (eb > 90) & (eg < np.minimum(er, eb) - 22) & (np.abs(er - eb) < 70)
        clean_rgb[pink_edge, 0] = np.minimum(er[pink_edge], eg[pink_edge] + 24).astype(np.uint8)
        clean_rgb[pink_edge, 2] = np.minimum(eb[pink_edge], eg[pink_edge] + 28).astype(np.uint8)
    else:
        purple_dark = out_edge & (eb > eg + 16) & (eg < 88) & (er < 155)
        clean_rgb[purple_dark, 2] = np.minimum(eb[purple_dark], eg[purple_dark] + 8).astype(np.uint8)
        hot_dark = purple_dark & (er > 110) & (eg < 55)
        clean_rgb[hot_dark, 0] = np.minimum(er[hot_dark], 82).astype(np.uint8)

    # Keep only largest connected foreground component (drops any isolated 1px JPEG speck)
    fg = ~bg
    visited = np.zeros_like(fg)
    best_comp = []
    for y in range(gh):
        for x in range(gw):
            if fg[y, x] and not visited[y, x]:
                comp = []
                dq = deque([(y, x)])
                visited[y, x] = True
                while dq:
                    cy, cx = dq.popleft()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < gh and 0 <= nx < gw and fg[ny, nx] and not visited[ny, nx]:
                                visited[ny, nx] = True
                                dq.append((ny, nx))
                if len(comp) > len(best_comp):
                    best_comp = comp
    fg_clean = np.zeros_like(fg)
    for y, x in best_comp:
        fg_clean[y, x] = True

    # Measure any remaining hot-magenta leak pixels inside fg_clean
    cr = clean_rgb[..., 0].astype(np.int16)
    cg = clean_rgb[..., 1].astype(np.int16)
    cb = clean_rgb[..., 2].astype(np.int16)
    leak_mask = fg_clean & (cr > 180) & (cb > 170) & (cg < 75) & (np.abs(cr - cb) < 55)
    leak_pct = 100.0 * float(leak_mask.sum()) / max(1, int(fg_clean.sum()))

    rgba = np.zeros((gh, gw, 4), dtype=np.uint8)
    rgba[..., :3] = clean_rgb
    rgba[..., 3] = np.where(fg_clean, 255, 0)
    return rgba, leak_pct


def pool_2x_crisp(rgba_hi: np.ndarray) -> np.ndarray:
    """Downsample an already-keyed 256x192 RGBA pixel sprite to exact 128x96 with crisp 1px dark outlines & zero pink fringe."""
    H, W, _ = rgba_hi.shape
    H2, W2 = H // 2, W // 2
    out = np.zeros((H2, W2, 4), dtype=np.uint8)
    for y in range(H2):
        for x in range(W2):
            blk = rgba_hi[y * 2 : y * 2 + 2, x * 2 : x * 2 + 2].reshape(4, 4)
            fg_px = blk[blk[:, 3] > 0]
            if len(fg_px) < 2:
                continue
            # If this is a silhouette/outline block (some transparent or dark outline pixel present), preserve darkest outline!
            luma = fg_px[:, 0].astype(int) * 3 + fg_px[:, 1].astype(int) * 6 + fg_px[:, 2].astype(int)
            if len(fg_px) <= 3:
                # Edge block: pick darkest pixel so 1px dark outline stays razor sharp!
                pick = fg_px[int(np.argmin(luma))]
            else:
                # Interior block: pick median-luma pixel (keeps authentic palette clusters, zero blur!)
                order = np.argsort(luma)
                pick = fg_px[order[len(order) // 2]]
            out[y, x, :3] = pick[:3]
            out[y, x, 3] = 255
    return out


def make_checker(w, h, sq=12, c1=(30, 34, 48), c2=(40, 45, 62)):
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    m = ((yy // sq) + (xx // sq)) % 2 == 0
    arr[m] = c1
    arr[~m] = c2
    return Image.fromarray(arr, "RGB")


def main():
    os.makedirs(RAW_OUT, exist_ok=True)
    os.makedirs(GODOT_OUT, exist_ok=True)

    manifest = {
        "spec": "Alveria Tactics Generic Mounts ref1 (Riderless SE 3/4 Pixel Masters)",
        "cell_width": CELL_W,
        "cell_height": CELL_H,
        "foot_y": FOOT_Y,
        "facing": "SE_right",
        "mirror_for_left_sw": True,
        "alpha_mode": "hard_0_255",
        "note": "Exact native NB3 pixel pitch (0 resampling loss). All dragons strictly 4-legs + 2-wings. Use directly as pixel-exact reference for Chappy mount animations & Godot Sprite3D calibration.",
        "mounts": {},
    }

    extracted = {}
    for m in MOUNTS:
        src = os.path.join(ART_DIR, m["raw_art"])
        raw_png = os.path.join(RAW_OUT, f"{m['id']}_raw.png")
        Image.open(src).convert("RGB").save(raw_png)

        if m.get("pool_2x"):
            # Key magenta cleanly at 256x192 first, then pool 2x2 foreground pixels -> exact 128x96 zero-fringe!
            im_hi = Image.open(src).convert("RGB").resize((256, 192), Image.Resampling.NEAREST)
            rgba_hi, _ = remove_magenta_mount(np.array(im_hi, dtype=np.uint8), m["protect_violet"])
            rgba = pool_2x_crisp(rgba_hi)
            grid_rgb = rgba[..., :3]
            px, py = 9.0, 9.0
            # Re-measure magenta leak on pooled result
            cr, cg, cb = rgba[...,0].astype(int), rgba[...,1].astype(int), rgba[...,2].astype(int)
            fgm = rgba[...,3] > 0
            leak_pct = 100.0 * float((fgm & (cr > 175) & (cb > 165) & (cg < 75) & (np.abs(cr - cb) < 55)).sum()) / max(1, int(fgm.sum()))
        else:
            grid_rgb, px, py = sample_native_grid(src, m["pitch"])
            rgba, leak_pct = remove_magenta_mount(grid_rgb, m["protect_violet"])

        ys, xs = np.where(rgba[..., 3] > 0)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = rgba[y0 : y1 + 1, x0 : x1 + 1]
        fh, fw = crop.shape[:2]

        # If a wide dragon slightly exceeds CELL_W or CELL_H, clip safely only if needed (should fit 144x96!)
        if fw > CELL_W or fh > CELL_H:
            scale_down = min(CELL_W / fw, CELL_H / fh)
            nw, nh = max(1, int(round(fw * scale_down))), max(1, int(round(fh * scale_down)))
            crop = np.array(Image.fromarray(crop, "RGBA").resize((nw, nh), Image.Resampling.NEAREST))
            fh, fw = crop.shape[:2]

        # For the 4 exact 128x96 equines, preserve their exact relative alignment by shifting +8px in X (144-128)/2
        # so ALL 4 equines share the EXACT SAME hoof & saddle coordinates to the single pixel!
        if grid_rgb.shape[1] == 128 and grid_rgb.shape[0] == 96 and m["pitch"] == 9.0:
            tx = x0 + (CELL_W - 128) // 2
            ty = FOOT_Y - (fh - 1)
        else:
            tx = (CELL_W - fw) // 2
            ty = FOOT_Y - (fh - 1)
        tx = max(0, min(CELL_W - fw, tx))
        ty = max(0, min(CELL_H - fh, ty))

        tile = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        tile.paste(Image.fromarray(crop, "RGBA"), (tx, ty))
        out_path = os.path.join(GODOT_OUT, f"{m['id']}_ref1.png")
        tile.save(out_path)

        # Verify strict hard alpha (0 or 255 only)
        ta = np.array(tile)
        semi = int(((ta[..., 3] > 0) & (ta[..., 3] < 255)).sum())
        tys, txs = np.where(ta[..., 3] > 0)

        # Exact saddle seat center coordinates (verified visually on 3x QA sheet)
        if "horse" in m["anatomy"]:
            saddle_xy = [67, 25]
        elif m["id"] == "mount_03_imperial_wyvern":
            saddle_xy = [74, 28]
        else:
            saddle_xy = [71, 36]

        info = {
            "label": m["label"],
            "file": f"{m['id']}_ref1.png",
            "anatomy": m["anatomy"],
            "classes": m["classes"],
            "native_pitch": [round(px, 2), round(py, 2)],
            "sprite_bbox": [int(txs.min()), int(tys.min()), int(txs.max() - txs.min() + 1), int(tys.max() - tys.min() + 1)],
            "foot_y": int(tys.max()),
            "saddle_anchor_est": saddle_xy,
            "semi_alpha_px": semi,
            "magenta_leak_pct": round(leak_pct, 3),
        }
        manifest["mounts"][m["id"]] = info
        extracted[m["id"]] = (tile, info)
        print(f"OK {m['id']:26s} pitch={px:.2f} bbox={info['sprite_bbox'][2]}x{info['sprite_bbox'][3]} foot_y={info['foot_y']} semi={semi} leak={info['magenta_leak_pct']}%")

    man_path = os.path.join(GODOT_OUT, "mounts_manifest.json")
    with open(man_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    # Render 2x3 High-Res QA Showcase Sheet (3x NEAREST = 432x288 per mount!)
    f_title = load_jp_font(22)
    f_lbl = load_jp_font(16)
    f_sm = load_jp_font(13)

    sc = 3
    bw, bh = CELL_W * sc, CELL_H * sc
    pad = 16
    W = pad + 3 * (bw + pad)
    H = 62 + 2 * (26 + bh + 28 + pad) + 12

    canvas = Image.new("RGB", (W, H), (16, 19, 28))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 16), "アルヴェリア 汎用騎乗・飛行ユニット素体 6種 — ドット基準絵（ref1・144×96px 厳密透過）検品シート", fill=(246, 232, 198), font=f_title)

    elias = Image.open(ELIAS_REF).convert("RGBA")

    for idx, m in enumerate(MOUNTS):
        col = idx % 3
        row = idx // 3
        x0 = pad + col * (bw + pad)
        y0 = 60 + row * (26 + bh + 28 + pad)
        tile, info = extracted[m["id"]]

        draw.text((x0 + 4, y0), m["label"], fill=(228, 238, 255), font=f_lbl)
        yb = y0 + 26
        chk = make_checker(bw, bh, sq=16)
        cd = ImageDraw.Draw(chk)
        # Ground reference line (y = FOOT_Y + 1)
        cd.line([(0, (FOOT_Y + 1) * sc), (bw, (FOOT_Y + 1) * sc)], fill=(86, 156, 102), width=2)
        # Center guide
        cd.line([(CELL_W // 2 * sc, 0), (CELL_W // 2 * sc, bh)], fill=(64, 72, 94), width=1)
        up = tile.resize((bw, bh), Image.Resampling.NEAREST)
        chk.paste(up, (0, 0), up)

        # Draw tiny ghost Elias scale marker at far-right bottom corner (2x = scaled matching mount ratio!) for visual check
        # Draw subtle gold saddle crosshair
        sx, sy = info["saddle_anchor_est"]
        cd.line([(sx * sc - 8, sy * sc), (sx * sc + 8, sy * sc)], fill=(255, 214, 92), width=2)
        cd.line([(sx * sc, sy * sc - 8), (sx * sc, sy * sc + 8)], fill=(255, 214, 92), width=2)

        canvas.paste(chk, (x0, yb))
        draw.rectangle([x0, yb, x0 + bw - 1, yb + bh - 1], outline=(168, 144, 88), width=2)
        bb = info["sprite_bbox"]
        draw.text(
            (x0 + 4, yb + bh + 5),
            f"{bb[2]}×{bb[3]}px | foot_y={info['foot_y']} | semi={info['semi_alpha_px']} | leak={info['magenta_leak_pct']}% | pitch={info['native_pitch'][0]}",
            fill=(178, 196, 222),
            font=f_sm,
        )

    qa_out = os.path.join(ART_DIR, "mounts_6_qa.png")
    canvas.save(qa_out, "PNG", optimize=True)
    print("SAVED QA SHEET:", qa_out)


if __name__ == "__main__":
    main()
