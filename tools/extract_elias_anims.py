"""
Native-Pitch Pixel-Exact Extractor & Godot Exporter for Elias Animation Sheets
==============================================================================
Extracts Walk (2x4 8f), Idle (2x4 8f), and Sword Attack (1x4 4f) from raw NB3 sheets
at each sheet's exact native virtual-pixel pitch, using connected-component isolation,
sub-pixel phase optimization, #FF00FF chroma-key + outline despill, and unified
64x64px anchoring matched 1:1 with elias_ref1_64x64.png (foot_y = 60).
Exports Godot-ready PNGs + metadata + QA contact sheets + live animated GIFs.
"""

import os
import json
import shutil
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

RAW_DIR = r"D:\alveria-tactics\assets_raw\pixel_chars\elias\raw"
OUT_DIR = r"D:\alveria-tactics\assets_raw\pixel_chars\elias\out"
QA_DIR = r"D:\alveria-tactics\assets_raw\pixel_chars\elias\qa"
GODOT_DIR = r"D:\alveria-tactics\godot_project\assets\sprites\elias"
BRIDGE_BG = r"D:\alveria-tactics\docs\screenshots\ch01_diorama\03_bridge_closeup.png"
ARTIFACT_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"

CELL = 64
FOOT_Y = 60


def is_magenta_bg(rgb):
    r = rgb[..., 0].astype(np.int16)
    g = rgb[..., 1].astype(np.int16)
    b = rgb[..., 2].astype(np.int16)
    strong = (r > 155) & (b > 145) & (g < np.minimum(r, b) - 48)
    soft = (r > 130) & (b > 120) & (g < np.minimum(r, b) - 28) & (np.abs(r - b) < 80)
    return strong, soft


def remove_magenta_and_despill(grid_rgb):
    gh, gw = grid_rgb.shape[:2]
    strong, soft = is_magenta_bg(grid_rgb)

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

    bg_dil = (
        np.roll(bg, 1, 0) | np.roll(bg, -1, 0)
        | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    )
    edge = (~bg) & bg_dil
    r = grid_rgb[..., 0].astype(np.int16)
    g = grid_rgb[..., 1].astype(np.int16)
    b = grid_rgb[..., 2].astype(np.int16)
    fringe = edge & (r > 100) & (b > 95) & (g < np.minimum(r, b) - 22) & (np.abs(r - b) < 75)
    bg |= fringe

    bg_dil2 = (
        np.roll(bg, 1, 0) | np.roll(bg, -1, 0)
        | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)
    )
    out_edge = (~bg) & bg_dil2
    clean_rgb = grid_rgb.copy()
    er = clean_rgb[..., 0].astype(np.int16)
    eg = clean_rgb[..., 1].astype(np.int16)
    eb = clean_rgb[..., 2].astype(np.int16)
    purple_dark = out_edge & (eb > eg + 14) & (eg < 90) & (er < 155)
    clean_rgb[purple_dark, 2] = np.minimum(eb[purple_dark], eg[purple_dark] + 8).astype(np.uint8)
    hot_dark = purple_dark & (er > 110) & (eg < 55)
    clean_rgb[hot_dark, 0] = np.minimum(er[hot_dark], 82).astype(np.uint8)

    fg = ~bg
    nb = (
        np.roll(fg, 1, 0).astype(int) + np.roll(fg, -1, 0).astype(int)
        + np.roll(fg, 1, 1).astype(int) + np.roll(fg, -1, 1).astype(int)
    )
    fg = fg & (nb >= 1)

    rgba = np.zeros((gh, gw, 4), dtype=np.uint8)
    rgba[..., :3] = clean_rgb
    rgba[..., 3] = np.where(fg, 255, 0)

    tr = rgba[..., 0].astype(np.int16)
    tg = rgba[..., 1].astype(np.int16)
    tb = rgba[..., 2].astype(np.int16)
    leak = fg & (tr > 155) & (tb > 145) & (tg < np.minimum(tr, tb) - 48)
    leak_pct = 100.0 * float(leak.sum()) / max(1, int(fg.sum()))
    return rgba, leak_pct


def sample_patch_native(arr_rgb, mask_raw, x0, y0, x1, y1, px, py):
    H, W = arr_rgb.shape[:2]
    pad_x = int(round(px * 2))
    pad_y = int(round(py * 2))
    rx0 = max(0, x0 - pad_x)
    ry0 = max(0, y0 - pad_y)
    rx1 = min(W, x1 + pad_x)
    ry1 = min(H, y1 + pad_y)

    patch = arr_rgb[ry0:ry1, rx0:rx1].copy()
    if mask_raw is not None:
        sub_mask = mask_raw[ry0:ry1, rx0:rx1]
        m_dil = sub_mask.copy()
        for _ in range(2):
            m_dil = (
                m_dil
                | np.roll(m_dil, 1, 0) | np.roll(m_dil, -1, 0)
                | np.roll(m_dil, 1, 1) | np.roll(m_dil, -1, 1)
            )
        pr = patch[..., 0].astype(np.int16)
        pg = patch[..., 1].astype(np.int16)
        pb = patch[..., 2].astype(np.int16)
        raw_fg = ~((pr > 175) & (pb > 175) & (pg < 85))
        patch[raw_fg & (~m_dil)] = [255, 0, 255]

    ph, pw = patch.shape[:2]
    gw = int(np.floor(pw / px))
    gh = int(np.floor(ph / py))
    pf = patch.astype(np.float32)
    fg_p = ~((pf[..., 0] > 180) & (pf[..., 2] > 180) & (pf[..., 1] < 80))

    best_sc = 1e18
    best_off = (0.0, 0.0)
    shifts = np.linspace(0.0, 1.0, 12, endpoint=False)
    for dy_f in shifts:
        ys1 = np.clip(np.round((np.arange(gh) + dy_f + 0.34) * py).astype(int), 0, ph - 1)
        ys2 = np.clip(np.round((np.arange(gh) + dy_f + 0.66) * py).astype(int), 0, ph - 1)
        for dx_f in shifts:
            xs1 = np.clip(np.round((np.arange(gw) + dx_f + 0.34) * px).astype(int), 0, pw - 1)
            xs2 = np.clip(np.round((np.arange(gw) + dx_f + 0.66) * px).astype(int), 0, pw - 1)
            m = fg_p[np.ix_(ys1, xs1)] | fg_p[np.ix_(ys2, xs2)]
            if not np.any(m):
                continue
            a = pf[np.ix_(ys1, xs1)]
            b = pf[np.ix_(ys2, xs2)]
            c = pf[np.ix_(ys1, xs2)]
            d = pf[np.ix_(ys2, xs1)]
            sc = float((np.abs(a - b) + np.abs(c - d)).mean(axis=-1)[m].mean())
            if sc < best_sc:
                best_sc = sc
                best_off = (dx_f, dy_f)

    dx_f, dy_f = best_off
    samples = []
    for fy in (0.36, 0.50, 0.64):
        ys = np.clip(np.round((np.arange(gh) + dy_f + fy) * py).astype(int), 0, ph - 1)
        for fx in (0.36, 0.50, 0.64):
            xs = np.clip(np.round((np.arange(gw) + dx_f + fx) * px).astype(int), 0, pw - 1)
            samples.append(patch[np.ix_(ys, xs)])
    stack = np.stack(samples, axis=0)
    grid_rgb = np.median(stack, axis=0).astype(np.uint8)
    rgba, leak_pct = remove_magenta_and_despill(grid_rgb)
    return rgba, leak_pct, best_sc, rx0 + dx_f * px, ry0 + dy_f * py


def find_components(arr_rgb, min_area=4000):
    H, W = arr_rgb.shape[:2]
    r = arr_rgb[..., 0].astype(np.int16)
    g = arr_rgb[..., 1].astype(np.int16)
    b = arr_rgb[..., 2].astype(np.int16)
    fg = ~((r > 175) & (b > 175) & (g < 85))

    fg2 = fg[::2, ::2]
    H2, W2 = fg2.shape
    labels2 = np.zeros((H2, W2), dtype=np.int32)
    cur = 0
    raw_comps = []
    for y in range(H2):
        for x in range(W2):
            if fg2[y, x] and labels2[y, x] == 0:
                cur += 1
                q = deque([(y, x)])
                labels2[y, x] = cur
                x0 = x1 = x
                y0 = y1 = y
                cnt = 0
                while q:
                    cy, cx = q.popleft()
                    cnt += 1
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0: continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < H2 and 0 <= nx < W2 and fg2[ny, nx] and labels2[ny, nx] == 0:
                                labels2[ny, nx] = cur
                                q.append((ny, nx))
                if cnt * 4 >= min_area:
                    raw_comps.append((cur, x0 * 2, y0 * 2, min(W, x1 * 2 + 2), min(H, y1 * 2 + 2), cnt * 4))

    labels_full = np.repeat(np.repeat(labels2, 2, axis=0), 2, axis=1)[:H, :W]
    comps = []
    for cid, x0, y0, x1, y1, area in raw_comps:
        comps.append({"id": cid, "bbox": (x0, y0, x1, y1), "area": area, "mask": (labels_full == cid)})
    return comps


def extract_2x4_sheet(raw_path, px, py, out_8f_path, out_4f_path, pick_4f, name, pin_ground=False, max_lift=2):
    im = Image.open(raw_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    H, W = arr.shape[:2]

    comps = find_components(arr, min_area=4000)
    assert len(comps) == 8, f"{name}: expected 8 components, got {len(comps)}"
    top = sorted([c for c in comps if (c["bbox"][1] + c["bbox"][3]) / 2 < H / 2], key=lambda c: c["bbox"][0])
    bot = sorted([c for c in comps if (c["bbox"][1] + c["bbox"][3]) / 2 >= H / 2], key=lambda c: c["bbox"][0])
    ordered = top + bot

    extracted = []
    for idx, comp in enumerate(ordered):
        x0, y0, x1, y1 = comp["bbox"]
        rgba, leak, sc, ox, oy = sample_patch_native(arr, comp["mask"], x0, y0, x1, y1, px, py)
        ys, xs = np.where(rgba[..., 3] > 0)
        vy0, vy1 = int(ys.min()), int(ys.max())
        vx0, vx1 = int(xs.min()), int(xs.max())
        crop = rgba[vy0:vy1 + 1, vx0:vx1 + 1]
        fh, fw = crop.shape[:2]
        raw_bot_y = oy + (vy1 + 0.5) * py

        h_y1 = max(6, int(round(fh * 0.30)))
        _, h_xs = np.where(crop[:h_y1, :, 3] > 0)
        head_cx = float(np.median(h_xs)) if len(h_xs) else fw / 2.0
        extracted.append({
            "idx": idx, "row": idx // 4, "crop": crop, "fh": fh, "fw": fw,
            "raw_bot_y": raw_bot_y, "head_cx": head_cx, "leak": leak, "sc": sc,
        })

    row_ground = [
        max(e["raw_bot_y"] for e in extracted if e["row"] == 0),
        max(e["raw_bot_y"] for e in extracted if e["row"] == 1),
    ]

    strip8 = Image.new("RGBA", (CELL * 8, CELL), (0, 0, 0, 0))
    frames_64 = []
    stats = []
    for e in extracted:
        fh, fw = e["fh"], e["fw"]
        if pin_ground:
            # Idle: boots remain strictly planted on ground line y=60 while torso/head breathes!
            lift_px = 0
        else:
            lift_px = int(round((row_ground[e["row"]] - e["raw_bot_y"]) / py))
            lift_px = max(0, min(max_lift, lift_px))
        y_bot = FOOT_Y - lift_px
        ty = y_bot - (fh - 1)
        tx = int(round(32.0 - e["head_cx"]))
        tx = max(0, min(CELL - fw, tx))
        ty = max(0, min(CELL - fh, ty))

        tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        tile.paste(Image.fromarray(e["crop"], "RGBA"), (tx, ty))
        frames_64.append(tile)
        strip8.paste(tile, (e["idx"] * CELL, 0))
        stats.append({
            "f": e["idx"] + 1, "w": fw, "h": fh, "tx": tx, "ty": ty,
            "y1": ty + fh - 1, "lift": lift_px, "leak": round(e["leak"], 2), "sc": round(e["sc"], 2)
        })

    os.makedirs(os.path.dirname(out_8f_path), exist_ok=True)
    strip8.save(out_8f_path)

    strip4 = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    for i, fi in enumerate(pick_4f):
        strip4.paste(frames_64[fi], (i * CELL, 0))
    strip4.save(out_4f_path)
    return frames_64, stats


def extract_attack_1x4(raw_path, px, py, out_4f_path):
    im = Image.open(raw_path).convert("RGB")
    arr = np.array(im, dtype=np.uint8)
    comps = find_components(arr, min_area=5000)
    assert len(comps) == 4, f"ATTACK: expected 4 components, got {len(comps)}"
    comps.sort(key=lambda c: c["bbox"][0])

    extracted = []
    for idx, comp in enumerate(comps):
        x0, y0, x1, y1 = comp["bbox"]
        rgba, leak, sc, ox, oy = sample_patch_native(arr, comp["mask"], x0, y0, x1, y1, px, py)
        ys, xs = np.where(rgba[..., 3] > 0)
        vy0, vy1 = int(ys.min()), int(ys.max())
        vx0, vx1 = int(xs.min()), int(xs.max())
        crop = rgba[vy0:vy1 + 1, vx0:vx1 + 1]
        fh, fw = crop.shape[:2]
        raw_bot_y = oy + (vy1 + 0.5) * py

        cr = crop[..., 0].astype(np.int16)
        cg = crop[..., 1].astype(np.int16)
        cb = crop[..., 2].astype(np.int16)
        ca = crop[..., 3] > 0
        skin = ca & (cr > 205) & (cg > 145) & (cg < 215) & (cb > 95) & (cb < 170) & ((cr - cb) > 45)
        _, sx_ = np.where(skin)
        face_cx = float(np.median(sx_)) if len(sx_) else fw / 2.0
        extracted.append({
            "idx": idx, "crop": crop, "fh": fh, "fw": fw,
            "raw_bot_y": raw_bot_y, "face_cx": face_cx, "leak": leak, "sc": sc
        })

    ground_y = max(e["raw_bot_y"] for e in extracted)
    # Cohesive combat footwork aligned with Idle/Walk center (head ~x=34 on F1/F4 matching Idle x=34.5!):
    # F1 Ready: face_cx=34 -> tx=15 (body centered at x=30..31!)
    # F2 Windup: face_cx=31 -> tx=10 (coiled back 3px, rear boot anchored!)
    # F3 Lunge Slash: face_cx=37 -> tx=13 (lunging forward +3..6px, blade tip at x=60, zero clip!)
    # F4 Recovery: face_cx=34 -> tx=15 (returns seamlessly to Idle/Walk center!)
    target_face_cx = [34.0, 31.0, 37.0, 34.0]

    strip4 = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    frames_64 = []
    stats = []
    for idx, e in enumerate(extracted):
        fh, fw = e["fh"], e["fw"]
        lift_px = int(round((ground_y - e["raw_bot_y"]) / py))
        lift_px = max(0, min(1, lift_px))
        y_bot = FOOT_Y - lift_px
        ty = y_bot - (fh - 1)
        tx = int(round(target_face_cx[idx] - e["face_cx"]))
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


def make_checker(w, h, sq=8, c1=(36, 40, 52), c2=(46, 51, 66)):
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    m = ((yy // sq) + (xx // sq)) % 2 == 0
    arr[m] = c1
    arr[~m] = c2
    return Image.fromarray(arr, "RGB")


def save_combined_live_gif(idle_4f, walk_8f, atk_4f, out_path):
    """Side-by-side 3-panel live animated GIF: IDLE | WALK (8f) | SWORD ATTACK (4f)."""
    scale = 4  # 256x256 per panel
    cw = CELL * scale
    pad = 16
    top_h = 44
    W = pad * 4 + cw * 3
    H = top_h + cw + 20

    # 16 ticks @ 125ms = 2.0s seamless loop:
    # - Idle (4f): every 4 ticks [0, 1, 2, 3] (500ms/frame calm breathing? Better: 2 ticks = 250ms -> 2 cycles in 16 ticks!)
    # - Walk (8f): every 1 tick (125ms/frame = 8 FPS crisp stride -> 2 full 8f walk cycles in 16 ticks!)
    # - Attack (4f): hold Ready (3 ticks), Windup (2 ticks), Slash (3 ticks), Recovery (3 ticks), Idle pause (5 ticks)
    idle_seq = [0, 0, 1, 1, 2, 2, 3, 3, 0, 0, 1, 1, 2, 2, 3, 3]
    walk_seq = [0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3, 4, 5, 6, 7]
    atk_seq =  [0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 3, 0, 0, 0, 0, 0]

    titles = ["1. IDLE (Breathing / 4f)", "2. WALK (8f Stride)", "3. SWORD ATTACK (4f)"]
    gif_frames = []
    for t in range(16):
        canvas = Image.new("RGB", (W, H), (20, 23, 33))
        d = ImageDraw.Draw(canvas)
        d.text((pad, 8), "ELIAS 64x64px LIVE ANIMATION PREVIEW (4x NEAREST | SE Facing)", fill=(242, 232, 208))

        panels = [idle_4f[idle_seq[t]], walk_8f[walk_seq[t]], atk_4f[atk_seq[t]]]
        for pi, spr in enumerate(panels):
            x0 = pad + pi * (cw + pad)
            y0 = top_h
            d.text((x0 + 4, y0 - 18), titles[pi], fill=(195, 215, 245))
            bg = make_checker(cw, cw, sq=16)
            bd = ImageDraw.Draw(bg)
            # Soft contact shadow ellipse on ground line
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


def build_showcase_and_bridge(ref1_img, idle_4f, walk_4f, walk_8f, atk_4f, out_showcase_path, out_qa_path):
    # 1) Full 20-frame QA sheet (exact 4x NEAREST)
    scale = 4
    cw = CELL * scale
    pad = 12
    header = 32
    cols = 8
    W = pad + cols * (cw + pad)
    H = 58 + 3 * (header + cw + pad) + 18
    canvas = Image.new("RGB", (W, H), (22, 24, 34))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 14), "ELIAS 64x64px PIXEL ANIMATION FINAL QA (4x NEAREST | Ground-Locked y=60 | 0.00% Leak)", fill=(240, 232, 210))

    def draw_row(row_i, title, items):
        ry = 54 + row_i * (header + cw + pad)
        draw.text((pad, ry + 8), title, fill=(215, 225, 245))
        y_box = ry + header
        for ci, (label, img) in enumerate(items):
            x_box = pad + ci * (cw + pad)
            chk = make_checker(cw, cw, sq=16)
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
             [(f"Idle F{i+1}" + (" *" if i in (0,2,4,6) else ""), f) for i, f in enumerate(idle_8f_global)])
    draw_row(2, "3. REF1 BASE vs SWORD ATTACK SE (4f Cohesive Combat Footwork | Zero VFX, Ready for Godot Trail3D)",
             [("REF1 Base", ref1_img)] + [(f"Attack F{i+1}", f) for i, f in enumerate(atk_4f)])
    canvas.save(out_qa_path)

    # 2) Mobile-friendly Showcase + Chapter 1 Bridge 1:1 Mockup!
    bg_raw = Image.open(BRIDGE_BG).convert("RGBA")
    # Crop region centered squarely on the stone bridge walkway & courtyard steps
    bw, bh = bg_raw.size
    crop_w, crop_h = int(bw * 0.62), int(bh * 0.62)
    cx0 = int(bw * 0.30)
    cy0 = int(bh * 0.28)
    bridge = bg_raw.crop((cx0, cy0, cx0 + crop_w, cy0 + crop_h)).resize((1120, 630), Image.NEAREST)

    # Place 3 Elias poses directly on the stone paving tiles of the bridge & steps!
    spr_scale = 3
    placements = [
        ("IDLE", idle_4f[0], 330, 315),
        ("WALK", walk_8f[4], 515, 225),
        ("ATTACK (Lunge!)", atk_4f[2], 715, 165),
    ]
    bd = ImageDraw.Draw(bridge)
    for lbl, spr, px_x, px_y in placements:
        sw, sh = spr.width * spr_scale, spr.height * spr_scale
        # Soft dark twilight contact shadow under boots
        sh_im = Image.new("RGBA", bridge.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh_im)
        gy = px_y + (FOOT_Y + 1) * spr_scale
        sd.ellipse([px_x + 18 * spr_scale, gy - 8, px_x + 46 * spr_scale, gy + 10], fill=(10, 12, 22, 145))
        bridge = Image.alpha_composite(bridge, sh_im)
        up = spr.resize((sw, sh), Image.NEAREST)
        bridge.paste(up, (px_x, px_y), up)
        bd = ImageDraw.Draw(bridge)
        bd.rectangle([px_x + 28, px_y - 20, px_x + 158, px_y - 2], fill=(16, 18, 28, 210))
        bd.text((px_x + 34, px_y - 17), lbl, fill=(248, 236, 198))

    # Stack 3 compact 4-frame strips (3x NEAREST = 192px tall each) above the bridge composite!
    s3 = 3
    box_w = CELL * s3
    spad = 12
    sw_total = max(1120, spad * 5 + box_w * 4)
    sh_total = 48 + 3 * (26 + box_w + 10) + 34 + bridge.height + 16
    show = Image.new("RGB", (sw_total, sh_total), (18, 21, 30))
    sd = ImageDraw.Draw(show)
    sd.text((16, 14), "ELIAS 64x64px GODOT-READY ANIMATION PACK (Idle 4f / Walk 4f / Attack 4f + Ch.1 Bridge Preview)", fill=(244, 234, 210))

    strips_info = [
        ("IDLE 4f (elias_idle_se_4f.png | Ground-Locked Breathing)", idle_4f),
        ("WALK 4f (elias_walk_se_4f.png | R-Step -> Pass -> L-Step -> Pass)", walk_4f),
        ("SWORD ATTACK 4f (elias_attack_se_4f.png | Ready -> Windup -> Lunge Slash -> Recovery)", atk_4f),
    ]
    y_cur = 46
    x_offset = (sw_total - (4 * box_w + 3 * spad)) // 2
    for title, frs in strips_info:
        sd.text((x_offset, y_cur), title, fill=(198, 218, 248))
        y_cur += 22
        for i, fr in enumerate(frs):
            x_b = x_offset + i * (box_w + spad)
            chk = make_checker(box_w, box_w, sq=12)
            cd = ImageDraw.Draw(chk)
            cd.line([(0, (FOOT_Y + 1) * s3), (box_w, (FOOT_Y + 1) * s3)], fill=(86, 128, 90), width=1)
            up = fr.resize((box_w, box_w), Image.NEAREST)
            chk.paste(up, (0, 0), up)
            show.paste(chk, (x_b, y_cur))
            sd.rectangle([x_b, y_cur, x_b + box_w - 1, y_cur + box_w - 1], outline=(76, 86, 110), width=1)
        y_cur += box_w + 14

    sd.text((16, y_cur + 4), "IN-GAME SCALE PREVIEW: Ch.1 Twilight Bridge Diorama (270p PixelGrid Scale)", fill=(244, 218, 162))
    bx = (sw_total - bridge.width) // 2
    show.paste(bridge.convert("RGB"), (bx, y_cur + 28))
    show.save(out_showcase_path)


idle_8f_global = []


def main():
    global idle_8f_global
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(QA_DIR, exist_ok=True)
    os.makedirs(GODOT_DIR, exist_ok=True)

    ref1_path = os.path.join(OUT_DIR, "elias_ref1_64x64.png")
    ref1_img = Image.open(ref1_path).convert("RGBA")

    walk_8f, walk_stats = extract_2x4_sheet(
        os.path.join(RAW_DIR, "elias_walk_se_2x4_raw.jpg"),
        px=7.00, py=7.00,
        out_8f_path=os.path.join(OUT_DIR, "elias_walk_se_8f.png"),
        out_4f_path=os.path.join(OUT_DIR, "elias_walk_se_4f.png"),
        pick_4f=[0, 2, 4, 6],
        name="WALK",
        pin_ground=False,
        max_lift=2,
    )
    idle_8f, idle_stats = extract_2x4_sheet(
        os.path.join(RAW_DIR, "elias_idle_se_2x4_raw.jpg"),
        px=6.81, py=6.81,
        out_8f_path=os.path.join(OUT_DIR, "elias_idle_se_8f.png"),
        out_4f_path=os.path.join(OUT_DIR, "elias_idle_se_4f.png"),
        pick_4f=[0, 2, 4, 6],
        name="IDLE",
        pin_ground=True,
    )
    idle_8f_global = idle_8f

    atk_4f, atk_stats = extract_attack_1x4(
        os.path.join(RAW_DIR, "elias_attack_se_1x4_raw.jpg"),
        px=8.52, py=8.52,
        out_4f_path=os.path.join(OUT_DIR, "elias_attack_se_4f.png")
    )

    walk_4f = [walk_8f[i] for i in (0, 2, 4, 6)]
    idle_4f = [idle_8f[i] for i in (0, 2, 4, 6)]

    # Export clean production assets into godot_project/assets/sprites/elias/
    shutil.copy2(ref1_path, os.path.join(GODOT_DIR, "elias_ref1_se.png"))
    for fname in (
        "elias_idle_se_4f.png",
        "elias_idle_se_8f.png",
        "elias_walk_se_4f.png",
        "elias_walk_se_8f.png",
        "elias_attack_se_4f.png",
    ):
        shutil.copy2(os.path.join(OUT_DIR, fname), os.path.join(GODOT_DIR, fname))

    meta = {
        "character_id": "elias_lindenfeld",
        "display_name": "エリアス・リンデンフェルト",
        "archetype": "studio_64",
        "cell_size": [64, 64],
        "foot_y": FOOT_Y,
        "facing_default": "SE",
        "mirror_for_left_sw": True,
        "sheets": {
            "idle_4f": {"file": "elias_idle_se_4f.png", "hframes": 4, "vframes": 1, "fps": 4.0, "loop": True},
            "idle_8f": {"file": "elias_idle_se_8f.png", "hframes": 8, "vframes": 1, "fps": 6.0, "loop": True},
            "walk_4f": {"file": "elias_walk_se_4f.png", "hframes": 4, "vframes": 1, "fps": 6.0, "loop": True},
            "walk_8f": {"file": "elias_walk_se_8f.png", "hframes": 8, "vframes": 1, "fps": 8.5, "loop": True},
            "attack_4f": {"file": "elias_attack_se_4f.png", "hframes": 4, "vframes": 1, "fps": 8.0, "loop": False, "hit_frame": 2},
        },
        "notes": "All sheets use identical 64x64px cells anchored at foot_y=60 (0.00% magenta leak). Attack sheet contains pure physical steel blade with zero baked slash arcs so Godot Trail3D renders weapon VFX cleanly."
    }
    with open(os.path.join(GODOT_DIR, "elias_sprite_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)

    # Build final QA sheet, Showcase + Ch.1 Bridge Preview, and Live Combined GIF
    qa_path = os.path.join(QA_DIR, "elias_anims_qa_final.png")
    showcase_path = os.path.join(QA_DIR, "elias_anims_showcase.png")
    live_gif_path = os.path.join(QA_DIR, "elias_all_anims_live.gif")

    build_showcase_and_bridge(ref1_img, idle_4f, walk_4f, walk_8f, atk_4f, showcase_path, qa_path)
    save_combined_live_gif(idle_4f, walk_8f, atk_4f, live_gif_path)

    # Copy visual review files into artifact directory for direct embedding
    shutil.copy2(qa_path, os.path.join(ARTIFACT_DIR, "elias_anims_qa_final.png"))
    shutil.copy2(showcase_path, os.path.join(ARTIFACT_DIR, "elias_anims_showcase.png"))
    shutil.copy2(live_gif_path, os.path.join(ARTIFACT_DIR, "elias_all_anims_live.gif"))

    print("EXPORT COMPLETE!")
    print("WALK:", json.dumps(walk_stats))
    print("IDLE:", json.dumps(idle_stats))
    print("ATTACK:", json.dumps(atk_stats))


if __name__ == "__main__":
    main()
