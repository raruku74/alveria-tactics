# -*- coding: utf-8 -*-
"""
Alveria Tactics - Class Tree v2 High-Resolution Diagram Renderer
Updates in v2:
  - 傭兵 2分岐: 勇者→英雄 / レンジャー(歩兵・剣弓・森/山岳◎)→遊撃将
  - 騎馬系統拡充: ソシアルナイト 3分岐(パラディン/グレートナイト/ボウナイト)を直接表示
  - 軽騎兵 → 遊牧騎兵 → 大草原の騎将（アルタン草原連合・高速騎射）を追加
  - 重装・弓系統から騎馬系統への交差昇格を明記して重複ボックスを解消
  - 独自・特殊系統を右列へ移動し、下部を全幅4カラムの設計方針パネルに整理

Outputs:
  - D:/alveria-tactics/docs/alveria_class_tree_v2.png
  - C:/Users/81808/.gemini/antigravity/brain/db988078-8e5b-4d8b-bb03-c0eb186e2b4f/alveria_class_tree_v2.png
"""

import os
from PIL import Image, ImageDraw, ImageFont

# ============================================================
# Canvas & Palette (Octopath / Triangle Strategy Dark Antique)
# ============================================================
W = 3200
H = 2530

BG_TOP = (13, 18, 28)
BG_BOT = (20, 26, 40)

CARD_BG = (23, 31, 47)
CARD_BORDER = (58, 72, 98)
CARD_HEADER_BG = (30, 40, 60)

GOLD_BRIGHT = (232, 198, 118)
GOLD_MID = (196, 160, 86)
GOLD_DIM = (118, 98, 58)

TEXT_WHITE = (242, 244, 248)
TEXT_SUB = (182, 193, 212)
TEXT_MUTED = (136, 149, 172)

# Tier box styles (fill, border, border_width)
TIER_STYLE = {
    1: ((32, 43, 64), (92, 112, 146), 2),
    2: ((37, 49, 73), (132, 158, 198), 2),
    3: ((46, 46, 62), (214, 178, 98), 2),
    "special": ((48, 39, 58), (206, 152, 224), 2),
}

# Tag badge colors (bg, text, border)
TAG_STYLES = {
    "独自": ((124, 62, 24), (255, 224, 176), (218, 134, 64)),
    "和風": ((132, 36, 46), (255, 214, 214), (218, 92, 98)),
    "女限定": ((118, 42, 92), (255, 210, 240), (206, 108, 172)),
    "重装": ((52, 74, 96), (206, 232, 255), (112, 156, 196)),
    "騎馬": ((34, 86, 68), (196, 248, 226), (88, 184, 146)),
    "飛行": ((32, 78, 112), (196, 236, 255), (86, 176, 232)),
    "暗器": ((74, 44, 108), (228, 206, 255), (154, 108, 210)),
    "隠し": ((96, 74, 24), (255, 236, 168), (222, 182, 78)),
    "特殊": ((92, 46, 106), (244, 212, 255), (188, 116, 210)),
    "水戦": ((28, 76, 98), (192, 242, 255), (76, 174, 204)),
    "採用": ((42, 86, 52), (204, 248, 212), (98, 188, 116)),
    "遊撃": ((58, 92, 44), (216, 248, 196), (126, 188, 94)),
    "仮": ((70, 74, 86), (216, 222, 232), (132, 138, 154)),
}

# Fonts
FONT_SERIF_BOLD = r"C:\Windows\Fonts\yumindb.ttf"
FONT_GOTH_BOLD = r"C:\Windows\Fonts\BIZ-UDGothicB.ttc"
FONT_GOTH_REG = r"C:\Windows\Fonts\BIZ-UDGothicR.ttc"


def load_fonts():
    return {
        "title": ImageFont.truetype(FONT_SERIF_BOLD, 44),
        "subtitle": ImageFont.truetype(FONT_GOTH_REG, 19),
        "tier_hdr": ImageFont.truetype(FONT_GOTH_BOLD, 20),
        "tier_sub": ImageFont.truetype(FONT_GOTH_REG, 15),
        "cat_hdr": ImageFont.truetype(FONT_GOTH_BOLD, 21),
        "cat_note": ImageFont.truetype(FONT_GOTH_REG, 15),
        "cls_name": ImageFont.truetype(FONT_GOTH_BOLD, 22),
        "cls_sub": ImageFont.truetype(FONT_GOTH_REG, 15),
        "tag": ImageFont.truetype(FONT_GOTH_BOLD, 13),
        "cross": ImageFont.truetype(FONT_GOTH_BOLD, 13),
        "legend_body": ImageFont.truetype(FONT_GOTH_REG, 15),
        "legend_bold": ImageFont.truetype(FONT_GOTH_BOLD, 16),
    }


def make_gradient_bg(w, h, top_rgb, bot_rgb):
    img = Image.new("RGB", (w, h), top_rgb)
    draw = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(top_rgb[0] + (bot_rgb[0] - top_rgb[0]) * t)
        g = int(top_rgb[1] + (bot_rgb[1] - top_rgb[1]) * t)
        b = int(top_rgb[2] + (bot_rgb[2] - top_rgb[2]) * t)
        draw.line([(0, y), (w, y)], fill=(r, g, b))
    return img


def text_size(draw, text, font):
    bbox = draw.textbbox((0, 0), text, font=font)
    return bbox[2] - bbox[0], bbox[3] - bbox[1]


def draw_tag(draw, x_right, y_center, label, font):
    bg, fg, border = TAG_STYLES.get(label, ((60, 68, 84), TEXT_WHITE, (120, 132, 156)))
    tw, th = text_size(draw, label, font)
    pad_x = 8
    pad_y = 4
    w = tw + pad_x * 2
    h = th + pad_y * 2
    x0 = x_right - w
    y0 = y_center - h // 2
    draw.rounded_rectangle([x0, y0, x_right, y0 + h], radius=6, fill=bg, outline=border, width=1)
    draw.text((x0 + pad_x, y0 + pad_y - 1), label, font=font, fill=fg)
    return x0 - 6


def draw_arrowhead(draw, x, y, color, size=7):
    pts = [(x, y), (x - size - 2, y - size + 1), (x - size - 2, y + size - 1)]
    draw.polygon(pts, fill=color)


def draw_connector(draw, x1, y1, x2, y2, color=(150, 172, 206), width=2):
    mid_x = int(x1 + (x2 - x1) * 0.48)
    if abs(y1 - y2) <= 2:
        draw.line([(x1, y1), (x2 - 6, y2)], fill=color, width=width)
    else:
        draw.line([(x1, y1), (mid_x, y1)], fill=color, width=width)
        draw.line([(mid_x, y1), (mid_x, y2)], fill=color, width=width)
        draw.line([(mid_x, y2), (x2 - 6, y2)], fill=color, width=width)
    draw_arrowhead(draw, x2, y2, color, size=7)


def draw_node(draw, fonts, x, y, w, h, node, tier, warnings):
    fill, border, bw = TIER_STYLE[tier]
    draw.rounded_rectangle([x + 2, y + 3, x + w + 2, y + h + 3], radius=9, fill=(8, 11, 18))
    draw.rounded_rectangle([x, y, x + w, y + h], radius=9, fill=fill, outline=border, width=bw)

    if tier == 3:
        draw.line([(x + 10, y + 2), (x + w - 10, y + 2)], fill=(240, 212, 134), width=1)

    name = node["name"]
    sub = node.get("sub", "")
    tags = node.get("tags", [])
    cross = node.get("cross", "")

    tag_x_right = x + w - 10
    top_row_y = y + 23
    for tg in reversed(tags):
        tag_x_right = draw_tag(draw, tag_x_right, top_row_y, tg, fonts["tag"])

    name_x = x + 13
    nw, _ = text_size(draw, name, fonts["cls_name"])
    avail_name_w = (tag_x_right - name_x) - 4
    if nw > avail_name_w:
        warnings.append(f"OVERFLOW NAME: '{name}' ({nw}px > {avail_name_w}px)")
    draw.text((name_x, y + 11), name, font=fonts["cls_name"], fill=TEXT_WHITE)

    sub_y = y + 44
    sw, _ = text_size(draw, sub, fonts["cls_sub"])
    if cross:
        cw, ch = text_size(draw, cross, fonts["cross"])
        pill_pad_x = 7
        pill_w = cw + pill_pad_x * 2
        pill_h = ch + 6
        px1 = x + w - 10
        px0 = px1 - pill_w
        py0 = sub_y - 2
        draw.rounded_rectangle(
            [px0, py0, px1, py0 + pill_h],
            radius=5,
            fill=(26, 36, 54),
            outline=(116, 146, 192),
            width=1,
        )
        draw.text((px0 + pill_pad_x, py0 + 2), cross, font=fonts["cross"], fill=(180, 212, 255))
        avail_sub_w = (px0 - name_x) - 6
    else:
        avail_sub_w = (x + w - 12) - name_x

    if sw > avail_sub_w:
        warnings.append(f"OVERFLOW SUB: '{name}' -> '{sub}' ({sw}px > {avail_sub_w}px)")
    draw.text((name_x, sub_y), sub, font=fonts["cls_sub"], fill=TEXT_SUB)


# ============================================================
# Tree Data Specification (v2)
# ============================================================

LEFT_SECTIONS = [
    {
        "title": "主人公専用系統",
        "note": "物語展開に連動（仮名称）",
        "accent": (224, 184, 86),
        "rows": [
            {
                "t1": {"name": "ロード", "sub": "剣・指揮（軍旗スキル）", "tags": ["仮"]},
                "t2": {"name": "マスターロード", "sub": "剣・槍（または理）", "tags": ["仮"]},
                "t3": {"name": "覇王 ／ 聖王", "sub": "物語ルートにより覚醒", "tags": ["仮"]},
            },
        ],
    },
    {
        "title": "剣・歩兵系統",
        "note": "剣士2分岐（純剣/魔法剣）＋傭兵2分岐（勇者/歩兵レンジャー）",
        "accent": (214, 86, 86),
        "merge_t1": [(0, 1), (2, 3)],
        "rows": [
            {
                "t1": {"name": "剣士", "sub": "剣・高技速・回避型"},
                "t2": {"name": "ソードマスター", "sub": "剣・必殺補正・回避盾"},
                "t3": {"name": "剣聖", "sub": "剣A・極限の連撃と必殺"},
            },
            {
                "t1": None,
                "t2": {"name": "魔法剣士", "sub": "剣・理（物魔両用）", "tags": ["独自"], "cross": "＋魔道士からも"},
                "t3": {"name": "魔剣士", "sub": "剣B＋理B・属性斬撃", "tags": ["独自", "隠し"]},
            },
            {
                "t1": {"name": "傭兵", "sub": "剣・力と耐久の安定前衛"},
                "t2": {"name": "勇者", "sub": "剣・斧・攻守万能の要"},
                "t3": {"name": "英雄", "sub": "剣B＋斧C・継戦と突破"},
            },
            {
                "t1": None,
                "t2": {"name": "レンジャー", "sub": "歩兵・剣/弓・森/山岳◎", "tags": ["遊撃"]},
                "t3": {"name": "遊撃将", "sub": "剣B＋弓B・悪路機動戦", "tags": ["遊撃"]},
            },
        ],
    },
    {
        "title": "槍・斧・海賊系統",
        "note": "方陣スキル吸収／海賊は浅瀬・水戦マップで躍動",
        "accent": (212, 132, 68),
        "merge_t1": [(1, 2)],
        "rows": [
            {
                "t1": {"name": "ソルジャー", "sub": "槍・隊列維持の歩兵"},
                "t2": {"name": "ハルバーディア", "sub": "槍・騎馬特効/方陣スキル"},
                "t3": {"name": "聖槍使い", "sub": "槍A・対騎馬＆高技制圧"},
            },
            {
                "t1": {"name": "戦士", "sub": "斧・高HP＆高火力"},
                "t2": {"name": "ウォーリア", "sub": "斧・弓・万能火力"},
                "t3": {"name": "斧雄士", "sub": "斧A・圧倒的物理破壊"},
            },
            {
                "t1": None,
                "t2": {"name": "バーサーカー", "sub": "斧・超高必殺", "cross": "＋海賊からも"},
                "t3": {"name": "ウォーマスター", "sub": "斧・格闘・近接火力の頂点", "cross": "←格闘からも合流"},
            },
            {
                "t1": {"name": "海賊", "sub": "斧・浅瀬/水辺移動◎", "tags": ["水戦"]},
                "t2": {"name": "海兵", "sub": "斧・船上/水辺戦闘強化", "tags": ["水戦"]},
                "t3": {"name": "海戦将", "sub": "斧A・制海指揮＆急襲", "tags": ["水戦"]},
            },
        ],
    },
    {
        "title": "重装系統（ブレイク無効）",
        "note": "通常ブレイク無効・前線壁役／大盾兵を上級分岐に配置",
        "accent": (112, 158, 206),
        "merge_t1": [(0, 1)],
        "rows": [
            {
                "t1": {"name": "アーマーナイト", "sub": "槍・斧・高守備壁役", "tags": ["重装"]},
                "t2": {"name": "ジェネラル", "sub": "槍・斧・重装の要塞", "tags": ["重装"]},
                "t3": {"name": "将帥（マーシャル）", "sub": "槍・斧・鉄壁＆指揮", "tags": ["重装"]},
            },
            {
                "t1": None,
                "t2": {"name": "大盾兵", "sub": "槍・大盾展開（後方防護）", "tags": ["独自", "重装"]},
                "t3": {"name": "城塞騎士", "sub": "槍・鉄壁陣＆範囲庇護", "tags": ["独自", "重装"]},
            },
        ],
        "footer_note": "※ アーマーナイトからは騎馬系統の「グレートナイト → 重装騎将」（硬い重装騎馬型）へ交差昇格可",
    },
    {
        "title": "騎馬系統（再移動：最大2マス）",
        "note": "ソシアル3分岐で育成幅を確保＋草原の軽騎兵ラインを追加",
        "accent": (84, 184, 140),
        "merge_t1": [(0, 2)],
        "rows": [
            {
                "t1": {"name": "ソシアルナイト", "sub": "剣・槍・高機動主力", "tags": ["騎馬"]},
                "t2": {"name": "パラディン", "sub": "剣・槍・正統派万能騎士", "tags": ["騎馬"]},
                "t3": {"name": "ゴールドナイト", "sub": "槍B＋剣C・機動力と制圧", "tags": ["騎馬"]},
            },
            {
                "t1": None,
                "t2": {"name": "グレートナイト", "sub": "剣槍斧・重装騎馬", "tags": ["重装", "騎馬"], "cross": "＋アーマーからも"},
                "t3": {"name": "重装騎将", "sub": "剣槍斧・突破＆再移動2", "tags": ["重装", "騎馬"]},
            },
            {
                "t1": None,
                "t2": {"name": "ボウナイト", "sub": "弓・剣・バランス型", "tags": ["騎馬"], "cross": "＋アーチャーからも"},
                "t3": {"name": "白銀騎将", "sub": "弓B＋剣C・騎士遊撃射撃", "tags": ["騎馬"]},
            },
            {
                "t1": {"name": "軽騎兵", "sub": "弓・高速軽装（草原系）", "tags": ["騎馬", "採用"]},
                "t2": {"name": "遊牧騎兵", "sub": "弓・剣・平原/荒地高速", "tags": ["騎馬", "採用"]},
                "t3": {"name": "大草原の騎将", "sub": "弓A・超速騎射＆回避特化", "tags": ["騎馬", "採用"]},
            },
        ],
    },
    {
        "title": "飛行系統（地形無視／弓・風特効／屋内制限）",
        "note": "段差・川を無視し高台制圧／グリフォンは制作コスト面で見送り",
        "accent": (82, 174, 232),
        "merge_t1": [(0, 1), (2, 3)],
        "rows": [
            {
                "t1": {"name": "ペガサスナイト", "sub": "槍・高魔防・高速飛行", "tags": ["女限定", "飛行"]},
                "t2": {"name": "ファルコンナイト", "sub": "槍・杖・対魔＆救出", "tags": ["女限定", "飛行"]},
                "t3": {"name": "神天馬騎士", "sub": "槍・杖・神速の空戦エース", "tags": ["女限定", "飛行"]},
            },
            {
                "t1": None,
                "t2": {"name": "ダークペガサス", "sub": "槍・理・飛行魔法攻撃", "tags": ["女限定", "飛行"]},
                "t3": {"name": "夜天騎士", "sub": "槍・理・高速魔法奇襲", "tags": ["女限定", "飛行"]},
            },
            {
                "t1": {"name": "ドラゴンナイト", "sub": "斧・高火力＆物理耐久", "tags": ["飛行"]},
                "t2": {"name": "ドラゴンマスター", "sub": "斧・槍・最強の空戦突破", "tags": ["飛行"]},
                "t3": {"name": "神竜騎士", "sub": "斧A・槍B・空の覇者", "tags": ["飛行"]},
            },
            {
                "t1": None,
                "t2": {"name": "レヴナントナイト", "sub": "斧・魔法・物魔両用飛行", "tags": ["飛行"]},
                "t3": {"name": "黒翼騎士", "sub": "斧・理/闇・魔竜の急襲", "tags": ["飛行"]},
            },
        ],
    },
]

RIGHT_SECTIONS = [
    {
        "title": "弓・弩系統（高台で最大射程+1）",
        "note": "純弓・重弩＋騎馬弓への交差で3種の遠距離運用を差別化",
        "accent": (144, 186, 88),
        "merge_t1": [(0, 1)],
        "rows": [
            {
                "t1": {"name": "アーチャー", "sub": "弓・高台ボーナス+1射程"},
                "t2": {"name": "スナイパー", "sub": "弓・射程+1・高命中必殺"},
                "t3": {"name": "神射手", "sub": "弓A・超長距離精密狙撃"},
            },
            {
                "t1": None,
                "t2": {"name": "城塞弩兵", "sub": "重弩・貫通/追撃不可/照準", "tags": ["独自"]},
                "t3": {"name": "重弩将", "sub": "重弩A・重装粉砕の固定砲台", "tags": ["独自"]},
            },
        ],
        "footer_note": "※ アーチャーからは騎馬系統の「ボウナイト → 白銀騎将」（弓特化の機動射撃型）へ交差昇格可",
    },
    {
        "title": "盗賊・格闘系統",
        "note": "潜入・開錠の盗賊＋投げ/位置入替の格闘系（1モーション増で採用）",
        "accent": (166, 114, 212),
        "merge_t1": [(0, 1), (2, 3)],
        "rows": [
            {
                "t1": {"name": "盗賊", "sub": "剣・鍵開け・索敵・高機動力"},
                "t2": {"name": "ローグ", "sub": "剣・鍵消費なし開錠・盗む"},
                "t3": {"name": "密偵", "sub": "剣・潜入/罠解除/視界制圧"},
            },
            {
                "t1": None,
                "t2": {"name": "アサシン ／ トリックスター", "sub": "高必殺暗殺 ／ 剣＋杖の撹乱"},
                "t3": {"name": "影刃（ファントム）", "sub": "剣A・隠密一撃＆戦場撹乱"},
            },
            {
                "t1": {"name": "格闘士", "sub": "籠手・投げ/位置入替", "tags": ["採用"]},
                "t2": {"name": "グラップラー", "sub": "籠手・連撃＆体勢崩し", "tags": ["採用"]},
                "t3": {"name": "ウォーマスター", "sub": "斧・格闘・最強の近接覇者", "cross": "←戦士からも合流"},
            },
            {
                "t1": None,
                "t2": {"name": "モンク", "sub": "籠手・杖・回避盾＆癒し", "tags": ["採用"]},
                "t3": {"name": "マスターモンク", "sub": "籠手・杖・光・攻防回復", "tags": ["採用"]},
            },
        ],
    },
    {
        "title": "魔法・回復系統（キャラ別属性適性 ／ 光・闇は同一キャラ排他）",
        "note": "理（炎・風・雷＋氷／土は不採用）と光・闇の3すくみ／魔道士はクラス統合",
        "accent": (118, 134, 232),
        "merge_t1": [(0, 1), (3, 4)],
        "rows": [
            {
                "t1": {"name": "魔道士", "sub": "理（炎風雷＋氷：キャラ適性）"},
                "t2": {"name": "賢者", "sub": "理・杖・魔法攻撃と回復"},
                "t3": {"name": "大賢者", "sub": "S級理魔法・最高峰魔導"},
            },
            {
                "t1": None,
                "t2": {"name": "マージナイト", "sub": "理・再移動2の機動魔導", "tags": ["騎馬"]},
                "t3": {"name": "ダークナイト", "sub": "理/闇・剣槍・魔導騎将", "tags": ["騎馬"]},
            },
            {
                "t1": {"name": "ダークマージ", "sub": "闇・デバフ/吸収（光と排他）"},
                "t2": {"name": "ソーサラー", "sub": "闇・高火力＆呪術弱体"},
                "t3": {"name": "ドルイド", "sub": "S級闇魔法・戦場支配"},
            },
            {
                "t1": {"name": "僧侶 ／ シスター", "sub": "杖・回復と状態異常治療"},
                "t2": {"name": "ビショップ", "sub": "杖・光・魔物特効（闇と排他）"},
                "t3": {"name": "聖者", "sub": "S級光魔法・最高峰の癒し"},
            },
            {
                "t1": None,
                "t2": {"name": "バトルモンク", "sub": "杖・斧・前線で戦う聖職者"},
                "t3": {"name": "聖戦士", "sub": "杖・斧・前衛維持＆自己回復"},
            },
            {
                "t1": {"name": "トルバドール", "sub": "杖・騎馬回復＆救出", "tags": ["騎馬"]},
                "t2": {"name": "ヴァルキリー", "sub": "杖・光/理・高魔防騎馬", "tags": ["騎馬"]},
                "t3": {"name": "ホーリーナイト", "sub": "杖・光・聖なる機動支援", "tags": ["騎馬"]},
            },
        ],
        "footer_note": "※ 魔道士からは剣・歩兵系統の「魔法剣士 → 魔剣士（隠し最上級）」への交差昇格ルートあり",
    },
    {
        "title": "独自・特殊系統（工兵＆踊り子）",
        "note": "マップ地形介入・耐久修理の工兵＋再行動の踊り子",
        "accent": (218, 152, 72),
        "merge_t1": [(0, 1)],
        "rows": [
            {
                "t1": {"name": "工兵", "sub": "柵/ハシゴ設置・応急修理", "tags": ["独自"]},
                "t2": {"name": "築城兵", "sub": "防壁・仮橋で進路制御", "tags": ["独自"]},
                "t3": {"name": "築城技師長", "sub": "堅牢陣地＆広域防衛構築", "tags": ["独自"]},
            },
            {
                "t1": None,
                "t2": {"name": "攻城兵", "sub": "城門/障害物破壊・破城", "tags": ["独自"]},
                "t3": {"name": "攻城技師長", "sub": "大破城＆対重装破壊戦技", "tags": ["独自"]},
            },
            {
                "special_wide": {
                    "name": "踊り子（特殊職・Lv1〜50通し ／ クラスチェンジなし）",
                    "sub": "剣（護身）・行動済み味方を再行動させる唯一無二の戦術サポーター（戦況の要）",
                    "tags": ["特殊"],
                }
            },
        ],
    },
    {
        "title": "和風系統（瑞凪自治領・FE if ベース）",
        "note": "刀・薙刀・和弓・独立武器「暗器（射程1-2・デバフ）」を運用",
        "accent": (208, 78, 86),
        "rows": [
            {
                "t1": {"name": "侍", "sub": "刀・高速＆回避寄り剣士", "tags": ["和風"]},
                "t2": {"name": "剣豪 ／ 兵法者", "sub": "刀極め ／ 刀・薙刀・和弓", "tags": ["和風"]},
                "t3": {"name": "剣聖（和装）", "sub": "刀A・居合と連撃の極み", "tags": ["和風"]},
            },
            {
                "t1": {"name": "薙刀武者", "sub": "薙刀・守備＆魔防寄り槍兵", "tags": ["和風"]},
                "t2": {"name": "婆娑羅", "sub": "薙刀・術・物魔両用武者", "tags": ["和風"]},
                "t3": {"name": "槍聖（和装）", "sub": "薙刀A・盤石の迎撃陣", "tags": ["和風"]},
            },
            {
                "t1": {"name": "和弓兵", "sub": "和弓・高命中＆対飛行射撃", "tags": ["和風"]},
                "t2": {"name": "弓武者", "sub": "和弓・高台狙撃＆先制射撃", "tags": ["和風"]},
                "t3": {"name": "弓聖（和装）", "sub": "和弓A・百発百中の神技", "tags": ["和風"]},
            },
            {
                "t1": {"name": "水軍武者", "sub": "刀/薙刀・接舷＆水辺特化", "tags": ["和風", "水戦"]},
                "t2": {"name": "水軍組頭", "sub": "海戦指揮・浅瀬高速移動", "tags": ["和風", "水戦"]},
                "t3": {"name": "水軍大将", "sub": "瀬戸の覇者・水戦無双", "tags": ["和風", "水戦"]},
            },
            {
                "t1": {"name": "忍び（潮影衆）", "sub": "暗器（射程1-2・デバフ）", "tags": ["和風", "暗器"]},
                "t2": {"name": "上忍 ／ 遠見衆", "sub": "暗器・刀 ／ 暗器・和弓", "tags": ["和風", "暗器"]},
                "t3": {"name": "影頭領", "sub": "暗器A・隠密弱体＆暗殺", "tags": ["和風", "暗器"]},
            },
        ],
    },
]


def draw_section(draw, fonts, x, y, width, sec, warnings):
    pad_x = 20
    pad_top = 12
    pad_bot = 14
    hdr_h = 38
    row_h = 74
    row_gap = 10
    footer_h = 26 if sec.get("footer_note") else 0

    rows = sec["rows"]
    n_rows = len(rows)
    body_h = n_rows * row_h + max(0, n_rows - 1) * row_gap
    total_h = hdr_h + pad_top + body_h + footer_h + pad_bot

    draw.rounded_rectangle(
        [x, y, x + width, y + total_h],
        radius=12,
        fill=CARD_BG,
        outline=CARD_BORDER,
        width=2,
    )
    draw.rounded_rectangle(
        [x + 1, y + 1, x + width - 1, y + hdr_h],
        radius=11,
        fill=CARD_HEADER_BG,
    )
    draw.rectangle([x + 1, y + hdr_h - 10, x + width - 1, y + hdr_h], fill=CARD_HEADER_BG)
    draw.line([(x + 2, y + hdr_h), (x + width - 2, y + hdr_h)], fill=(52, 66, 92), width=1)

    accent = sec["accent"]
    draw.rounded_rectangle([x + 8, y + 8, x + 15, y + hdr_h - 8], radius=3, fill=accent)

    draw.text((x + 25, y + 8), sec["title"], font=fonts["cat_hdr"], fill=TEXT_WHITE)
    note = sec.get("note", "")
    if note:
        nw, _ = text_size(draw, note, fonts["cat_note"])
        draw.text((x + width - 18 - nw, y + 12), note, font=fonts["cat_note"], fill=TEXT_MUTED)

    inner_x = x + pad_x
    inner_w = width - pad_x * 2
    gap_x = 104
    col_w = (inner_w - gap_x * 2) // 3
    col1_x = inner_x
    col2_x = col1_x + col_w + gap_x
    col3_x = col2_x + col_w + gap_x

    body_y = y + hdr_h + pad_top

    merge_ranges = sec.get("merge_t1", [])
    merged_children = set()
    merge_start_to_end = {}
    for s_idx, e_idx in merge_ranges:
        merge_start_to_end[s_idx] = e_idx
        for idx in range(s_idx + 1, e_idx + 1):
            merged_children.add(idx)

    row_top = [body_y + i * (row_h + row_gap) for i in range(n_rows)]
    row_mid = [rt + row_h // 2 for rt in row_top]

    conn_color = (146, 170, 208)
    for i, row in enumerate(rows):
        if "special_wide" in row:
            continue
        if i in merge_start_to_end:
            e_idx = merge_start_to_end[i]
            t1_mid_y = (row_mid[i] + row_mid[e_idx]) // 2
            for target_i in range(i, e_idx + 1):
                draw_connector(draw, col1_x + col_w, t1_mid_y, col2_x, row_mid[target_i], conn_color)
        elif i not in merged_children and row.get("t1") is not None:
            draw_connector(draw, col1_x + col_w, row_mid[i], col2_x, row_mid[i], conn_color)

        if row.get("t2") is not None and row.get("t3") is not None:
            draw_connector(draw, col2_x + col_w, row_mid[i], col3_x, row_mid[i], GOLD_MID)

    for i, row in enumerate(rows):
        if "special_wide" in row:
            draw_node(
                draw,
                fonts,
                col1_x,
                row_top[i],
                inner_w,
                row_h,
                row["special_wide"],
                "special",
                warnings,
            )
            continue

        if i in merge_start_to_end:
            e_idx = merge_start_to_end[i]
            t1_mid_y = (row_mid[i] + row_mid[e_idx]) // 2
            t1_y = t1_mid_y - row_h // 2
            draw_node(draw, fonts, col1_x, t1_y, col_w, row_h, row["t1"], 1, warnings)
        elif i not in merged_children and row.get("t1") is not None:
            draw_node(draw, fonts, col1_x, row_top[i], col_w, row_h, row["t1"], 1, warnings)

        if row.get("t2") is not None:
            draw_node(draw, fonts, col2_x, row_top[i], col_w, row_h, row["t2"], 2, warnings)

        if row.get("t3") is not None:
            draw_node(draw, fonts, col3_x, row_top[i], col_w, row_h, row["t3"], 3, warnings)

    if sec.get("footer_note"):
        fy = body_y + body_h + 7
        draw.text((inner_x + 4, fy), sec["footer_note"], font=fonts["cat_note"], fill=(176, 206, 242))

    return y + total_h


def draw_tier_header_bar(draw, fonts, x, y, width):
    pad_x = 20
    inner_x = x + pad_x
    inner_w = width - pad_x * 2
    gap_x = 104
    col_w = (inner_w - gap_x * 2) // 3
    h = 44

    headers = [
        (inner_x, "初級職", "Lv1〜 ／ 基本ロール", (52, 68, 96), (112, 138, 178)),
        (inner_x + col_w + gap_x, "上級職", "Lv15〜20 任意昇格（古典FE式）", (58, 76, 110), (144, 176, 222)),
        (inner_x + (col_w + gap_x) * 2, "最上級職", "Lv30〜 希少印・少数エース覚醒", (74, 64, 42), GOLD_BRIGHT),
    ]
    for cx, main, sub, bg, border in headers:
        draw.rounded_rectangle([cx, y, cx + col_w, y + h], radius=8, fill=bg, outline=border, width=2)
        mw, _ = text_size(draw, main, fonts["tier_hdr"])
        draw.text((cx + 14, y + 11), main, font=fonts["tier_hdr"], fill=TEXT_WHITE)
        draw.text((cx + 14 + mw + 12, y + 15), sub, font=fonts["tier_sub"], fill=(226, 232, 242))

    for idx in range(2):
        ax1 = inner_x + col_w + idx * (col_w + gap_x) + 16
        ax2 = ax1 + gap_x - 32
        ay = y + h // 2
        draw.line([(ax1, ay), (ax2 - 6, ay)], fill=GOLD_MID, width=3)
        draw_arrowhead(draw, ax2, ay, GOLD_MID, size=8)


def draw_wide_notes_panel(draw, fonts, x, y, width, height):
    draw.rounded_rectangle(
        [x, y, x + width, y + height],
        radius=12,
        fill=(26, 33, 49),
        outline=GOLD_MID,
        width=2,
    )
    hdr_h = 38
    draw.rounded_rectangle([x + 1, y + 1, x + width - 1, y + hdr_h], radius=11, fill=(44, 42, 54))
    draw.rectangle([x + 1, y + hdr_h - 10, x + width - 1, y + hdr_h], fill=(44, 42, 54))
    draw.line([(x + 2, y + hdr_h), (x + width - 2, y + hdr_h)], fill=GOLD_DIM, width=1)
    draw.rounded_rectangle([x + 8, y + 8, x + 15, y + hdr_h - 8], radius=3, fill=GOLD_BRIGHT)
    draw.text(
        (x + 25, y + 8),
        "設計方針・v2 更新ポイント＆スプライト仕様メモ（承認前・調整可能）",
        font=fonts["cat_hdr"],
        fill=GOLD_BRIGHT,
    )

    cols = [
        (
            "昇格ルール（古典FE式）",
            "上級職は Lv15〜20 いつでも任意昇格（即戦力化 vs Lv20粘り）。最上級職は Lv30〜＋希少印で少数エースが覚醒（最終章 Lv35〜40 想定）。",
        ),
        (
            "v2 の主な拡充（モーション増ゼロ）",
            "傭兵に歩兵レンジャー（森・山岳◎）、騎馬にソシアル3分岐＆草原の軽騎兵ラインを追加。ソシアル経由の速いグレートナイト等、育成幅を強化。",
        ),
        (
            "魔法ルール ＆ スプライト14系統",
            "魔道士はクラス統合＋キャラ別属性適性（氷採用・土不採用／光と闇は同一キャラ排他）。64×64px 基準で14ベースモーション系統に適合。",
        ),
        (
            "見送り・スキル吸収・地域仕様",
            "グリフォン・村人・重剣士は見送り。方陣・軍旗はスキル吸収。港湾工兵/海峡衛士/雪上猟兵/湖盾兵は既存職＋国家スキル＆見た目差分。滑走兵等はギミック。",
        ),
    ]

    pad_x = 22
    gap = 26
    col_w = (width - pad_x * 2 - gap * (len(cols) - 1)) // len(cols)
    ty = y + hdr_h + 14

    def wrap_text(txt, font, max_w):
        no_head = set("。、．，・：；！？）」』】〉》〕")
        lines = []
        cur = ""
        for ch in txt:
            tw, _ = text_size(draw, cur + ch, font)
            if tw > max_w and cur:
                if ch in no_head:
                    cur += ch
                    lines.append(cur)
                    cur = ""
                else:
                    lines.append(cur)
                    cur = ch
            else:
                cur += ch
        if cur:
            lines.append(cur)
        return lines

    for idx, (head, body) in enumerate(cols):
        cx = x + pad_x + idx * (col_w + gap)
        draw.text((cx, ty), f"■ {head}", font=fonts["legend_bold"], fill=GOLD_BRIGHT)
        cy = ty + 26
        for ln in wrap_text(body, fonts["legend_body"], col_w - 10):
            draw.text((cx + 10, cy), ln, font=fonts["legend_body"], fill=TEXT_SUB)
            cy += 22
        if idx < len(cols) - 1:
            div_x = cx + col_w + gap // 2
            draw.line([(div_x, ty), (div_x, y + height - 16)], fill=(56, 68, 92), width=1)


def main():
    fonts = load_fonts()
    img = make_gradient_bg(W, H, BG_TOP, BG_BOT)
    draw = ImageDraw.Draw(img)

    draw.rounded_rectangle([24, 24, W - 24, H - 24], radius=16, outline=GOLD_DIM, width=2)
    draw.rounded_rectangle([32, 32, W - 32, H - 32], radius=12, outline=(46, 58, 82), width=1)

    draw.text((62, 50), "ALVERIA TACTICS  —  兵種ツリー設計図（v2 改訂案）", font=fonts["title"], fill=GOLD_BRIGHT)
    draw.text(
        (64, 108),
        "古典FE式 3段階育成（初級 Lv1〜 → 上級 Lv15〜20任意 → 最上級 Lv30〜少数エース） ／ 適性分岐型 ／ 64×64px 14ベースモーション系統準拠",
        font=fonts["subtitle"],
        fill=TEXT_SUB,
    )

    legend_tags = ["独自", "和風", "女限定", "重装", "騎馬", "飛行", "遊撃", "暗器", "水戦", "採用", "隠し", "特殊"]
    tx = W - 62
    for tg in reversed(legend_tags):
        tx = draw_tag(draw, tx, 76, tg, fonts["tag"])
    draw.text((tx - 92, 68), "バッジ凡例：", font=fonts["cat_note"], fill=TEXT_MUTED)

    draw.line([(60, 148), (W - 60, 148)], fill=GOLD_DIM, width=2)

    col_x_left = 60
    col_w_panel = 1515
    col_x_right = col_x_left + col_w_panel + 50  # 1625
    full_w = col_w_panel * 2 + 50  # 3080

    tier_bar_y = 166
    draw_tier_header_bar(draw, fonts, col_x_left, tier_bar_y, col_w_panel)
    draw_tier_header_bar(draw, fonts, col_x_right, tier_bar_y, col_w_panel)

    warnings = []

    # Left Column (6 cards, gap=24 -> aligns pixel-perfect with Right Column's 5 cards, gap=16!)
    left_gap = 24
    cy = tier_bar_y + 44 + 14
    for sec in LEFT_SECTIONS:
        cy = draw_section(draw, fonts, col_x_left, cy, col_w_panel, sec, warnings)
        cy += left_gap
    left_bottom = cy - left_gap

    # Right Column (5 cards, gap=16)
    right_gap = 16
    cy_r = tier_bar_y + 44 + 14
    for sec in RIGHT_SECTIONS:
        cy_r = draw_section(draw, fonts, col_x_right, cy_r, col_w_panel, sec, warnings)
        cy_r += right_gap
    right_bottom = cy_r - right_gap

    cols_bottom = max(left_bottom, right_bottom)
    notes_y = cols_bottom + 20
    notes_h = 144
    draw_wide_notes_panel(draw, fonts, col_x_left, notes_y, full_w, notes_h)
    actual_bottom = notes_y + notes_h

    print(f"Layout bottom: left={left_bottom}, right={right_bottom}, wide_notes_bottom={actual_bottom}, canvas_H={H}")

    footer_y = H - 52
    draw.text(
        (64, footer_y),
        "Alveria Tactics 設計用ドラフト v2（未承認・調整用）  |  武器3すくみ：剣>斧>槍>剣  |  魔法3すくみ：炎>風>雷>炎 ＆ 理>光>闇>理（＋氷）",
        font=fonts["cat_note"],
        fill=TEXT_MUTED,
    )
    ver_txt = "v2.0 Draft  /  64x64px 270p PixelGrid Spec"
    vw, _ = text_size(draw, ver_txt, fonts["cat_note"])
    draw.text((W - 64 - vw, footer_y), ver_txt, font=fonts["cat_note"], fill=GOLD_DIM)

    if warnings:
        print("WARNINGS DETECTED:")
        for w in warnings:
            print("  -", w)
    else:
        print("ZERO text overflow warnings!")

    if actual_bottom > H - 62:
        print(f"ERROR: Content bottom ({actual_bottom}) exceeds footer area ({H - 62})!")

    out_paths = [
        r"D:\alveria-tactics\docs\alveria_class_tree_v2.png",
        r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f\alveria_class_tree_v2.png",
    ]
    for p in out_paths:
        os.makedirs(os.path.dirname(p), exist_ok=True)
        img.save(p, "PNG", optimize=True)
        print(f"Saved: {p} ({os.path.getsize(p):,} bytes)")

    scratch_dir = r"C:\Users\81808\.gemini\antigravity\brain\db988078-8e5b-4d8b-bb03-c0eb186e2b4f\scratch"
    os.makedirs(scratch_dir, exist_ok=True)
    img.crop((0, 0, W // 2 + 40, H // 2 + 40)).save(os.path.join(scratch_dir, "qa_v2_tl.png"))
    img.crop((0, H // 2 - 40, W // 2 + 40, H)).save(os.path.join(scratch_dir, "qa_v2_bl.png"))
    img.crop((W // 2 - 40, 0, W, H // 2 + 40)).save(os.path.join(scratch_dir, "qa_v2_tr.png"))
    img.crop((W // 2 - 40, H // 2 - 40, W, H)).save(os.path.join(scratch_dir, "qa_v2_br.png"))
    print("Saved v2 QA quadrant crops.")


if __name__ == "__main__":
    main()
