# -*- coding: utf-8 -*-
"""
Alveria Tactics - Chapter 1 Tactical Map Blueprint Renderer (15x12)
"Twilight Stone Bridge & High-Ground Fortress"
Outputs:
  - D:/alveria-tactics/docs/ch01_tactical_map_v1.png
  - C:/Users/81808/.gemini/antigravity/brain/db988078-8e5b-4d8b-bb03-c0eb186e2b4f/ch01_tactical_map_v1.png
"""

import os
from PIL import Image, ImageDraw, ImageFont

COLS = 15
ROWS = 12
TILE = 86

LEFT_PAD = 72
TOP_PAD = 138
RIGHT_PANEL_W = 640
BOTTOM_PAD = 88

GRID_W = COLS * TILE  # 1290
GRID_H = ROWS * TILE  # 1032
W = LEFT_PAD + GRID_W + 34 + RIGHT_PANEL_W + 44  # 2080
H = TOP_PAD + GRID_H + BOTTOM_PAD  # 1258

FONT_SERIF = r"C:\Windows\Fonts\yumindb.ttf"
FONT_BOLD = r"C:\Windows\Fonts\BIZ-UDGothicB.ttc"
FONT_REG = r"C:\Windows\Fonts\BIZ-UDGothicR.ttc"

# Terrain types:
# CLIFF: impassable outer cliff
# WATER: valley river (flier only)
# WALL: fortress wall (impassable)
# L0_ROAD: Height 0 south bank / bridge
# L0_BRIDGE: Height 0 stone bridge
# L1_COURT: Height 1 courtyard stone
# L1_STAIR: Height 0->1 or 1->2 stair
# L1_FOREST: Height 1 brush/forest (+20 Avo, +1 Def, Move 2)
# L1_PILLAR: Height 1 rubble pillar (+20 Avo, +1 Def)
# L1_BARRICADE: Height 1 breakable wooden barricade
# L1_CART: Height 1 broken supply cart (impassable cover)
# L1_LADDER: Height 1->2 wooden ladder (infantry climb)
# L2_WALLTOP: Height 2 rampart / high ground
# L2_GATE: Height 2 fortress gate entrance
# L2_FORT: Height 2 boss fort tile (+20 Avo, +2 Def, 20% heal)
# L2_CHEST: Height 2 treasure chest tile
# L2_TURRET: Height 2 corner turret (impassable landmark)

TERRAIN_COLORS = {
    "CLIFF":      ((32, 35, 44),   (52, 56, 68),   ""),
    "WATER":      ((24, 58, 92),   (44, 92, 138),  "谷・川"),
    "WALL":       ((58, 60, 72),   (92, 96, 114),  "城壁"),
    "L0_ROAD":    ((74, 70, 58),   (112, 106, 88), "段0"),
    "L0_BRIDGE":  ((102, 92, 74),  (164, 146, 116),"石橋"),
    "L1_COURT":   ((84, 94, 112),  (124, 138, 162),"段1"),
    "L1_STAIR":   ((126, 114, 86), (196, 176, 128),"階段"),
    "L1_FOREST":  ((44, 86, 62),   (82, 148, 106), "茂み"),
    "L1_PILLAR":  ((98, 108, 126), (168, 182, 206),"石柱"),
    "L1_BARRICADE":((118, 76, 46), (198, 134, 82), "柵(HP)"),
    "L1_CART":    ((100, 72, 52),  (162, 118, 86), "荷車"),
    "L1_LADDER":  ((138, 98, 46),  (228, 176, 88), "ハシゴ"),
    "L2_WALLTOP": ((118, 106, 134),(172, 156, 194),"段2"),
    "L2_GATE":    ((136, 98, 78),  (218, 162, 124),"砦門"),
    "L2_FORT":    ((136, 78, 78),  (224, 134, 124),"砦玉座"),
    "L2_CHEST":   ((132, 108, 52), (232, 196, 98), "宝箱"),
    "L2_TURRET":  ((66, 66, 82),   (118, 120, 148),"隅塔"),
}


def build_grid():
    grid = [["CLIFF" for _ in range(COLS)] for _ in range(ROWS)]

    # y=0..2: Tier 2 Fortress & Ramparts (x=2..12)
    for y in range(0, 3):
        for x in range(2, 13):
            grid[y][x] = "L2_WALLTOP"
    # Corner turrets & outer edge framing
    grid[0][2] = "L2_TURRET"
    grid[0][12] = "L2_TURRET"
    grid[2][2] = "L2_TURRET"
    grid[2][12] = "L2_TURRET"
    # Boss fort throne & Gate
    grid[1][7] = "L2_FORT"
    grid[2][7] = "L2_GATE"
    # Treasure chest on east high ground
    grid[1][11] = "L2_CHEST"

    # y=3: Wall / Rampart cliff boundary (Tier 1 -> Tier 2)
    for x in range(2, 13):
        grid[3][x] = "WALL"
    grid[3][7] = "L1_STAIR"    # Main central gate stairs (Tier 1 -> Tier 2)
    grid[3][11] = "L1_LADDER"  # East wooden ladder flank route (Infantry climb)

    # y=4..6: Tier 1 Courtyard (x=2..12)
    for y in range(4, 7):
        for x in range(2, 13):
            grid[y][x] = "L1_COURT"
    grid[5][4] = "L1_PILLAR"     # #07 Stone Rubble Pillar (+20 Avo, +1 Def)
    grid[5][10] = "L1_PILLAR"    # #07 Stone Rubble Pillar
    grid[4][3] = "L1_CART"       # #21 Broken Supply Cart (cover)
    grid[5][9] = "L1_BARRICADE"  # #02 Breakable Wooden Barricade
    grid[6][2] = "L1_FOREST"     # Brush/Forest
    grid[6][12] = "L1_FOREST"    # Brush/Forest

    # y=7..9: Deep River Valley + Width-3 Stone Bridge (x=6,7,8)
    for y in range(7, 10):
        for x in range(0, COLS):
            grid[y][x] = "WATER"
        for x in range(6, 9):
            grid[y][x] = "L0_BRIDGE"
    # Bridge north exit step (y=7 -> courtyard Tier 1)
    grid[7][6] = "L1_STAIR"
    grid[7][7] = "L1_STAIR"
    grid[7][8] = "L1_STAIR"

    # y=10..11: Tier 0 South Bank (Player Spawn)
    for y in range(10, 12):
        for x in range(2, 13):
            grid[y][x] = "L0_ROAD"
    grid[10][2] = "L1_FOREST"
    grid[10][12] = "L1_FOREST"

    return grid


# Units: (x, y, side, short_label, sub_label, badge)
ALLIES = [
    (7, 10, "主人公", "剣"),
    (6, 10, "槍兵", "槍"),
    (8, 10, "重装斧", "斧/無効"),
    (6, 11, "弓使い", "弓"),
    (7, 11, "魔道士", "理"),
    (8, 11, "僧侶", "杖"),
]

ENEMIES = [
    # Squad A (Bridge Guard - Linked)
    (6, 6, "斧兵", "A小隊", "A"),
    (8, 6, "剣兵", "A小隊", "A"),
    (7, 5, "槍兵", "A隊長", "A"),
    # Squad B (Courtyard / Gate Defense - Linked)
    (7, 4, "重装槍", "B無効", "B"),
    (5, 4, "剣兵", "B小隊", "B"),
    (9, 4, "斧兵", "B小隊", "B"),
    # High Ground Rampart Guards
    (4, 2, "弓兵", "高台+1", "H"),
    (10, 2, "魔道士", "高台", "H"),
    # Boss Squad
    (7, 1, "章ボス", "盾×3", "BOSS"),
    (6, 1, "護衛槍", "連携", "G"),
    (8, 1, "護衛杖", "回復", "G"),
]

# Prop callout badges on tiles (x, y, prop_id)
PROP_TAGS = [
    (2, 2, "#13"),
    (12, 2, "#13"),
    (7, 2, "#04"),
    (6, 0, "#20"),
    (8, 0, "#20/#05"),
    (11, 1, "#03"),
    (11, 3, "#06"),
    (5, 3, "#14"),
    (9, 3, "#14"),
    (3, 4, "#21"),
    (4, 5, "#07"),
    (10, 5, "#07"),
    (9, 5, "#02"),
    (5, 8, "#08/#09"),
    (9, 8, "#08/#10"),
    (3, 8, "#11"),
    (11, 8, "#11"),
    (1, 5, "#12"),
    (13, 5, "#12"),
    (5, 9, "#01"),
    (9, 9, "#01"),
    (0, 11, "#16額縁"),
    (14, 11, "#17額縁"),
]


def text_size(draw, text, font):
    bb = draw.textbbox((0, 0), text, font=font)
    return bb[2] - bb[0], bb[3] - bb[1]


def main():
    img = Image.new("RGB", (W, H), (14, 18, 28))
    draw = ImageDraw.Draw(img)

    f_title = ImageFont.truetype(FONT_SERIF, 34)
    f_sub = ImageFont.truetype(FONT_REG, 16)
    f_axis = ImageFont.truetype(FONT_BOLD, 14)
    f_tile = ImageFont.truetype(FONT_REG, 12)
    f_unit = ImageFont.truetype(FONT_BOLD, 14)
    f_usub = ImageFont.truetype(FONT_REG, 11)
    f_ptag = ImageFont.truetype(FONT_BOLD, 11)
    f_hdr = ImageFont.truetype(FONT_BOLD, 19)
    f_body = ImageFont.truetype(FONT_REG, 15)
    f_bbold = ImageFont.truetype(FONT_BOLD, 15)

    # Outer border
    draw.rounded_rectangle([16, 16, W - 16, H - 16], radius=14, outline=(126, 106, 64), width=2)

    # Header
    draw.text((40, 32), "第 1 章（序章）『夕暮れの石橋と高台の砦』 — 15×12 戦術マップ設計図 v1", font=f_title, fill=(236, 202, 122))
    draw.text(
        (42, 78),
        "3段高低差（段0:石橋＆川 → 段1:中庭 → 段2:城壁＆ボス高台） ／ 勝利条件：章ボス（シールド3枚）撃破 ／ データ駆動JSON差し替え対応",
        font=f_sub,
        fill=(184, 196, 218),
    )
    draw.line([(36, 112), (W - 36, 112)], fill=(96, 82, 52), width=2)

    grid = build_grid()

    # Axis labels
    for x in range(COLS):
        cx = LEFT_PAD + x * TILE + TILE // 2
        s = str(x)
        tw, _ = text_size(draw, s, f_axis)
        draw.text((cx - tw // 2, TOP_PAD - 22), s, font=f_axis, fill=(142, 158, 184))
    for y in range(ROWS):
        cy = TOP_PAD + y * TILE + TILE // 2
        s = str(y)
        tw, th = text_size(draw, s, f_axis)
        draw.text((LEFT_PAD - 18 - tw // 2, cy - th // 2), s, font=f_axis, fill=(142, 158, 184))

    # Draw grid tiles
    for y in range(ROWS):
        for x in range(COLS):
            t = grid[y][x]
            fill, border, label = TERRAIN_COLORS[t]
            x0 = LEFT_PAD + x * TILE
            y0 = TOP_PAD + y * TILE
            x1 = x0 + TILE - 1
            y1 = y0 + TILE - 1
            draw.rectangle([x0, y0, x1, y1], fill=fill, outline=border, width=1)

            # Subtle visual texture hints
            if t == "WATER":
                for wy in (24, 48, 70):
                    draw.line([(x0 + 12, y0 + wy), (x1 - 12, y0 + wy)], fill=(38, 82, 124), width=1)
            elif t == "L1_STAIR":
                for sy in range(14, TILE - 10, 14):
                    draw.line([(x0 + 8, y0 + sy), (x1 - 8, y0 + sy)], fill=(214, 194, 142), width=2)
            elif t == "L1_LADDER":
                draw.line([(x0 + 26, y0 + 8), (x0 + 26, y1 - 8)], fill=(240, 192, 102), width=4)
                draw.line([(x1 - 26, y0 + 8), (x1 - 26, y1 - 8)], fill=(240, 192, 102), width=4)
                for ly in range(18, TILE - 10, 16):
                    draw.line([(x0 + 26, y0 + ly), (x1 - 26, y0 + ly)], fill=(240, 192, 102), width=3)
            elif t == "WALL":
                draw.line([(x0, y0 + 4), (x1, y0 + 4)], fill=(128, 134, 158), width=3)
                draw.line([(x0, y1 - 4), (x1, y1 - 4)], fill=(36, 38, 48), width=3)

            if label:
                draw.text((x0 + 5, y0 + 4), label, font=f_tile, fill=(216, 224, 238))

    # Draw Elevation zone labels on left margin
    zones = [
        (0, 2, "段2\n高台", (196, 174, 228)),
        (4, 6, "段1\n中庭", (152, 184, 226)),
        (7, 9, "段0\n石橋", (222, 194, 132)),
        (10, 11, "段0\n開始", (156, 214, 174)),
    ]
    for y_start, y_end, ztxt, zcol in zones:
        zy0 = TOP_PAD + y_start * TILE + 6
        zy1 = TOP_PAD + (y_end + 1) * TILE - 6
        draw.line([(20, zy0), (20, zy1)], fill=zcol, width=4)
        zmid = (zy0 + zy1) // 2
        lines_z = ztxt.split("\n")
        for li, lstr in enumerate(lines_z):
            draw.text((26, zmid - 16 + li * 16), lstr, font=f_ptag, fill=zcol)

    # Draw route arrows (subtle dashed/colored tactical flow hints)
    def tile_center(tx, ty):
        return LEFT_PAD + tx * TILE + TILE // 2, TOP_PAD + ty * TILE + TILE // 2

    # Main bridge advance arrow
    p1 = tile_center(7, 9)
    p2 = tile_center(7, 7)
    draw.line([p1, p2], fill=(246, 214, 112), width=4)
    draw.polygon([(p2[0], p2[1] - 10), (p2[0] - 8, p2[1] + 4), (p2[0] + 8, p2[1] + 4)], fill=(246, 214, 112))

    # East ladder flank route hint
    f1 = tile_center(11, 5)
    f2 = tile_center(11, 3)
    draw.line([f1, f2], fill=(116, 226, 176), width=3)
    draw.polygon([(f2[0], f2[1] - 9), (f2[0] - 7, f2[1] + 4), (f2[0] + 7, f2[1] + 4)], fill=(116, 226, 176))

    # Prop callout chips (bottom-right of tile)
    for px, py, ptag in PROP_TAGS:
        x0 = LEFT_PAD + px * TILE
        y0 = TOP_PAD + py * TILE
        tw, th = text_size(draw, ptag, f_ptag)
        bx1 = x0 + TILE - 4
        bx0 = bx1 - tw - 8
        by1 = y0 + TILE - 4
        by0 = by1 - th - 5
        draw.rounded_rectangle([bx0, by0, bx1, by1], radius=4, fill=(22, 28, 42), outline=(146, 172, 210), width=1)
        draw.text((bx0 + 4, by0 + 2), ptag, font=f_ptag, fill=(198, 220, 252))

    # Draw Allies (Blue circular tokens)
    for ax, ay, name, sub in ALLIES:
        cx, cy = tile_center(ax, ay)
        r = 30
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(32, 92, 168), outline=(156, 214, 255), width=3)
        nw, _ = text_size(draw, name, f_unit)
        sw, _ = text_size(draw, sub, f_usub)
        draw.text((cx - nw // 2, cy - 15), name, font=f_unit, fill=(255, 255, 255))
        draw.text((cx - sw // 2, cy + 4), sub, font=f_usub, fill=(208, 236, 255))

    # Draw Enemies (Red / Crimson / Boss Gold tokens)
    for ex, ey, name, sub, group in ENEMIES:
        cx, cy = tile_center(ex, ey)
        r = 33 if group == "BOSS" else 29
        if group == "BOSS":
            fill, out = (156, 32, 46), (246, 206, 98)
            bw = 4
        elif group == "A":
            fill, out = (164, 52, 52), (244, 152, 138)
            bw = 3
        elif group == "B":
            fill, out = (142, 46, 72), (236, 146, 178)
            bw = 3
        elif group == "H":
            fill, out = (144, 68, 34), (242, 176, 118)
            bw = 3
        else:
            fill, out = (128, 38, 48), (222, 138, 144)
            bw = 2
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill, outline=out, width=bw)
        nw, _ = text_size(draw, name, f_unit)
        sw, _ = text_size(draw, sub, f_usub)
        draw.text((cx - nw // 2, cy - 15), name, font=f_unit, fill=(255, 255, 255))
        draw.text((cx - sw // 2, cy + 4), sub, font=f_usub, fill=(255, 224, 186))

    # Outer border around map grid
    draw.rectangle([LEFT_PAD, TOP_PAD, LEFT_PAD + GRID_W, TOP_PAD + GRID_H], outline=(214, 178, 98), width=3)

    # ============================================================
    # Right Info Panel
    # ============================================================
    rx = LEFT_PAD + GRID_W + 34
    ry = TOP_PAD
    rw = RIGHT_PANEL_W
    rh = GRID_H
    draw.rounded_rectangle([rx, ry, rx + rw, ry + rh], radius=12, fill=(22, 29, 44), outline=(72, 88, 118), width=2)

    py = ry + 18
    px = rx + 20

    def draw_block(title, lines, accent=(232, 198, 118)):
        nonlocal py
        draw.rounded_rectangle([px, py, px + 6, py + 24], radius=2, fill=accent)
        draw.text((px + 14, py + 1), title, font=f_hdr, fill=accent)
        py += 32
        for head, body in lines:
            if head:
                prefix = f"・{head}："
                hw, _ = text_size(draw, prefix, f_bbold)
                max_w = rw - 54 - hw
                bw, _ = text_size(draw, body, f_body)
                if bw <= max_w:
                    draw.text((px + 10, py), prefix, font=f_bbold, fill=(238, 242, 248))
                    draw.text((px + 10 + hw, py), body, font=f_body, fill=(186, 198, 220))
                    py += 23
                else:
                    draw.text((px + 10, py), f"・{head}", font=f_bbold, fill=(238, 242, 248))
                    py += 21
                    cur = ""
                    for ch in body:
                        tw, _ = text_size(draw, cur + ch, f_body)
                        if tw > rw - 62 and cur:
                            draw.text((px + 24, py), cur, font=f_body, fill=(186, 198, 220))
                            py += 21
                            cur = ch
                        else:
                            cur += ch
                    if cur:
                        draw.text((px + 24, py), cur, font=f_body, fill=(186, 198, 220))
                        py += 22
            else:
                draw.text((px + 10, py), body, font=f_body, fill=(186, 198, 220))
                py += 22
        py += 14
        draw.line([(px, py - 6), (rx + rw - 20, py - 6)], fill=(48, 60, 84), width=1)

    draw_block(
        "1. この1マップで体験する全コア要素",
        [
            ("三すくみ＆ブレイク", "橋出口のA小隊（斧/剣/槍）で反撃封じ突破を体感"),
            ("重装ブレイク無効", "階段下の重装槍はブレイク不可 → 魔道士や戦技で崩す"),
            ("高低差（段0/1/2）", "西高台の敵弓兵は射程2-3（+1ダメ/+10命中）で中庭を牽制"),
            ("2ルート攻略", "正面階段の力押し vs 東ハシゴ（#06）で城壁へ登る奇襲"),
            ("小隊連動AI", "A小隊(3体)・B小隊(3体)が連動。1体釣ると連携攻撃"),
            ("ボス3枚シールド", "砦玉座の章ボスは盾×3＆奥義1ターン前予告（全破壊で中断）"),
        ],
        (232, 198, 118),
    )

    draw_block(
        "2. 格納済み 17 個の 3D パーツ配置（すべて本番流用）",
        [
            ("石橋＆谷川", "#08 橋脚アーチ / #09 無傷欄干 / #10 崩れ欄干 / #11 川岩 / #01 街灯"),
            ("中庭の戦場", "#07 石柱(回避+20) / #02 破壊可能バリケード / #21 補給荷車"),
            ("城壁＆高台", "#04 砦の門 / #13 円筒隅塔 / #14 斜め控え壁 / #12 崖パネル"),
            ("戦術ギミック", "#06 ハシゴ(東迂回) / #03 宝箱(東高台) / #20 赤大軍旗 / #05 かがり火"),
            ("手前額縁", "#16 枯れ枝(左下隅) / #17 崩れ壁角(右下隅・次バッチ)"),
        ],
        (132, 198, 242),
    )

    draw_block(
        "3. 敵 11 体の AI タイプ＆戦術配置（仮・JSONで即変更可）",
        [
            ("前衛 A小隊 (3体)", "小隊連動型：斧(6,6)・剣(8,6)・槍隊長(7,5)。橋の出口で三すくみ＆ブレイク実践"),
            ("中庭 B小隊 (3体)", "小隊連動型：重装槍(7,4/ブレイク無効)・剣(5,4)・斧(9,4)。階段＆東柵ルート防衛"),
            ("高台射撃 H (2体)", "防衛型：西弓兵(4,2/射程2-3)・東魔道士(10,2)。段2から中庭を制圧・ハシゴ奪取が鍵"),
            ("ボス決戦隊 (3体)", "陣形維持型：章ボス(7,1/盾×3＆1T予告奥義)・護衛槍(6,1)・護衛杖(8,1/回復)"),
            ("増援 (任意設定)", "中庭侵入後に敵将セリフ予兆→翌ターン出現（即行動なし・脚本次第でON/OFF）"),
        ],
        (242, 138, 138),
    )

    draw_block(
        "4. ストーリー連動（チャッピー脚本との分離設計）",
        [
            ("完全データ駆動", "敵の名前・所属国・兵種・セリフ・宝箱の中身・増援は JSON で1分差し替え可能"),
            ("捨て作業ゼロ", "Claude Code（3Dジオラマ）と Codex（コアバトル）が同じ 15×12 座標系を共有して並行稼働できる！"),
        ],
        (136, 222, 168),
    )

    # Bottom footer legend
    fy = TOP_PAD + GRID_H + 26
    draw.text(
        (LEFT_PAD, fy),
        "凡例： 青丸＝自軍初期6人（暫定編成）  ｜  赤丸＝敵小隊A/B・高台射撃（H）・護衛（G）  ｜  金枠赤丸＝章ボス（シールド3枚）  ｜  #番号＝配置済み3Dプロップ",
        font=f_sub,
        fill=(186, 198, 220),
    )
    draw.text(
        (LEFT_PAD, fy + 26),
        "※ ストーリー確定後、ch01_twilight_bridge.json の敵陣営・セリフ・増援・報酬をそのまま上書き調整する前提の共通基準マップ",
        font=f_tile,
        fill=(138, 152, 178),
    )

    out_paths = [
        r"D:\alveria-tactics\docs\ch01_tactical_map_v1.png",
        r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f\ch01_tactical_map_v1.png",
    ]
    for p in out_paths:
        os.makedirs(os.path.dirname(p), exist_ok=True)
        img.save(p, "PNG", optimize=True)
        print(f"Saved: {p} ({os.path.getsize(p):,} bytes)")
    print(f"Right panel final y={py} vs panel bottom={ry + rh}")


if __name__ == "__main__":
    main()
