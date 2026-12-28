"""
Universal 64x64px Imperial Enemy Sprite Pack Builder (Alveria Tactics) — Pass 3 (Final Polish)
==============================================================================================
Zero-quota studio_64 pixel-art enemy generator built on verified hero skeletons
with full-scale hand-pixelled medieval helmets, pointed war-mage hood, draped
cleric cowl, ranger hood, duelist hair/mask, boss plumed greathelm + cape,
zero neck-gap collar seating, and luminance-preserving Imperial palettes.

Exports to: D:/alveria-tactics/godot_project/assets/sprites/enemies/<enemy_id>/
"""

import json
import os
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERO_ROOT = r"D:\alveria-tactics\godot_project\assets\sprites"
ENEMY_OUT_ROOT = r"D:\alveria-tactics\godot_project\assets\sprites\enemies"
QA_ROOT = r"D:\alveria-tactics\assets_raw\pixel_chars\enemies_qa"
ARTIFACT_DIR = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f"

CELL = 64
FOOT_Y = 60

PAL = {
    ".": None,
    "o": (29, 24, 34, 255),      # Warm dark ink outline (exact studio_64 match)
    "v": (17, 14, 23, 255),      # Deep visor/hood shadow void
    # Gunmetal / Cold Iron Steel (5 tones)
    "s": (44, 49, 62, 255),      # Deep steel shadow
    "m": (76, 85, 102, 255),     # Mid steel
    "l": (124, 136, 156, 255),   # Lit steel
    "h": (192, 204, 224, 255),   # Steel specular highlight
    # Obsidian / Blackened Iron (Armor / Boss)
    "k": (30, 34, 46, 255),      # Obsidian deep
    "K": (54, 60, 76, 255),      # Obsidian mid
    "L": (96, 106, 128, 255),    # Obsidian lit
    # Imperial Crimson (4 tones)
    "d": (84, 20, 28, 255),      # Dark crimson shadow
    "r": (148, 34, 44, 255),     # Mid Imperial crimson
    "R": (202, 58, 64, 255),     # Bright crimson lit
    "p": (236, 104, 96, 255),    # Crimson highlight
    # Burnished Antique Gold / Brass (4 tones)
    "u": (118, 82, 28, 255),     # Deep bronze-gold shadow
    "g": (178, 130, 46, 255),    # Mid gold
    "G": (230, 186, 86, 255),    # Bright gold
    "Y": (252, 228, 144, 255),   # Gold specular
    # Weathered Brown Leather / Fur
    "b": (56, 38, 30, 255),      # Dark leather
    "B": (98, 68, 48, 255),      # Mid leather
    "t": (142, 102, 72, 255),    # Lit leather
    # Tough Tanned Skin
    "f": (178, 124, 94, 255),    # Shaded skin
    "F": (222, 170, 136, 255),   # Lit skin
    # Dark Slate Cloth / Hair
    "c": (38, 40, 54, 255),      # Deep slate cloth/hair
    "C": (68, 73, 90, 255),      # Mid slate cloth/hair
    "w": (110, 118, 138, 255),   # Lit slate cloth/hair
    "W": (168, 174, 190, 255),   # Pale silver/ash cloth
    # Eyes (Menacing / Glowing)
    "e": (244, 204, 88, 255),    # Glowing amber mage eye
    "E": (255, 246, 192, 255),   # Bright eye core
    "x": (244, 82, 68, 255),     # Glowing crimson boss visor eye
    "z": (198, 220, 238, 255),   # Cold pale steel eye
}

# ============================================================================
# FINAL POLISHED STUDIO_64 HEADGEAR ART (ZERO FLOATING NECK GAP!)
# Every anchor ay is tuned so helmet/hood crown sits around y=5..7 and the
# gorget / scarf / hood mantle seats firmly onto the body shoulders (y=23..26).
# ============================================================================

HEADGEAR = {
    # 1. IMPERIAL SOLDIER (Lancer): Flared Medieval Sallet + Crimson Ridge + Seated Aventail
    "soldier": {
        "anchor": (10, 8),
        "art": [
            ".......oooo...........",
            ".....oorRRro..........",
            "....oorrrrRro.........",
            "...ooohllmmrro........",
            "..oolhhllmmmsro.......",
            "..olhhlllmmmssro......",
            ".oolhlllmmmmmssso.....",
            ".oollllmmmmmmmsso.....",
            ".oommmmmmmmmmmsso.....",
            ".oosssmmmmsssssso.....",
            ".oosvvvvsvvvvvvo......",
            ".oosvvvsvvvvvvvo......",
            "ooossmooooommmmo......",
            "ossmmllllllmmmsso.....",
            "oossmmllllmmmssso.....",
            ".oosssmmmmmmssso......",
            "..oosssddrrddssso.....",
            "..ooddrrrrrrrrddo.....",
            "...ooddrrrrrrddo......",
            "....ooodddddooo.......",
        ],
    },
    # 2. IMPERIAL FIGHTER (Axe): Rugged Banded Spangenhelm + Nasal Guard + Tough Jaw + Collar
    "fighter": {
        "anchor": (9, 8),
        "art": [
            "......oooooooo........",
            "....oolhlllmmmso......",
            "...oolhlllmmmmsoo.....",
            "..oolhllmmmmmmmsso....",
            "..oommggmmmmggmsso....",
            "..oollmmmmmmmmmsso....",
            ".oommmmmmmmmmmmmsso...",
            ".oobBBmmmmmmBBBBsoo...",
            ".oobvvoommmovvvboo....",
            ".oobFzvommmovFzFbo....",
            ".oobFFfommmofFFFbo....",
            "..oobFFfmmmfFFFbo.....",
            "..oobfFFmmmFFfbo......",
            "...oobffmmmffbo.......",
            "...ooobfffffbooo......",
            "..ooddrrrrrrrrddo.....",
            "..ooddrrrrrrrrddo.....",
            "...ooooddddddooo......",
        ],
    },
    # 3. IMPERIAL HEAVY ARMOR: Broad Closed Medieval Greathelm + Gold Cruciform + Seated Steel Gorget
    "armor": {
        "anchor": (9, 8),
        "art": [
            ".....oooooooooo.......",
            "....oKLLggKKKLLo......",
            "...oKLhLggKKKKKko.....",
            "...oKLLKggKKKKKko.....",
            "..oKLhKKggKKKKKKko....",
            "..oKLLKKggKKKKKKko....",
            "..oKKKKKggKKKKKKko....",
            "..oogggggggggggggo....",
            "..okvvvvvggvvvvvvo....",
            "..okvvvKvggvvvvvvo....",
            "..oKLLKKKggKKKKKko....",
            "..oKLLKvvggvvKKKko....",
            "..oKKKKKKggKKKKKko....",
            "..oKkkKKKggKKKkkko....",
            "..okkkkkkkkkkkkkko....",
            ".ookKLLKggggKLLKkoo...",
            ".ooddrrrrrrrrrrddoo...",
            "..ooddrrrrrrrrddoo....",
            "...ooooddddddoooo.....",
        ],
    },
    # 4. IMPERIAL MERCENARY: Wide-Brimmed Steel Kettle Hat + Shadowed Face + Thick Crimson Scarf
    "mercenary": {
        "anchor": (11, 8),
        "art": [
            ".......oooooooo.......",
            ".....oolhlllmmmso.....",
            "....oolhlllmmmmmso....",
            "...oolhllmmmmmmmsoo...",
            "...ollllmmmmmmmmsoo...",
            "..oollllmmmmmmmmmsoo..",
            ".oolhlllmmmmmmmmmssoo.",
            "oolhlllmmmmmmmmmmmssso",
            "ooossssssssssssssssooo",
            "..ooovvvvvvvvvvvvooo..",
            "...oovvzvvovvzvvoo....",
            "...oobfFFfffFFFboo....",
            "....oobfFFFFFfboo.....",
            "...oorddrrRRrrddro....",
            "..oodrRRrrrrrrRdddo...",
            "..oodrrrrrrrrrrdddo...",
            "...ooodddddddddooo....",
        ],
    },
    # 5. IMPERIAL MYRMIDON: Full Lush Swept Dark Hair + Crimson Headband (Tails) + Duelist Mask
    "myrmidon": {
        "anchor": (12, 9),
        "art": [
            ".......ooooooooo......",
            ".....oowwCCCCCccoo....",
            "....oowwCCCCCCCCcco...",
            "...oowwCCwCCCCCCCcco..",
            "...oCwCCCwCCCCCCCCCco.",
            "..oowCCcCCCCcCCCCCCco.",
            ".ooorRRrrrrrrrrrrrddo.",
            "oorRRooorRrrrrrrrrddo.",
            "orroo..oovvvvvvvvvoo..",
            ".oo....oCFzvvoFzvcco..",
            ".......oCFFfvFFfvcco..",
            ".......orRRrrrrrrdoo..",
            ".......orRrrrrrrrdoo..",
            ".......oorrrrrrrrdo...",
            ".......ooddrrrrrddo...",
            "......ooddrrrrrrrddo..",
            ".......ooodddddddoo...",
        ],
    },
    # 6. IMPERIAL ARCHER: Sleek Tapered Slate Ranger Hood + Crimson Inner Lining + Mask + Shoulder Mantle
    "archer": {
        "anchor": (10, 9),
        "art": [
            "......ooooooo.........",
            "....oowwCCCCco........",
            "...oowwCCCCCCco.......",
            "..oowCCCCCCCCcco......",
            "..owCCcCCCCCCCcco.....",
            ".oowCCCCCCCCCCccdo....",
            ".owCCrRRrrrrrcccdo....",
            ".owCrmmlhllmmcccdo....",
            ".ocCrvvvvvvvvcccdo....",
            ".ocCrvFzvvFzvcccdo....",
            ".ocCrvFFffFFvcccdo....",
            ".oocCcCCCCCCcrccdo....",
            "..ocCccCCCCccrcco.....",
            "..odccCCCCCCcrddo.....",
            ".ooddrrrrrrrrrrddo....",
            ".ooddrrrrrrrrrrrddo...",
            "..ooodddddddddddoo....",
        ],
    },
    # 7. IMPERIAL WAR MAGE: Sinister Angular Pointed Crimson Hood + Shadowed V-Opening + Glowing Amber Eyes
    "mage": {
        "anchor": (11, 10),
        "art": [
            ".oooo.................",
            "oorRro................",
            ".oorRrooo.............",
            "..oorRrddoooo.........",
            "...oorRRrrrrddoo......",
            "..oorRRrrrrrrrddo.....",
            "..orRRrrrrrrrrrddo....",
            ".oorrrddgGGgddrrddo...",
            ".oorrddvvvvvvddrrdo...",
            ".oorrdvvvvvvvvddrrdo..",
            ".oorddvvevvvevvdrddo..",
            ".oodddvvEvvvEvvdrddo..",
            ".oodddvvvvvvvvvdrddo..",
            ".ooddddgvvvvvgddrddo..",
            ".oodddrgGGGGGgrdrddo..",
            "ooddrrrrrrrrrrrrrdddo.",
            ".ooddrrrrrrrrrrrdddo..",
            "..oooodddddddddddoo...",
        ],
    },
    # 8. IMPERIAL FIELD PRIEST: Solemn Peaked & Draped Dark Slate/Burgundy Cowl + Gold Filigree
    "cleric": {
        "anchor": (10, 8),
        "art": [
            ".......oooooo.........",
            ".....oowwCCCcco.......",
            "....oowwCCCCCCco......",
            "...oowCCgGGgCCCco.....",
            "..oowCCgRRRRgCCCco....",
            "..owCCgvvvvvvgCCcco...",
            ".oowCCvvvvvvvvCCCco...",
            ".owCCvvFzvvFzvCCCcco..",
            ".owCCvvFFffFFvCCCcco..",
            ".oCCCcgfFFFFfgCCCcco..",
            ".oCCCcggffffggCCCcco..",
            ".ocCCdrgGGGGgdrCCcco..",
            ".ocCddrrrrrrrrddCCco..",
            ".occdddrrrrrrdddccco..",
            "..ooccccddddcccccoo...",
            "...oooccccccccoooo....",
        ],
    },
    # 9. CHAPTER 1 BOSS COMMANDER: Obsidian & Gold Winged Greathelm + Flowing Crimson Plume (Zero Clip!)
    "boss": {
        "anchor": (13, 13),
        "art": [
            "....oooooo..............",
            "..oorRppRrooo...........",
            ".oorRpprrRRrro..........",
            "oorRrrrrrRRrrro.........",
            "oorrrrrddoorRro.........",
            "oodrrrdo..ooGgo.........",
            ".oodddo..ooGggooo.......",
            "..oooo.ooGKLhLGGgo......",
            "......oGKoKLhLKKGgo.....",
            "......oGoKLhLLKKKGo.....",
            ".......ooKLLggKKKko.....",
            ".......oKLLKggKKKko.....",
            ".......oKKKKggKKKko.....",
            "......oogGGGGGGGGgo.....",
            "......okvvxvvgvvxvo.....",
            "......okvvvvvgvvvvo.....",
            "......oKLLKKggKKKko.....",
            "......oKLLKKggKKKko.....",
            "......oKKKKKggKKKko.....",
            "......oKkkKKggKKkko.....",
            ".....ooGGGGGGGGGGGoo....",
            "....oodrRRrrrrrrRddo....",
            "....ooddrrrrrrrrdddo....",
            ".....oooodddddddooo.....",
        ],
    },
}


def parse_art(art_lines):
    h = len(art_lines)
    w = max(len(line) for line in art_lines)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    for y, line in enumerate(art_lines):
        for x, ch in enumerate(line):
            col = PAL.get(ch)
            if col is not None:
                out[y, x] = col
    return out


# ============================================================================
# EXACT PER-FRAME HEAD ANCHOR TRACKING
# ============================================================================

def get_hero_head_template(hero_id: str):
    p = os.path.join(HERO_ROOT, hero_id, f"{hero_id}_ref1_se.png")
    arr = np.array(Image.open(p).convert("RGBA"))
    ref_centers = {
        "elias":   (33, 16),
        "celia":   (35, 16),
        "bern":    (33, 16),
        "lutz":    (33, 16),
        "alma":    (33, 16),
        "therese": (32, 15),
    }
    cx, cy = ref_centers[hero_id]
    x0, y0 = cx - 7, cy - 6
    x1, y1 = cx + 7, cy + 8
    patch = arr[y0:y1, x0:x1].astype(np.float32)
    return patch, (cx, cy), (x0, y0)


def track_head_center(frame: np.ndarray, tpl_patch: np.ndarray, ref_center, tpl_origin, search_dx=11, search_dy=9):
    cx0, cy0 = ref_center
    tx0, ty0 = tpl_origin
    th, tw = tpl_patch.shape[:2]
    t_rgb = tpl_patch[..., :3]
    t_a = tpl_patch[..., 3] > 128

    best_score = 1e18
    best_dx, best_dy = 0, 0
    for dy in range(-search_dy, search_dy + 1):
        y0 = ty0 + dy
        if y0 < 0 or y0 + th > CELL:
            continue
        for dx in range(-search_dx, search_dx + 1):
            x0 = tx0 + dx
            if x0 < 0 or x0 + tw > CELL:
                continue
            sub = frame[y0:y0 + th, x0:x0 + tw].astype(np.float32)
            s_a = sub[..., 3] > 128
            both = t_a & s_a
            if int(both.sum()) < 35:
                continue
            rgb_err = np.abs(sub[..., :3] - t_rgb)[both].mean()
            alpha_err = (t_a ^ s_a).mean() * 140.0
            dist_pen = (abs(dx) + abs(dy)) * 0.25
            sc = rgb_err + alpha_err + dist_pen
            if sc < best_score:
                best_score = sc
                best_dx, best_dy = dx, dy
    return cx0 + best_dx, cy0 + best_dy


# ============================================================================
# LUMINANCE-PRESERVING IMPERIAL PALETTE REMAPPER
# ============================================================================

def rgb_to_hsv_np(rgb: np.ndarray):
    rf = rgb[..., 0].astype(np.float32) / 255.0
    gf = rgb[..., 1].astype(np.float32) / 255.0
    bf = rgb[..., 2].astype(np.float32) / 255.0
    cmax = np.maximum(np.maximum(rf, gf), bf)
    cmin = np.minimum(np.minimum(rf, gf), bf)
    delta = cmax - cmin
    h = np.zeros_like(cmax)
    mask = delta > 1e-5
    rm = mask & (cmax == rf)
    gm = mask & (cmax == gf)
    bm = mask & (cmax == bf)
    h[rm] = (60.0 * (((gf[rm] - bf[rm]) / delta[rm]) % 6.0))
    h[gm] = (60.0 * (((bf[gm] - rf[gm]) / delta[gm]) + 2.0))
    h[bm] = (60.0 * (((rf[bm] - gf[bm]) / delta[bm]) + 4.0))
    s = np.where(cmax > 1e-5, delta / np.maximum(cmax, 1e-5), 0.0)
    return h, s, cmax


def hsv_to_rgb_np(h, s, v):
    h = np.mod(h, 360.0)
    c = v * s
    x = c * (1.0 - np.abs(np.mod(h / 60.0, 2.0) - 1.0))
    m = v - c
    r = np.zeros_like(h)
    g = np.zeros_like(h)
    b = np.zeros_like(h)
    for lo, hi, rr, gg, bb in [
        (0, 60, c, x, 0), (60, 120, x, c, 0), (120, 180, 0, c, x),
        (180, 240, 0, x, c), (240, 300, x, 0, c), (300, 360, c, 0, x),
    ]:
        sel = (h >= lo) & (h < hi)
        r = np.where(sel, rr, r)
        g = np.where(sel, gg, g)
        b = np.where(sel, bb, b)
    out = np.stack([(r + m) * 255.0, (g + m) * 255.0, (b + m) * 255.0], axis=-1)
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def trim_elias_cape_for_myrmidon(frame: np.ndarray, hx: int, hy: int) -> np.ndarray:
    out = frame.copy()
    yy, xx = np.mgrid[0:CELL, 0:CELL]
    a = out[..., 3] > 0
    h, s, v = rgb_to_hsv_np(out[..., :3])
    is_cape_col = (h >= 42) & (h <= 185) & (s >= 0.12)
    zone = a & (xx < hx - 8) & (yy >= hy + 10) & (yy <= 50)
    cape_px = zone & is_cape_col
    pad_mask = np.zeros_like(cape_px)
    for dy, dx in ((-1,0),(1,0),(0,-1),(0,1)):
        ys = np.clip(yy + dy, 0, CELL - 1)
        xs = np.clip(xx + dx, 0, CELL - 1)
        pad_mask |= cape_px[ys, xs]
    outline_px = zone & pad_mask & (v < 0.30)
    out[cape_px | outline_px] = 0
    return out


def recolor_body(frame: np.ndarray, enemy_id: str) -> np.ndarray:
    out = frame.copy()
    a = out[..., 3] > 0
    rgb = out[..., :3]
    h, s, v = rgb_to_hsv_np(rgb)

    not_ink = a & (v >= 0.18)
    nh, ns, nv = h.copy(), s.copy(), v.copy()

    if enemy_id == "enemy_soldier":
        navy = not_ink & (h >= 185) & (h <= 265) & (s >= 0.20)
        nh = np.where(navy, 355.0, nh)
        ns = np.where(navy, np.clip(s * 1.15, 0.45, 0.78), ns)
        nv = np.where(navy, np.clip(v * 0.96, 0.22, 0.80), nv)
        steel = not_ink & (~navy) & (s < 0.24) & (v > 0.35)
        nh = np.where(steel, 222.0, nh)
        ns = np.where(steel, np.clip(s * 1.1, 0.12, 0.22), ns)
        nv = np.where(steel, np.clip(v * 0.84, 0.24, 0.85), nv)
        warm = not_ink & (~navy) & (~steel) & (h >= 12) & (h <= 48) & (s >= 0.25) & (v < 0.72)
        ns = np.where(warm, s * 0.72, ns)
        nv = np.where(warm, v * 0.84, nv)

    elif enemy_id == "enemy_fighter":
        steel = not_ink & (s < 0.25) & (v >= 0.25) & (v < 0.76)
        nh = np.where(steel, 22.0, nh)
        ns = np.where(steel, np.clip(0.36 + (0.25 - s) * 0.3, 0.30, 0.46), ns)
        nv = np.where(steel, np.clip(v * 0.78, 0.22, 0.62), nv)
        red = not_ink & ((h >= 335) | (h <= 15)) & (s >= 0.32)
        nh = np.where(red, 354.0, nh)
        ns = np.where(red, np.clip(s * 1.15, 0.55, 0.82), ns)
        nv = np.where(red, np.clip(v * 0.96, 0.24, 0.76), nv)
        gold = not_ink & (h >= 28) & (h <= 55) & (s >= 0.40) & (v >= 0.50)
        nh = np.where(gold, 28.0, nh)
        ns = np.where(gold, s * 0.65, ns)
        nv = np.where(gold, v * 0.82, nv)

    elif enemy_id == "enemy_armor":
        steel = not_ink & (s < 0.26) & (v >= 0.24)
        nh = np.where(steel, 224.0, nh)
        ns = np.where(steel, np.clip(s + 0.14, 0.14, 0.26), ns)
        nv = np.where(steel, np.clip(v * 0.80, 0.22, 0.78), nv)
        gold = not_ink & (h >= 25) & (h <= 58) & (s >= 0.35) & (v >= 0.42)
        nh = np.where(gold, 354.0, nh)
        ns = np.where(gold, np.clip(s * 0.95, 0.45, 0.72), ns)
        nv = np.where(gold, np.clip(v * 0.80, 0.24, 0.66), nv)

    elif enemy_id == "enemy_boss":
        steel = not_ink & (s < 0.26) & (v >= 0.24) & (v < 0.80)
        nh = np.where(steel, 230.0, nh)
        ns = np.where(steel, np.clip(s + 0.14, 0.16, 0.28), ns)
        nv = np.where(steel, np.clip(v * 0.64, 0.18, 0.58), nv)
        gold = not_ink & (h >= 24) & (h <= 58) & (s >= 0.35) & (v >= 0.40)
        nh = np.where(gold, 40.0, nh)
        ns = np.where(gold, np.clip(s * 1.15, 0.58, 0.82), ns)
        nv = np.where(gold, np.clip(v * 1.08, 0.35, 0.95), nv)
        red = not_ink & ((h >= 335) | (h <= 16)) & (s >= 0.30)
        nh = np.where(red, 355.0, nh)
        ns = np.where(red, np.clip(s * 1.25, 0.62, 0.88), ns)
        nv = np.where(red, np.clip(v * 1.04, 0.28, 0.84), nv)

    elif enemy_id == "enemy_mercenary":
        # Eliminate 100% of Elias forest/olive/dark-green cape & tunic pixels (down to s>=0.08, h>=42)!
        green = not_ink & (h >= 42) & (h <= 192) & (s >= 0.08)
        nh = np.where(green, 354.0, nh)
        ns = np.where(green, np.clip(s * 1.20, 0.48, 0.78), ns)
        nv = np.where(green, np.clip(v * 0.88, 0.22, 0.72), nv)
        cream = not_ink & (~green) & (h >= 20) & (h <= 62) & (s < 0.42) & (v > 0.68)
        nh = np.where(cream, 225.0, nh)
        ns = np.where(cream, 0.12, ns)
        nv = np.where(cream, v * 0.74, nv)
        steel = not_ink & (~green) & (~cream) & (s < 0.24) & (v >= 0.26) & (v < 0.78)
        nh = np.where(steel, 224.0, nh)
        ns = np.where(steel, 0.18, ns)
        nv = np.where(steel, v * 0.82, nv)

    elif enemy_id == "enemy_myrmidon":
        green = not_ink & (h >= 42) & (h <= 192) & (s >= 0.08)
        nh = np.where(green, 232.0, nh)
        ns = np.where(green, 0.24, ns)
        nv = np.where(green, np.clip(v * 0.70, 0.20, 0.54), nv)
        brown = not_ink & (~green) & (h >= 8) & (h <= 38) & (s >= 0.35) & (v >= 0.26) & (v <= 0.74)
        nh = np.where(brown, 353.0, nh)
        ns = np.where(brown, np.clip(s * 1.05, 0.48, 0.76), ns)
        nv = np.where(brown, np.clip(v * 0.88, 0.22, 0.68), nv)
        cream = not_ink & (~green) & (~brown) & (h >= 22) & (h <= 62) & (s < 0.42) & (v > 0.68)
        nh = np.where(cream, 228.0, nh)
        ns = np.where(cream, 0.16, ns)
        nv = np.where(cream, v * 0.82, nv)

    elif enemy_id == "enemy_archer":
        olive = not_ink & (h >= 44) & (h <= 178) & (s >= 0.12)
        nh = np.where(olive, 354.0, nh)
        ns = np.where(olive, np.clip(s * 1.25, 0.50, 0.78), ns)
        nv = np.where(olive, np.clip(v * 0.90, 0.22, 0.72), nv)
        rust = not_ink & (~olive) & ((h >= 342) | (h <= 16)) & (s >= 0.38)
        nh = np.where(rust, 228.0, nh)
        ns = np.where(rust, 0.22, ns)
        nv = np.where(rust, v * 0.72, nv)
        cream = not_ink & (~olive) & (~rust) & (h >= 24) & (h <= 62) & (s < 0.44) & (v > 0.66)
        nh = np.where(cream, 226.0, nh)
        ns = np.where(cream, 0.12, ns)
        nv = np.where(cream, v * 0.72, nv)

    elif enemy_id == "enemy_mage":
        teal = not_ink & (h >= 158) & (h <= 255) & (s >= 0.16)
        nh = np.where(teal, 350.0, nh)
        ns = np.where(teal, np.clip(s * 1.25, 0.48, 0.76), ns)
        nv = np.where(teal, np.clip(v * 0.94, 0.20, 0.72), nv)
        cream = not_ink & (~teal) & (h >= 22) & (h <= 65) & (s < 0.42) & (v > 0.64)
        nh = np.where(cream, 245.0, nh)
        ns = np.where(cream, 0.14, ns)
        nv = np.where(cream, v * 0.66, nv)
        brown = not_ink & (~teal) & (~cream) & (h >= 10) & (h <= 36) & (s >= 0.25) & (v < 0.66)
        nh = np.where(brown, 248.0, nh)
        ns = np.where(brown, 0.20, ns)
        nv = np.where(brown, v * 0.74, nv)

    elif enemy_id == "enemy_cleric":
        ivory = not_ink & (s < 0.34) & (v > 0.62)
        nh = np.where(ivory, 232.0, nh)
        ns = np.where(ivory, 0.18, ns)
        nv = np.where(ivory, np.clip(v * 0.48, 0.20, 0.48), nv)
        yy = np.arange(CELL)[:, None]
        braid = not_ink & (~ivory) & (yy < 34) & (h >= 28) & (h <= 56) & (s >= 0.32) & (v >= 0.48)
        nh = np.where(braid, 348.0, nh)
        ns = np.where(braid, 0.58, ns)
        nv = np.where(braid, v * 0.58, nv)
        wine = not_ink & (~ivory) & (~braid) & ((h >= 325) | (h <= 15)) & (s >= 0.30)
        nh = np.where(wine, 348.0, nh)
        ns = np.where(wine, np.clip(s * 1.08, 0.46, 0.78), ns)
        nv = np.where(wine, np.clip(v * 0.88, 0.20, 0.68), nv)

    new_rgb = hsv_to_rgb_np(nh, ns, nv)
    out[..., :3] = np.where(not_ink[..., None], new_rgb, rgb)
    return out


# ============================================================================
# SILHOUETTE SCULPTING & HEADGEAR STAMPING
# ============================================================================

def remove_tiny_orphans(frame: np.ndarray, min_pixels: int = 8) -> np.ndarray:
    a = frame[..., 3] > 0
    visited = np.zeros_like(a)
    h, w = a.shape
    out = frame.copy()
    for y in range(h):
        for x in range(w):
            if a[y, x] and not visited[y, x]:
                stack = [(y, x)]
                comp = []
                visited[y, x] = True
                while stack:
                    cy, cx = stack.pop()
                    comp.append((cy, cx))
                    for ny, nx in ((cy-1, cx), (cy+1, cx), (cy, cx-1), (cy, cx+1)):
                        if 0 <= ny < h and 0 <= nx < w and a[ny, nx] and not visited[ny, nx]:
                            visited[ny, nx] = True
                            stack.append((ny, nx))
                if len(comp) < min_pixels:
                    for cy, cx in comp:
                        out[cy, cx] = 0
    return out


def erase_hero_head_and_hair(frame: np.ndarray, hero_id: str, enemy_id: str, hx: int, hy: int, is_attack: bool = False):
    out = frame.copy()
    yy, xx = np.mgrid[0:CELL, 0:CELL]
    a = out[..., 3] > 0
    h, s, v = rgb_to_hsv_np(out[..., :3])

    is_steel_blade = a & (s < 0.26) & (v > 0.44)

    dx = xx - hx
    dy = yy - hy
    # Stop cleanly at yy <= hy + 5 so neck/shoulder collar stays 100% solid (ZERO floating gap!)
    head_mask = (((dx / 9.8) ** 2 + (dy / 10.5) ** 2) <= 1.05) & (yy <= hy + 5)
    head_mask |= (np.abs(dx) <= 10) & (yy >= max(0, hy - 13)) & (yy <= hy + 4)

    if hero_id == "celia":
        is_hair_or_ink = (v < 0.26) | ((h >= 12) & (h <= 52) & (s >= 0.20))
        ponytail_zone = (xx >= max(0, hx - 24)) & (xx <= hx - 4) & (yy >= max(0, hy - 14)) & (yy <= hy + 10)
        head_mask |= (ponytail_zone & is_hair_or_ink)
        head_mask &= ~((yy > hy + 5) & (~is_hair_or_ink))
    elif hero_id == "lutz":
        head_mask &= (xx >= hx - 9) & (xx <= hx + 8)
        if is_attack:
            head_mask &= (xx <= hx + 7)
    elif hero_id == "elias":
        if is_attack:
            head_mask &= ~((yy < hy - 2) & is_steel_blade)
            head_mask &= (xx >= hx - 9) & (xx <= hx + 9)
    elif hero_id == "bern":
        if is_attack:
            head_mask &= (xx >= hx - 8) & (xx <= hx + 9)
            head_mask &= ~((yy < hy - 4) & is_steel_blade)
    elif hero_id in ("alma", "therese"):
        head_mask |= (np.abs(dx) <= 10) & (yy >= max(0, hy - 12)) & (yy <= hy + 5)

    out[head_mask] = 0
    out = remove_tiny_orphans(out, min_pixels=8)
    return out


def add_boss_cape(frame: np.ndarray, hx: int, hy: int, sway: int = 0) -> np.ndarray:
    out = frame.copy()
    cape_rows = [
        (8,  -12, -7, False), (9,  -13, -7, False), (10, -14, -7, False),
        (11, -15, -7, False), (12, -16, -7, False), (13, -16, -7, False),
        (14, -17, -7, False), (15, -17, -7, False), (16, -18, -7, False),
        (17, -18, -7, False), (18, -19, -7, False), (19, -19, -7, False),
        (20, -20, -7, False), (21, -20, -7, False), (22, -20, -7, False),
        (23, -21, -8, False), (24, -21, -8, False), (25, -21, -8, False),
        (26, -21, -9, False), (27, -21, -10, False), (28, -20, -10, False),
        (29, -20, -11, True), (30, -19, -12, True), (31, -18, -13, False),
    ]
    cape = np.zeros_like(out)
    for dy, xl, xr, is_hem in cape_rows:
        y = hy + dy
        if not (0 <= y < CELL):
            continue
        row_sway = int(round(sway * max(0.0, (dy - 8) / 22.0)))
        x0 = max(1, hx + xl + row_sway)
        x1 = min(CELL - 2, hx + xr + row_sway)
        for x in range(x0, x1 + 1):
            if x == x0 or x == x1 or dy in (8, 31):
                cape[y, x] = PAL["o"]
            elif is_hem or x == x0 + 1:
                cape[y, x] = PAL["g"] if (x + y) % 2 == 0 else PAL["G"]
            elif x <= x0 + 3:
                cape[y, x] = PAL["R"]
            elif x <= x0 + 6:
                cape[y, x] = PAL["r"]
            else:
                cape[y, x] = PAL["d"]
    behind = (out[..., 3] == 0) & (cape[..., 3] > 0)
    out[behind] = cape[behind]
    return out


def stamp_headgear(frame: np.ndarray, head_key: str, hx: int, hy: int) -> np.ndarray:
    out = frame.copy()
    spec = HEADGEAR[head_key]
    art = parse_art(spec["art"])
    ax, ay = spec["anchor"]
    ah, aw = art.shape[:2]
    ox = hx - ax
    oy = hy - ay
    for y in range(ah):
        ty = oy + y
        if not (0 <= ty < CELL):
            continue
        for x in range(aw):
            tx = ox + x
            if not (0 <= tx < CELL):
                continue
            if art[y, x, 3] > 0:
                out[ty, tx] = art[y, x]
    return out


# ============================================================================
# DERIVED ANIMATIONS FOR MAGE & CLERIC
# ============================================================================

def shift_region_y(frame: np.ndarray, y_split: int, dy: int) -> np.ndarray:
    if dy == 0:
        return frame.copy()
    out = np.zeros_like(frame)
    out[y_split:] = frame[y_split:]
    for y in range(y_split):
        ny = y + dy
        if 0 <= ny < CELL:
            out[ny] = np.where(frame[y, :, 3:4] > 0, frame[y], out[ny])
    if dy < 0:
        gap_y = y_split - 1
        out[gap_y] = np.where(out[gap_y, :, 3:4] > 0, out[gap_y], frame[y_split])
    return out


def derive_breathing_idle_4f(ref1: np.ndarray, eye_glow_boost: bool = False) -> list:
    f0 = ref1.copy()
    f1 = shift_region_y(ref1, 44, -1)
    f2 = f1.copy()
    if eye_glow_boost:
        a = f2[..., 3] > 0
        amber = a & (f2[..., 0] > 220) & (f2[..., 1] > 180) & (f2[..., 2] < 130)
        f2[amber] = PAL["E"]
    f3 = ref1.copy()
    return [f0, f1, f2, f3]


def derive_cleric_walk_4f(ref1: np.ndarray) -> list:
    f0 = ref1.copy()
    f1 = shift_region_y(ref1, 56, -1)
    f1_boots = np.zeros_like(f1)
    f1_boots[:52] = f1[:52]
    f1_boots[52:, 1:] = f1[52:, :-1]
    f2 = ref1.copy()
    f3 = shift_region_y(ref1, 56, -1)
    f3_boots = np.zeros_like(f3)
    f3_boots[:52] = f3[:52]
    f3_boots[52:, :-1] = f3[52:, 1:]
    return [f0, f1_boots, f2, f3_boots]


def draw_pixel_staff_held(frame: np.ndarray, tip_x: int, tip_y: int, grip_y: int, tilt: int = 0, glow: bool = False) -> np.ndarray:
    out = frame.copy()
    grip_x = tip_x
    for step in range(34):
        sy = tip_y + 4 + step
        sx = tip_x - int(round(step * tilt * 0.14))
        if sy == grip_y:
            grip_x = sx
        if 1 <= sy < CELL - 1 and 1 <= sx < CELL - 1:
            out[sy, sx - 1] = PAL["o"]
            out[sy, sx] = PAL["b"] if step % 3 == 0 else PAL["B"]
            out[sy, sx + 1] = PAL["o"]
    for y in range(grip_y - 2, grip_y + 3):
        for x in range(min(37, grip_x - 3), grip_x + 2):
            if 0 <= y < CELL and 0 <= x < CELL:
                if y in (grip_y - 2, grip_y + 2) or x == grip_x + 1:
                    out[y, x] = PAL["o"]
                elif x >= grip_x - 1:
                    out[y, x] = PAL["F"] if y == grip_y - 1 else PAL["f"]
                else:
                    out[y, x] = PAL["r"] if y <= grip_y else PAL["d"]
    head_art = [
        "..ooo..",
        ".ogGgo.",
        "ogRprgo",
        "ogRrRgo",
        ".ogdgo.",
        "..ogo..",
    ] if not glow else [
        "..oYo..",
        ".oGYGo.",
        "oGRERGo",
        "oGEEEGo",
        ".oGYGo.",
        "..oGo..",
    ]
    mat = parse_art(head_art)
    for dy in range(mat.shape[0]):
        for dx in range(mat.shape[1]):
            py = tip_y - 2 + dy
            px = tip_x - 3 + dx
            if 0 <= py < CELL and 0 <= px < CELL and mat[dy, dx, 3] > 0:
                out[py, px] = mat[dy, dx]
    return out


def derive_mage_attack_4f(ref1: np.ndarray) -> list:
    def shift_xy(img, dx, dy):
        res = np.zeros_like(img)
        for y in range(CELL):
            ny = y + dy
            if not (0 <= ny < CELL):
                continue
            for x in range(CELL):
                nx = x + dx
                if 0 <= nx < CELL and img[y, x, 3] > 0:
                    res[ny, nx] = img[y, x]
        return res

    f0 = ref1.copy()
    f1 = shift_xy(ref1, -2, -1)
    a1 = f1[..., 3] > 0
    amber1 = a1 & (f1[..., 0] > 220) & (f1[..., 1] > 180) & (f1[..., 2] < 130)
    f1[amber1] = PAL["E"]
    f2 = shift_xy(ref1, 4, 0)
    cast_arm = [
        "oooooooooo.",
        "oRrrrrgFFo.",
        "orrrrrgFFo.",
        "odddddgooo.",
        "oooooooo...",
    ]
    arm_m = parse_art(cast_arm)
    for dy in range(arm_m.shape[0]):
        for dx in range(arm_m.shape[1]):
            if arm_m[dy, dx, 3] > 0:
                f2[26 + dy, 39 + dx] = arm_m[dy, dx]
    a2 = f2[..., 3] > 0
    amber2 = a2 & (f2[..., 0] > 220) & (f2[..., 1] > 180) & (f2[..., 2] < 130)
    f2[amber2] = PAL["E"]
    f3 = shift_xy(ref1, 1, 0)
    return [f0, f1, f2, f3]


def derive_cleric_attack_4f(ref1: np.ndarray) -> list:
    def shift_xy(img, dx, dy):
        res = np.zeros_like(img)
        for y in range(CELL):
            ny = y + dy
            if not (0 <= ny < CELL):
                continue
            for x in range(CELL):
                nx = x + dx
                if 0 <= nx < CELL and img[y, x, 3] > 0:
                    res[ny, nx] = img[y, x]
        return res

    f0 = draw_pixel_staff_held(ref1.copy(), tip_x=42, tip_y=16, grip_y=34, tilt=0, glow=False)
    f1 = draw_pixel_staff_held(shift_xy(ref1, -1, -1), tip_x=41, tip_y=12, grip_y=32, tilt=-1, glow=False)
    f2 = draw_pixel_staff_held(shift_xy(ref1, 3, 0), tip_x=47, tip_y=14, grip_y=33, tilt=2, glow=True)
    f3 = draw_pixel_staff_held(shift_xy(ref1, 1, 0), tip_x=43, tip_y=16, grip_y=34, tilt=0, glow=False)
    return [f0, f1, f2, f3]


ENEMY_SPECS = [
    ("enemy_soldier",   "帝国槍兵",       "celia",   "soldier",   False),
    ("enemy_fighter",   "帝国斧戦士",     "bern",    "fighter",   False),
    ("enemy_armor",     "帝国重装騎士",   "bern",    "armor",     False),
    ("enemy_mercenary", "帝国傭兵",       "elias",   "mercenary", False),
    ("enemy_myrmidon",  "帝国剣士",       "elias",   "myrmidon",  False),
    ("enemy_archer",    "帝国弓兵",       "lutz",    "archer",    False),
    ("enemy_mage",      "帝国魔道士",     "alma",    "mage",      False),
    ("enemy_cleric",    "帝国従軍司祭",   "therese", "cleric",    False),
    ("enemy_boss",      "帝国砦守備隊長", "bern",    "boss",      True),
]


def transform_frame(frame, hero_id, enemy_id, head_key, tpl_patch, ref_center, tpl_origin,
                    is_attack=False, add_cape=False, sway=0):
    hx, hy = track_head_center(frame, tpl_patch, ref_center, tpl_origin)
    work = frame.copy()
    if enemy_id == "enemy_myrmidon":
        work = trim_elias_cape_for_myrmidon(work, hx, hy)
    out = recolor_body(work, enemy_id)
    out = erase_hero_head_and_hair(out, hero_id, enemy_id, hx, hy, is_attack=is_attack)
    if add_cape:
        out = add_boss_cape(out, hx, hy, sway=sway)
    out = stamp_headgear(out, head_key, hx, hy)
    return out


def save_strip(frames, path):
    strip = Image.new("RGBA", (CELL * len(frames), CELL), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        strip.paste(Image.fromarray(fr, "RGBA"), (i * CELL, 0))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    strip.save(path)


def get_jp_font(size=14):
    for fp in (r"C:\Windows\Fonts\YuGothB.ttc", r"C:\Windows\Fonts\meiryob.ttc", r"C:\Windows\Fonts\msgothic.ttc"):
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


def build_all_enemies():
    os.makedirs(ENEMY_OUT_ROOT, exist_ok=True)
    os.makedirs(QA_ROOT, exist_ok=True)

    results = {}
    for enemy_id, name_ja, hero_id, head_key, is_boss in ENEMY_SPECS:
        tpl_patch, ref_center, tpl_origin = get_hero_head_template(hero_id)
        out_dir = os.path.join(ENEMY_OUT_ROOT, enemy_id)
        os.makedirs(out_dir, exist_ok=True)

        ref1_raw = np.array(Image.open(os.path.join(HERO_ROOT, hero_id, f"{hero_id}_ref1_se.png")).convert("RGBA"))
        ref1 = transform_frame(ref1_raw, hero_id, enemy_id, head_key, tpl_patch, ref_center, tpl_origin,
                               is_attack=False, add_cape=is_boss, sway=0)
        Image.fromarray(ref1, "RGBA").save(os.path.join(out_dir, f"{enemy_id}_ref1_se.png"))

        sheets_meta = {}

        # Idle
        idle_8_path = os.path.join(HERO_ROOT, hero_id, f"{hero_id}_idle_se_8f.png")
        if os.path.exists(idle_8_path):
            im = np.array(Image.open(idle_8_path).convert("RGBA"))
            sways = [0, 1, 1, 0, 0, -1, -1, 0]
            idle_8 = [
                transform_frame(im[:, i*CELL:(i+1)*CELL], hero_id, enemy_id, head_key, tpl_patch, ref_center, tpl_origin,
                                is_attack=False, add_cape=is_boss, sway=sways[i])
                for i in range(8)
            ]
            idle_4 = [idle_8[i] for i in (0, 2, 4, 6)]
            save_strip(idle_8, os.path.join(out_dir, f"{enemy_id}_idle_se_8f.png"))
            save_strip(idle_4, os.path.join(out_dir, f"{enemy_id}_idle_se_4f.png"))
            sheets_meta["idle_4f"] = {"file": f"{enemy_id}_idle_se_4f.png", "hframes": 4, "vframes": 1, "fps": 4.0, "loop": True}
            sheets_meta["idle_8f"] = {"file": f"{enemy_id}_idle_se_8f.png", "hframes": 8, "vframes": 1, "fps": 6.0, "loop": True}
        else:
            idle_4 = derive_breathing_idle_4f(ref1, eye_glow_boost=(enemy_id == "enemy_mage"))
            save_strip(idle_4, os.path.join(out_dir, f"{enemy_id}_idle_se_4f.png"))
            sheets_meta["idle_4f"] = {"file": f"{enemy_id}_idle_se_4f.png", "hframes": 4, "vframes": 1, "fps": 3.5, "loop": True}

        # Walk
        walk_8_path = os.path.join(HERO_ROOT, hero_id, f"{hero_id}_walk_se_8f.png")
        if os.path.exists(walk_8_path):
            im = np.array(Image.open(walk_8_path).convert("RGBA"))
            sways = [-1, 0, 1, 2, 1, 0, -1, -2]
            walk_8 = [
                transform_frame(im[:, i*CELL:(i+1)*CELL], hero_id, enemy_id, head_key, tpl_patch, ref_center, tpl_origin,
                                is_attack=False, add_cape=is_boss, sway=sways[i])
                for i in range(8)
            ]
            walk_4 = [walk_8[i] for i in (0, 2, 4, 6)]
            save_strip(walk_8, os.path.join(out_dir, f"{enemy_id}_walk_se_8f.png"))
            save_strip(walk_4, os.path.join(out_dir, f"{enemy_id}_walk_se_4f.png"))
            sheets_meta["walk_4f"] = {"file": f"{enemy_id}_walk_se_4f.png", "hframes": 4, "vframes": 1, "fps": 6.0, "loop": True}
            sheets_meta["walk_8f"] = {"file": f"{enemy_id}_walk_se_8f.png", "hframes": 8, "vframes": 1, "fps": 8.5, "loop": True}
            walk_prev = walk_8
        else:
            walk_4 = derive_cleric_walk_4f(ref1)
            save_strip(walk_4, os.path.join(out_dir, f"{enemy_id}_walk_se_4f.png"))
            sheets_meta["walk_4f"] = {"file": f"{enemy_id}_walk_se_4f.png", "hframes": 4, "vframes": 1, "fps": 5.5, "loop": True}
            walk_prev = walk_4

        # Attack
        atk_4_path = os.path.join(HERO_ROOT, hero_id, f"{hero_id}_attack_se_4f.png")
        if os.path.exists(atk_4_path):
            im = np.array(Image.open(atk_4_path).convert("RGBA"))
            sways = [0, -2, 2, 0]
            atk_4 = [
                transform_frame(im[:, i*CELL:(i+1)*CELL], hero_id, enemy_id, head_key, tpl_patch, ref_center, tpl_origin,
                                is_attack=True, add_cape=is_boss, sway=sways[i])
                for i in range(4)
            ]
        elif enemy_id == "enemy_mage":
            atk_4 = derive_mage_attack_4f(ref1)
        else:
            atk_4 = derive_cleric_attack_4f(ref1)
        save_strip(atk_4, os.path.join(out_dir, f"{enemy_id}_attack_se_4f.png"))
        sheets_meta["attack_4f"] = {"file": f"{enemy_id}_attack_se_4f.png", "hframes": 4, "vframes": 1, "fps": 8.0, "loop": False, "hit_frame": 2}

        meta = {
            "character_id": enemy_id,
            "display_name": name_ja,
            "archetype": "studio_64_enemy",
            "base_skeleton": hero_id,
            "cell_size": [64, 64],
            "foot_y": FOOT_Y,
            "facing_default": "SE",
            "mirror_for_left_sw": True,
            "sheets": sheets_meta,
        }
        with open(os.path.join(out_dir, f"{enemy_id}_sprite_meta.json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)

        results[enemy_id] = {
            "name_ja": name_ja, "ref1": ref1, "idle": idle_4, "walk": walk_prev, "attack": atk_4
        }
        print(f"Built {enemy_id:16s} ({name_ja}) -> {out_dir}")

    render_qa_sheets(results)


def make_checker(w, h, sq=16):
    img = Image.new("RGB", (w, h), (34, 38, 52))
    d = ImageDraw.Draw(img)
    for y in range(0, h, sq):
        for x in range(0, w, sq):
            if ((x // sq) + (y // sq)) % 2 == 1:
                d.rectangle([x, y, x + sq - 1, y + sq - 1], fill=(42, 46, 64))
    return img


def render_qa_sheets(results):
    font_title = get_jp_font(18)
    font_sub = get_jp_font(13)
    font_sm = get_jp_font(11)

    scale = 4
    cw = CELL * scale
    pad = 12
    cols = 6
    W = pad + cols * (cw + pad)
    H = 60 + 3 * (30 + cw + pad) + 16
    canvas = Image.new("RGB", (W, H), (20, 22, 32))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 14), "ALVERIA TACTICS - 初期6人 vs 汎用帝国兵9種 (64x64px @ 4x NEAREST)", fill=(242, 232, 208), font=font_title)

    def paste_tile(row, col, label, img_rgba, flip=False, border_col=(80, 90, 118)):
        x0 = pad + col * (cw + pad)
        y0 = 56 + row * (30 + cw + pad) + 24
        draw.text((x0 + 2, y0 - 20), label, fill=(215, 225, 245), font=font_sub)
        bg = make_checker(cw, cw, sq=16)
        bd = ImageDraw.Draw(bg)
        bd.line([(0, 61 * scale), (cw, 61 * scale)], fill=(86, 130, 90), width=1)
        spr = Image.fromarray(img_rgba, "RGBA") if isinstance(img_rgba, np.ndarray) else img_rgba
        if flip:
            spr = spr.transpose(Image.FLIP_LEFT_RIGHT)
        up = spr.resize((cw, cw), Image.NEAREST)
        bg.paste(up, (0, 0), up)
        canvas.paste(bg, (x0, y0))
        draw.rectangle([x0, y0, x0 + cw - 1, y0 + cw - 1], outline=border_col, width=2)

    heroes = [("elias","エリアス"), ("celia","セリア"), ("bern","ベルン"), ("lutz","ルッツ"), ("alma","アルマ"), ("therese","テレーゼ")]
    for i, (hid, hja) in enumerate(heroes):
        im = Image.open(os.path.join(HERO_ROOT, hid, f"{hid}_ref1_se.png")).convert("RGBA")
        paste_tile(0, i, f"味方: {hja}", im, flip=False, border_col=(86, 152, 215))

    row1_ids = ["enemy_soldier", "enemy_fighter", "enemy_armor", "enemy_mercenary", "enemy_myrmidon"]
    for i, eid in enumerate(row1_ids):
        paste_tile(1, i, f"敵: {results[eid]['name_ja']}", results[eid]["ref1"], flip=True, border_col=(198, 72, 72))

    row2_ids = ["enemy_archer", "enemy_mage", "enemy_cleric", "enemy_boss"]
    for i, eid in enumerate(row2_ids):
        bcol = (228, 178, 68) if eid == "enemy_boss" else (198, 72, 72)
        tag = "敵将" if eid == "enemy_boss" else "敵"
        paste_tile(2, i, f"{tag}: {results[eid]['name_ja']}", results[eid]["ref1"], flip=True, border_col=bcol)

    lineup_path = os.path.join(QA_ROOT, "enemies_vs_heroes_lineup.png")
    canvas.save(lineup_path)
    shutil.copy2(lineup_path, os.path.join(ARTIFACT_DIR, "enemies_vs_heroes_lineup.png"))

    sc2 = 3
    cw2 = CELL * sc2
    pad2 = 8
    W2 = pad2 + 7 * (cw2 + pad2)
    H2 = 48 + len(ENEMY_SPECS) * (24 + cw2 + pad2) + 10
    c2 = Image.new("RGB", (W2, H2), (20, 22, 32))
    d2 = ImageDraw.Draw(c2)
    d2.text((pad2, 12), "汎用帝国兵9種 - 待機・歩行・攻撃4コマ 全検品シート (3x NEAREST)", fill=(242, 232, 208), font=font_title)

    for ri, (eid, name_ja, _, _, _) in enumerate(ENEMY_SPECS):
        y0 = 44 + ri * (24 + cw2 + pad2) + 20
        d2.text((pad2, y0 - 18), f"{eid.upper()} ({name_ja})", fill=(235, 190, 175), font=font_sub)
        r = results[eid]
        w = r["walk"]
        frames = [r["ref1"], w[0], w[len(w)//2], r["attack"][0], r["attack"][1], r["attack"][2], r["attack"][3]]
        labels = ["REF1", "WALK 1", "WALK 2", "ATK 1", "ATK 2", "ATK 3*", "ATK 4"]
        for ci, (lb, fr) in enumerate(zip(labels, frames)):
            x0 = pad2 + ci * (cw2 + pad2)
            bg = make_checker(cw2, cw2, sq=12)
            up = Image.fromarray(fr, "RGBA").resize((cw2, cw2), Image.NEAREST)
            bg.paste(up, (0, 0), up)
            c2.paste(bg, (x0, y0))
            d2.rectangle([x0, y0, x0 + cw2 - 1, y0 + cw2 - 1], outline=(76, 84, 108), width=1)
            d2.rectangle([x0 + 2, y0 + 2, x0 + 58, y0 + 18], fill=(16, 18, 26))
            d2.text((x0 + 5, y0 + 3), lb, fill=(225, 232, 245), font=font_sm)

    atk_qa_path = os.path.join(QA_ROOT, "enemies_all_anims_qa.png")
    c2.save(atk_qa_path)
    shutil.copy2(atk_qa_path, os.path.join(ARTIFACT_DIR, "enemies_all_anims_qa.png"))

    sc3 = 3
    cw3 = CELL * sc3
    pad3 = 10
    W3 = pad3 + 3 * (cw3 + pad3)
    H3 = 46 + 3 * (cw3 + 22 + pad3) + 8
    gif_frames = []
    for t in range(16):
        g = Image.new("RGB", (W3, H3), (20, 22, 32))
        gd = ImageDraw.Draw(g)
        phase = "IDLE" if t < 4 else ("WALK" if t < 12 else "ATTACK!")
        gd.text((pad3, 12), f"汎用帝国兵9種 ライブアニメ ({phase})", fill=(242, 222, 188), font=font_sub)
        for idx, (eid, name_ja, _, _, is_boss) in enumerate(ENEMY_SPECS):
            rr, cc = divmod(idx, 3)
            x0 = pad3 + cc * (cw3 + pad3)
            y0 = 42 + rr * (cw3 + 22 + pad3) + 20
            gd.text((x0 + 2, y0 - 18), name_ja, fill=(245, 200, 110) if is_boss else (235, 165, 165), font=font_sub)
            r = results[eid]
            if t < 4:
                fr = r["idle"][t % len(r["idle"])]
            elif t < 12:
                fr = r["walk"][(t - 4) % len(r["walk"])]
            else:
                fr = r["attack"][t - 12]
            bg = make_checker(cw3, cw3, sq=12)
            bd = ImageDraw.Draw(bg)
            bd.line([(0, 61 * sc3), (cw3, 61 * sc3)], fill=(86, 130, 90), width=1)
            spr = Image.fromarray(fr, "RGBA").transpose(Image.FLIP_LEFT_RIGHT).resize((cw3, cw3), Image.NEAREST)
            bg.paste(spr, (0, 0), spr)
            g.paste(bg, (x0, y0))
            gd.rectangle([x0, y0, x0 + cw3 - 1, y0 + cw3 - 1], outline=(228, 178, 68) if is_boss else (168, 64, 64), width=1)
        gif_frames.append(g.convert("P", palette=Image.ADAPTIVE, colors=224))

    gif_path = os.path.join(QA_ROOT, "enemies_live_showcase.gif")
    gif_frames[0].save(gif_path, save_all=True, append_images=gif_frames[1:], duration=140, loop=0)
    shutil.copy2(gif_path, os.path.join(ARTIFACT_DIR, "enemies_live_showcase.gif"))
    print("PASS 3 QA SHEETS SAVED.")


if __name__ == "__main__":
    build_all_enemies()
