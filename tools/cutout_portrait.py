# -*- coding: utf-8 -*-
"""
Alveria Tactics - Production Portrait White-Background Cutout & Batch Exporter
==============================================================================
Uses exterior flood-fill + enclosed pure-white pocket detection + white-matte
decontamination + premultiplied LANCZOS resize (1024x1536 -> 683x1024) so
interior ivory/cream fabrics, white flowers, grey-white beards, and eye
catchlights stay 100% intact with zero white halo on dark twilight UI.
"""

import collections
import json
import os
import shutil
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

RAW_HIGHRES_DIR = r"D:\alveria-tactics\assets_raw\portraits\raw_highres"
GODOT_PORTRAITS_DIR = r"D:\alveria-tactics\godot_project\assets\portraits"
QA_DIR = r"D:\alveria-tactics\assets_raw\portraits\qa"
ARTIFACT_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"

TARGET_SIZE = (683, 1024)

ROSTER = [
    {
        "id": "elias",
        "prefix": "ELIAS",
        "name_ja": "エリアス・リンデンフェルト",
        "short_ja": "エリアス",
        "class_ja": "ロード",
        "theme_rgb": (30, 78, 56),
        "expressions": [
            ("00", "default", "通常・穏やかな微笑み"),
            ("01", "serious", "真剣・決意"),
            ("02", "sad", "悲しみ・苦悩"),
            ("03", "smile", "明るい笑顔"),
        ],
    },
    {
        "id": "celia",
        "prefix": "CELIA",
        "name_ja": "セリア・ハーゲン",
        "short_ja": "セリア",
        "class_ja": "ソルジャー",
        "theme_rgb": (34, 52, 98),
        "expressions": [
            ("00", "default", "通常・優しい微笑み"),
            ("01", "serious", "真剣・任務"),
            ("02", "worried", "心配・困惑"),
            ("03", "blush", "照れ・むっとした顔"),
        ],
    },
    {
        "id": "bern",
        "prefix": "BERN",
        "name_ja": "ベルンハルト・クルーガー",
        "short_ja": "ベルン",
        "class_ja": "アーマーナイト",
        "theme_rgb": (96, 38, 38),
        "expressions": [
            ("00", "default", "通常・余裕の微笑み"),
            ("01", "serious", "真剣・歴戦の眼差し"),
            ("02", "laugh", "豪快な大笑い"),
            ("03", "melancholy", "静かな憂い"),
        ],
    },
    {
        "id": "lutz",
        "prefix": "LUTZ",
        "name_ja": "ルッツ・ファルク",
        "short_ja": "ルッツ",
        "class_ja": "アーチャー",
        "theme_rgb": (78, 76, 40),
        "expressions": [
            ("00", "default", "通常・不敵な微笑み"),
            ("01", "serious", "真剣・猟師の眼差し"),
            ("02", "smile", "心からの笑顔"),
            ("03", "flustered", "動揺・焦り"),
        ],
    },
    {
        "id": "alma",
        "prefix": "ALMA",
        "name_ja": "アルマ・フェルナー",
        "short_ja": "アルマ",
        "class_ja": "魔道士",
        "theme_rgb": (34, 72, 88),
        "expressions": [
            ("00", "default", "通常・静かな好奇心"),
            ("01", "serious", "真剣・集中"),
            ("02", "smile", "小さな微笑み"),
            ("03", "excited", "目を輝かせた興奮"),
        ],
    },
    {
        "id": "therese",
        "prefix": "THERESE",
        "name_ja": "テレーゼ・ヴェーバー",
        "short_ja": "テレーゼ",
        "class_ja": "シスター",
        "theme_rgb": (102, 40, 56),
        "expressions": [
            ("00", "default", "通常・穏やかな微笑み"),
            ("01", "serious", "真剣・毅然"),
            ("02", "sad", "心配・切なさ"),
            ("03", "blush", "赤面・照れ"),
        ],
    },
]


def premul_resize_rgba(arr: np.ndarray, size: tuple[int, int]) -> Image.Image:
    """Premultiplied LANCZOS resize so semi-transparent hair/outline edges stay halo-free."""
    a = arr[:, :, 3:4].astype(np.float32) / 255.0
    rgb_pm = np.clip(arr[:, :, :3].astype(np.float32) * a, 0.0, 255.0).astype(np.uint8)
    pm = np.concatenate([rgb_pm, arr[:, :, 3:4]], axis=2)
    im_pm = Image.fromarray(pm, "RGBA").resize(size, Image.Resampling.LANCZOS)
    out = np.array(im_pm, dtype=np.float32)
    oa = out[:, :, 3:4] / 255.0
    mask = oa > (1.0 / 255.0)
    rgb = np.zeros_like(out[:, :, :3])
    rgb[mask[:, :, 0]] = out[:, :, :3][mask[:, :, 0]] / np.maximum(oa[mask[:, :, 0]], 0.01)
    res = np.zeros((size[1], size[0], 4), dtype=np.uint8)
    res[:, :, :3] = np.clip(rgb, 0.0, 255.0).astype(np.uint8)
    res[:, :, 3] = np.clip(out[:, :, 3], 0.0, 255.0).astype(np.uint8)
    res[res[:, :, 3] == 0, :3] = 0
    return Image.fromarray(res, "RGBA")


def cutout_white_bg(
    src_path: str,
    dst_path: str,
    white_thresh: int = 241,
    soft_band: int = 24,
    target_size: tuple[int, int] | None = TARGET_SIZE,
) -> dict:
    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    rgb = arr[:, :, :3].astype(np.int32)

    # Measure exact background white brightness from top corners (handles 252..255 slight variation)
    corners = np.concatenate([rgb[:24, :24].reshape(-1, 3), rgb[:24, -24:].reshape(-1, 3)], axis=0)
    bg_val = float(np.median(corners))

    min_c = rgb.min(axis=2)
    max_c = rgb.max(axis=2)
    chroma = max_c - min_c
    # Strict low-chroma white background candidate (protects warm cream/ivory fabrics!)
    bg_cand = (min_c >= white_thresh) & (chroma <= 16)

    # 1) Exterior flood-fill from all 4 image borders
    visited = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    def seed(y: int, x: int):
        if bg_cand[y, x] and not visited[y, x]:
            visited[y, x] = True
            q.append((y, x))

    for x in range(w):
        seed(0, x)
        seed(h - 1, x)
    for y in range(h):
        seed(y, 0)
        seed(y, w - 1)

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # 2) Enclosed pure-white background pockets (hair gaps, between arm & cloak/waist)
    # Require strict pure neutral white (min_c >= max(251, bg_val - 4), chroma <= 4) and >= 260px area
    # so snowy white fur, silver armor highlights, white feathers, blossoms, and eye catchlights stay 100% untouched!
    pw_thresh = max(251, int(round(bg_val)) - 4)
    pure_white = (min_c >= pw_thresh) & (chroma <= 4) & (~visited)
    pw_seen = np.zeros((h, w), dtype=bool)
    ys, xs = np.where(pure_white)
    pockets_cleared = 0
    for sy, sx in zip(ys, xs):
        if pw_seen[sy, sx]:
            continue
        comp = []
        pq = collections.deque([(int(sy), int(sx))])
        pw_seen[sy, sx] = True
        while pq:
            cy, cx = pq.popleft()
            comp.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not pw_seen[ny, nx] and pure_white[ny, nx]:
                    pw_seen[ny, nx] = True
                    pq.append((ny, nx))
        if len(comp) >= 260:
            pockets_cleared += 1
            for cy, cx in comp:
                visited[cy, cx] = True

    alpha = np.full((h, w), 255, dtype=np.uint8)
    alpha[visited] = 0

    # 3) Soft anti-aliased 2px edge cleanup & white matte decontamination touching background
    dilated = visited.copy()
    dilated[1:, :] |= visited[:-1, :]
    dilated[:-1, :] |= visited[1:, :]
    dilated[:, 1:] |= visited[:, :-1]
    dilated[:, :-1] |= visited[:, 1:]
    fringe1 = dilated & (~visited)

    dilated2 = dilated.copy()
    dilated2[1:, :] |= dilated[:-1, :]
    dilated2[:-1, :] |= dilated[1:, :]
    dilated2[:, 1:] |= dilated[:, :-1]
    dilated2[:, :-1] |= dilated[:, 1:]
    fringe = fringe1 | (dilated2 & (~visited))

    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    low_t = float(white_thresh - soft_band)
    hi_t = float(min(254.0, bg_val))
    fringe_mask = fringe & (lum > low_t) & (chroma < 38)
    t = np.clip((hi_t - lum) / max(1.0, (hi_t - low_t)), 0.0, 1.0)
    new_a = (t * 255.0).astype(np.uint8)
    alpha[fringe_mask] = np.minimum(alpha[fringe_mask], new_a[fringe_mask])

    semi = fringe_mask & (alpha > 0) & (alpha < 255)
    a_f = (alpha[semi].astype(np.float32) / 255.0)[:, None]
    fg = (arr[semi, :3].astype(np.float32) - (1.0 - a_f) * bg_val) / np.maximum(a_f, 0.16)
    arr[semi, :3] = np.clip(fg, 0.0, 255.0).astype(np.uint8)

    arr[:, :, 3] = alpha
    arr[alpha == 0, :3] = 0

    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    if target_size is not None and (w, h) != target_size:
        out_im = premul_resize_rgba(arr, target_size)
    else:
        out_im = Image.fromarray(arr, "RGBA")
    out_im.save(dst_path, "PNG", optimize=True)
    bg_pct = 100.0 * float(visited.sum()) / (h * w)
    kb = os.path.getsize(dst_path) / 1024.0
    return {
        "dst": dst_path,
        "size": list(out_im.size),
        "bg_pct": round(bg_pct, 1),
        "pockets": pockets_cleared,
        "kb": round(kb, 1),
    }


def make_checker(w: int, h: int, sq: int = 16, c1=(30, 35, 48), c2=(40, 46, 62)) -> Image.Image:
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    yy, xx = np.indices((h, w))
    m = ((yy // sq) + (xx // sq)) % 2 == 0
    arr[m] = c1
    arr[~m] = c2
    return Image.fromarray(arr, "RGB")


def load_jp_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in (
        r"C:\Windows\Fonts\YuGothB.ttc",
        r"C:\Windows\Fonts\meiryob.ttc",
        r"C:\Windows\Fonts\msgothic.ttc",
    ):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def build_qa_sheets(manifest: dict):
    os.makedirs(QA_DIR, exist_ok=True)
    f_hdr = load_jp_font(18)
    f_sub = load_jp_font(14)
    f_crit = load_jp_font(44)
    f_name = load_jp_font(22)

    # 1) Full 24-portrait dark-background QA sheet (6 rows x 4 cols)
    tw, th = 280, 420
    pad = 10
    hdr = 26
    W = pad + 4 * (tw + pad)
    H = 48 + 6 * (hdr + th + pad) + 12
    sheet = Image.new("RGB", (W, H), (14, 18, 28))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 12), "ALVERIA TACTICS — 初期 6 人×4 表情（全 24 枚）無劣化透過 QA（暗紺背景＆市松チェック）", fill=(242, 232, 200), font=f_hdr)

    for ri, ch in enumerate(ROSTER):
        cid = ch["id"]
        ry = 44 + ri * (hdr + th + pad)
        for ci, (code, slug, desc) in enumerate(ch["expressions"]):
            x0 = pad + ci * (tw + pad)
            draw.text((x0 + 4, ry + 4), f"{ch['prefix']}_{code}  {desc}", fill=(205, 220, 245), font=f_sub)
            rel = manifest["characters"][cid]["expressions"][slug]
            p = os.path.join(GODOT_PORTRAITS_DIR, rel)
            bg = Image.new("RGBA", (tw, th), (20, 26, 40, 255))
            chk = make_checker(tw // 2, th, sq=14).convert("RGBA")
            bg.paste(chk, (tw // 2, 0))
            im = Image.open(p).convert("RGBA").resize((tw, th), Image.Resampling.LANCZOS)
            comp = Image.alpha_composite(bg, im).convert("RGB")
            sheet.paste(comp, (x0, ry + hdr))
            draw.rectangle([x0, ry + hdr, x0 + tw - 1, ry + hdr + th - 1], outline=(76, 88, 114), width=1)

    qa_24_path = os.path.join(QA_DIR, "portraits_24_qa_dark.png")
    sheet.save(qa_24_path, "PNG", optimize=True)
    shutil.copy2(qa_24_path, os.path.join(ARTIFACT_DIR, "portraits_24_qa_dark.png"))

    # 2) All 6 Characters Serious/Crit Cut-in Preview (2 cols x 3 rows)
    bw, bh = 620, 175
    bpad = 16
    CW = bpad * 3 + bw * 2
    CH = 52 + bpad + 3 * (bh + bpad)
    cut = Image.new("RGB", (CW, CH), (16, 18, 28))
    cd = ImageDraw.Draw(cut)
    cd.text((bpad, 14), "必殺カットイン見本 — 初期 6 人全員（真剣・決意表情 01 使用）", fill=(246, 222, 152), font=f_hdr)

    for idx, ch in enumerate(ROSTER):
        r, c = idx // 2, idx % 2
        x0 = bpad + c * (bw + bpad)
        y0 = 52 + r * (bh + bpad)
        tr, tg, tb = ch["theme_rgb"]
        band = Image.new("RGBA", (bw, bh), (tr, tg, tb, 255))
        bd = ImageDraw.Draw(band)
        for ly in range(14, bh - 12, 18):
            bd.line([(20, ly), (bw - 20, ly)], fill=(min(255, tr + 38), min(255, tg + 38), min(255, tb + 38), 110), width=2)
        rel = manifest["characters"][ch["id"]]["expressions"]["serious"]
        p = os.path.join(GODOT_PORTRAITS_DIR, rel)
        im = Image.open(p).convert("RGBA")
        crop = im.crop((40, 20, im.width - 40, int(im.height * 0.56)))
        scale_h = bh + 18
        scale_w = int(round(crop.width * (scale_h / crop.height)))
        zoom = crop.resize((scale_w, scale_h), Image.Resampling.LANCZOS)
        band.alpha_composite(zoom, (18, -6))
        bd.rectangle([0, 0, bw - 1, bh - 1], outline=(218, 184, 104, 255), width=3)
        bd.rectangle([0, 4, bw - 1, 6], fill=(246, 222, 148, 220))
        bd.rectangle([0, bh - 7, bw - 1, bh - 5], fill=(246, 222, 148, 220))
        tx = scale_w + 42
        bd.text((tx + 2, 38), "必殺", fill=(18, 10, 14), font=f_crit)
        bd.text((tx, 36), "必殺", fill=(252, 222, 120), font=f_crit)
        bd.text((tx + 2, 98), f"{ch['short_ja']}  ／  {ch['class_ja']}", fill=(16, 16, 22), font=f_name)
        bd.text((tx, 96), f"{ch['short_ja']}  ／  {ch['class_ja']}", fill=(244, 246, 252), font=f_name)
        bd.text((tx, 132), f"{ch['prefix']}_01.png (683x1024 RGBA)", fill=(208, 218, 232), font=f_sub)
        cut.paste(band.convert("RGB"), (x0, y0))

    qa_cut_path = os.path.join(QA_DIR, "portraits_6_crit_cutin_qa.png")
    cut.save(qa_cut_path, "PNG", optimize=True)
    shutil.copy2(qa_cut_path, os.path.join(ARTIFACT_DIR, "portraits_6_crit_cutin_qa.png"))
    print("QA SHEETS SAVED:", qa_24_path, qa_cut_path)


def run_batch():
    manifest = {
        "target_size": list(TARGET_SIZE),
        "characters": {},
    }
    total_kb = 0.0
    for ch in ROSTER:
        cid = ch["id"]
        cdir = os.path.join(GODOT_PORTRAITS_DIR, cid)
        os.makedirs(cdir, exist_ok=True)
        entry = {
            "name_ja": ch["name_ja"],
            "short_ja": ch["short_ja"],
            "class_ja": ch["class_ja"],
            "theme_rgb": list(ch["theme_rgb"]),
            "expressions": {},
        }
        for code, slug, desc in ch["expressions"]:
            src = os.path.join(RAW_HIGHRES_DIR, f"{ch['prefix']}_{code}.png")
            fname = f"{cid}_{code}_{slug}.png"
            dst = os.path.join(cdir, fname)
            st = cutout_white_bg(src, dst)
            total_kb += st["kb"]
            entry["expressions"][slug] = f"{cid}/{fname}"
            print(f"  OK {ch['prefix']}_{code} -> {cid}/{fname} ({st['size'][0]}x{st['size'][1]}, bg={st['bg_pct']}%, pockets={st['pockets']}, {st['kb']}KB)")
        manifest["characters"][cid] = entry

    # Keep top-level backwards-compatible Elias paths up to date with lossless cutouts!
    shutil.copy2(
        os.path.join(GODOT_PORTRAITS_DIR, "elias", "elias_00_default.png"),
        os.path.join(GODOT_PORTRAITS_DIR, "elias_default.png"),
    )
    shutil.copy2(
        os.path.join(GODOT_PORTRAITS_DIR, "elias", "elias_01_serious.png"),
        os.path.join(GODOT_PORTRAITS_DIR, "elias_serious.png"),
    )

    mpath = os.path.join(GODOT_PORTRAITS_DIR, "portraits_manifest.json")
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print(f"BATCH COMPLETE! 24 portraits exported ({total_kb/1024.0:.2f} MB total). Manifest: {mpath}")
    build_qa_sheets(manifest)


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "--batch":
        run_batch()
    elif len(sys.argv) >= 3:
        st = cutout_white_bg(sys.argv[1], sys.argv[2])
        print(json.dumps(st, ensure_ascii=False))
    else:
        print("Usage: python cutout_portrait.py --batch  OR  python cutout_portrait.py <src> <dst>")
        sys.exit(1)
