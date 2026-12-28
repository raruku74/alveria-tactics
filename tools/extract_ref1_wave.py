"""
Reusable Lossless 64x64 Virtual-Grid Extractor for Named Hero ref1 Waves (#007+)
================================================================================
Extracts exact integer 64x64 RGBA sprites (16x16 center-median sampling when raw is
1024x1024 pitch=16, fallback to auto-pitch otherwise), removes #FF00FF with optional
violet protection (for dark-purple/plum outfits like Milka & Viola), centers head X,
grounds strictly at foot_y = 60 (matching Elias & Starting 6!), exports to both:
  - assets_raw/pixel_chars/<id>/raw/<id>_ref1_SE.png
  - assets_raw/pixel_chars/<id>/out/<id>_ref1_64x64.png
  - godot_project/assets/sprites/<id>/<id>_ref1_se.png
and builds a portrait-paired 4x NEAREST QA Showcase Sheet + Chappy Handoff ZIP!
"""

import os
import sys
import json
import zipfile
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"
PIXEL_ROOT = r"D:\alveria-tactics\assets_raw\pixel_chars"
PORTRAIT_ROOT = r"D:\alveria-tactics\godot_project\assets\portraits"
GODOT_SPRITES = r"D:\alveria-tactics\godot_project\assets\sprites"

CELL = 64
FOOT_Y = 60


def load_jp_font(size: int):
    for p in (r"C:\Windows\Fonts\YuGothB.ttc", r"C:\Windows\Fonts\meiryob.ttc", r"C:\Windows\Fonts\msgothic.ttc"):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def sample_64x64(raw_path: str) -> tuple[np.ndarray, float]:
    im = Image.open(raw_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    H, W, _ = arr.shape
    if W == 1024 and H == 1024:
        # Check if exact pitch=16.0
        gx = np.abs(np.diff(arr.astype(np.float32), axis=1)).mean(axis=(0, 2))
        s16 = float(gx[15::16].mean())
        s8 = float(gx[7::16].mean())
        if s16 > s8 * 1.4:
            out = np.zeros((64, 64, 3), dtype=np.uint8)
            for y in range(64):
                for x in range(64):
                    patch = arr[y * 16 + 5 : y * 16 + 11, x * 16 + 5 : x * 16 + 11]
                    out[y, x] = np.median(patch.reshape(-1, 3), axis=0).astype(np.uint8)
            return out, 16.0
    # Generic virtual grid fallback
    sys.path.insert(0, r"D:\alveria-tactics\.agents\skills\nb3-pixel-character-craft\tools")
    import extract_nb3_strip as nb3
    grid_rgb, _, _ = nb3.sample_virtual_grid(raw_path, 64, 64)
    return grid_rgb, W / 64.0


def remove_magenta_64(grid_rgb: np.ndarray, protect_violet: bool = False):
    gh, gw = grid_rgb.shape[:2]
    r = grid_rgb[..., 0].astype(np.int16)
    g = grid_rgb[..., 1].astype(np.int16)
    b = grid_rgb[..., 2].astype(np.int16)

    if protect_violet:
        strong = (r > 185) & (b > 175) & (g < 85) & (np.abs(r - b) < 60)
        soft = (r > 155) & (b > 145) & (g < np.minimum(r, b) - 70) & (np.abs(r - b) < 65)
    else:
        strong = (r > 160) & (b > 150) & (g < np.minimum(r, b) - 50)
        soft = (r > 130) & (b > 120) & (g < np.minimum(r, b) - 30) & (np.abs(r - b) < 78)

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
    bg |= strong

    # 1px fringe cleanup
    bg_dil = np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    edge = (~bg) & bg_dil
    if protect_violet:
        fringe = edge & (r > 135) & (b > 125) & (g < np.minimum(r, b) - 50) & (np.abs(r - b) < 65)
    else:
        fringe = edge & (r > 105) & (b > 100) & (g < np.minimum(r, b) - 25) & (np.abs(r - b) < 75)
    bg |= fringe

    # Gentle despill on 1px outer outline
    bg_dil2 = np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    out_edge = (~bg) & bg_dil2
    clean_rgb = grid_rgb.copy()
    er, eg, eb = clean_rgb[..., 0].astype(np.int16), clean_rgb[..., 1].astype(np.int16), clean_rgb[..., 2].astype(np.int16)
    if protect_violet:
        pink_edge = out_edge & (er > 115) & (eb > 105) & (eg < np.minimum(er, eb) - 32) & (np.abs(er - eb) < 65)
        clean_rgb[pink_edge, 0] = np.minimum(er[pink_edge], eg[pink_edge] + 24).astype(np.uint8)
        clean_rgb[pink_edge, 2] = np.minimum(eb[pink_edge], eg[pink_edge] + 28).astype(np.uint8)
    else:
        purple_dark = out_edge & (eb > eg + 14) & (eg < 90) & (er < 155)
        clean_rgb[purple_dark, 2] = np.minimum(eb[purple_dark], eg[purple_dark] + 8).astype(np.uint8)
        hot_dark = purple_dark & (er > 110) & (eg < 55)
        clean_rgb[hot_dark, 0] = np.minimum(er[hot_dark], 82).astype(np.uint8)

    # Keep largest connected component (8-connected)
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

    cr, cg, cb = clean_rgb[..., 0].astype(np.int16), clean_rgb[..., 1].astype(np.int16), clean_rgb[..., 2].astype(np.int16)
    leak_mask = fg_clean & (cr > 175) & (cb > 165) & (cg < 75) & (np.abs(cr - cb) < 55)
    leak_pct = 100.0 * float(leak_mask.sum()) / max(1, int(fg_clean.sum()))

    rgba = np.zeros((gh, gw, 4), dtype=np.uint8)
    rgba[..., :3] = clean_rgb
    rgba[..., 3] = np.where(fg_clean, 255, 0)
    return rgba, leak_pct


def extract_char(cid: str, raw_art_file: str, protect_violet: bool = False) -> tuple[Image.Image, dict]:
    src = os.path.join(ART_DIR, raw_art_file)
    raw_dir = os.path.join(PIXEL_ROOT, cid, "raw")
    out_dir = os.path.join(PIXEL_ROOT, cid, "out")
    gd_dir = os.path.join(GODOT_SPRITES, cid)
    for d in (raw_dir, out_dir, gd_dir):
        os.makedirs(d, exist_ok=True)

    raw_png = os.path.join(raw_dir, f"{cid}_ref1_SE.png")
    Image.open(src).convert("RGB").save(raw_png)

    grid_rgb, pitch = sample_64x64(raw_png)
    rgba, leak_pct = remove_magenta_64(grid_rgb, protect_violet)

    ys, xs = np.where(rgba[..., 3] > 0)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    crop = rgba[y0 : y1 + 1, x0 : x1 + 1]
    fh, fw = crop.shape[:2]

    # Center on head X (top 30%) and anchor feet strictly at FOOT_Y = 60
    h_y1 = max(6, int(round(fh * 0.30)))
    _, h_xs = np.where(crop[:h_y1, :, 3] > 0)
    head_cx = float(np.median(h_xs)) if len(h_xs) else fw / 2.0
    tx = max(0, min(CELL - fw, int(round(32.0 - head_cx))))
    ty = max(0, min(CELL - fh, FOOT_Y - (fh - 1)))

    tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    tile.paste(Image.fromarray(crop, "RGBA"), (tx, ty))

    out_64 = os.path.join(out_dir, f"{cid}_ref1_64x64.png")
    gd_64 = os.path.join(gd_dir, f"{cid}_ref1_se.png")
    tile.save(out_64)
    tile.save(gd_64)

    ta = np.array(tile)
    semi = int(((ta[..., 3] > 0) & (ta[..., 3] < 255)).sum())
    tys, txs = np.where(ta[..., 3] > 0)
    return tile, {
        "id": cid,
        "w": int(txs.max() - txs.min() + 1),
        "h": int(tys.max() - tys.min() + 1),
        "foot_y": int(tys.max()),
        "semi": semi,
        "leak_pct": round(leak_pct, 3),
        "pitch": round(pitch, 2),
    }


def make_checker(w, h, sq=16, c1=(32, 36, 50), c2=(42, 47, 64)):
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    m = ((yy // sq) + (xx // sq)) % 2 == 0
    arr[m] = c1
    arr[~m] = c2
    return Image.fromarray(arr, "RGB")


def build_wave(wave_name: str, title: str, entries: list[dict], include_elias_ref: bool = True):
    sprites = {}
    stats = {}
    for e in entries:
        tile, st = extract_char(e["id"], e["raw"], e.get("protect_violet", False))
        sprites[e["id"]] = tile
        stats[e["id"]] = st
        print(f"OK {e['id']:14s} {st['w']}x{st['h']}px foot_y={st['foot_y']} semi={st['semi']} leak={st['leak_pct']}% pitch={st['pitch']}")

    cards = list(entries)
    if include_elias_ref:
        elias_im = Image.open(os.path.join(GODOT_SPRITES, "elias", "elias_ref1_se.png")).convert("RGBA")
        ea = np.array(elias_im)
        eys, exs = np.where(ea[..., 3] > 0)
        sprites["elias"] = elias_im
        stats["elias"] = {"w": int(exs.max() - exs.min() + 1), "h": int(eys.max() - eys.min() + 1), "foot_y": int(eys.max()), "semi": 0, "leak_pct": 0.0, "pitch": 16.0}
        cards = [{"id": "elias", "label": "基準：01 エリアス (剣)", "portrait": "elias/elias_00_default.png"}] + cards

    f_title = load_jp_font(22)
    f_lbl = load_jp_font(15)
    f_sm = load_jp_font(12)

    sc = 4  # 256x256
    bw = CELL * sc
    pad = 14
    port_h = 160
    cols = min(5, len(cards))
    rows = (len(cards) + cols - 1) // cols
    W = pad + cols * (bw + pad)
    row_h = 26 + port_h + 8 + bw + 24 + pad
    H = 60 + rows * row_h + 10

    canvas = Image.new("RGB", (W, H), (16, 19, 28))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 16), title, fill=(246, 232, 198), font=f_title)

    for idx, c in enumerate(cards):
        col = idx % cols
        row = idx // cols
        x0 = pad + col * (bw + pad)
        y0 = 58 + row * row_h
        cid = c["id"]
        st = stats[cid]

        is_ref = cid == "elias"
        draw.text((x0 + 4, y0), c["label"], fill=(246, 218, 140) if is_ref else (228, 238, 255), font=f_lbl)
        yp = y0 + 24
        p_bg = Image.new("RGBA", (bw, port_h), (24, 30, 46, 255))
        pim = Image.open(os.path.join(PORTRAIT_ROOT, c["portrait"])).convert("RGBA")
        pcrop = pim.crop((40, 8, pim.width - 40, int(pim.height * 0.56)))
        pw_fit = int(round(pcrop.width * (port_h / pcrop.height)))
        pthumb = pcrop.resize((pw_fit, port_h), Image.Resampling.LANCZOS)
        p_bg.alpha_composite(pthumb, ((bw - pw_fit) // 2, 0))
        canvas.paste(p_bg.convert("RGB"), (x0, yp))
        draw.rectangle([x0, yp, x0 + bw - 1, yp + port_h - 1], outline=(168, 144, 88), width=2 if is_ref else 1)

        ys_box = yp + port_h + 8
        chk = make_checker(bw, bw, sq=16)
        cd = ImageDraw.Draw(chk)
        cd.line([(0, (FOOT_Y + 1) * sc), (bw, (FOOT_Y + 1) * sc)], fill=(86, 156, 102), width=2)
        cd.line([(32 * sc, 0), (32 * sc, bw)], fill=(64, 72, 94), width=1)
        up = sprites[cid].resize((bw, bw), Image.Resampling.NEAREST)
        chk.paste(up, (0, 0), up)
        canvas.paste(chk, (x0, ys_box))
        draw.rectangle([x0, ys_box, x0 + bw - 1, ys_box + bw - 1], outline=(168, 144, 88) if is_ref else (86, 98, 126), width=2 if is_ref else 1)
        draw.text((x0 + 4, ys_box + bw + 4), f"{st['w']}×{st['h']}px | y={st['foot_y']} | semi={st['semi']} | leak={st['leak_pct']}%", fill=(176, 194, 220), font=f_sm)

    qa_out = os.path.join(ART_DIR, f"{wave_name}_qa.png")
    canvas.save(qa_out, "PNG", optimize=True)
    print("SAVED QA:", qa_out)

    # Also build Chappy handoff ZIP for this wave (only the newly generated chars)
    zip_out = os.path.join(PIXEL_ROOT, f"Alveria_Ref1_{wave_name}.zip")
    with zipfile.ZipFile(zip_out, "w", zipfile.ZIP_DEFLATED) as z:
        for e in entries:
            cid = e["id"]
            z.write(os.path.join(GODOT_SPRITES, cid, f"{cid}_ref1_se.png"), f"{cid}_ref1_64x64.png")
        z.writestr("wave_meta.json", json.dumps({"wave": wave_name, "cell": [64, 64], "foot_y": FOOT_Y, "facing": "SE_right", "characters": {e["id"]: stats[e["id"]] for e in entries}}, ensure_ascii=False, indent=2))
    print("SAVED ZIP:", zip_out)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python extract_ref1_wave.py <config.json>")
        sys.exit(1)
    cfg = json.load(open(sys.argv[1], encoding="utf-8"))
    build_wave(cfg["wave_name"], cfg["title"], cfg["entries"])
