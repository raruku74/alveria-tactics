"""Writes the chapter + map JSON of the contest chapter (core-engine format) and checks the routes."""
import json, os, heapq
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "data")
STEP = 0.85

ROWS = [
    "WWWWWWWWWWWWWWWWW",
    "WWW22Q22F22Q22KWW",
    "WfB22222222222ggW",
    "WffW2Q22222Q2WggW",
    "WffWWWWSSSWWWWggW",
    "WLw#111111111#ggW",
    "Wiw#1p11111p1#ggW",
    "Wiwwss#111#sswggW",
    "#wicwiw111wiwckkW",
    "#ioiiwwrrrwwiwjjW",
    "~wwciowwwwwowciiW",
    "~~wwiiwwwwiiwww~~",
    "~~wcwidddddiwcw~~",
    "~~~wwwdddddwww~~~",
    "~~~~~wwdddww~~~~~",
]
ALL = {"infantry": True, "cavalry": True, "flier": True}
FOOT = {"infantry": True, "cavalry": False, "flier": True}
NONE = {"infantry": False, "cavalry": False, "flier": False}
FLY = {"infantry": False, "cavalry": False, "flier": True}


def cell(terrain, elev, passable=ALL, cost=1, avoid=0, dfn=0, **more):
    return dict(terrain=terrain, elevation=elev, passable=passable, move_cost=cost, avoid_bonus=avoid, def_bonus=dfn, **more)


LEGEND = {
    "W": cell("聖堂の壁", 2, NONE, 99),
    "#": cell("崩れた壁", 1, NONE, 99),
    "c": cell("石柱", 1, NONE, 99),
    "~": cell("深い水", 0, FLY, 1),
    "w": cell("浅瀬", 0, ALL, 2, -10, 0, cavalry_move_cost=3),
    "i": cell("沈んだ床石", 0),
    "o": cell("石棺の陰", 0, ALL, 2, 20, 1),
    "d": cell("桟橋", 0),
    "r": cell("崩れた参道", 0.5, ALL, 2, connects_elevations=[0, 1]),
    "s": cell("石段", 0.5, connects_elevations=[0, 1]),
    "1": cell("参道", 1),
    "p": cell("柱の残骸", 1, ALL, 1, 20, 1),
    "S": cell("内陣の階", 1.5, connects_elevations=[1, 2]),
    "j": cell("回廊の階", 0.5, connects_elevations=[0, 1.5]),
    "k": cell("回廊の階", 1.5, connects_elevations=[0.5, 2]),
    "g": cell("東の回廊", 2),
    "f": cell("木の足場", 2),
    "L": cell("木のはしご", 1, FOOT, 2, connects_elevations=[0, 2]),
    "B": cell("バリケード", 2, FLY, 99, destructible_hp=15, becomes_tile_on_destroy="2"),
    "2": cell("内陣", 2),
    "Q": cell("内陣の柱", 2, ALL, 1, 20, 1),
    "F": cell("女神の祭壇", 2, ALL, 1, 20, 2, heal_pct_turn_start=20),
    "K": cell("宝箱", 2, chest_id="chest_choir_01"),
}


def foe(uid, name, job, weapon, x, y, ai, squad, **more):
    return dict(unit_id=uid, name=name, class_id=job, weapon_id=weapon, x=x, y=y, ai=ai, squad_id=squad, **more)


MAP = {
    "schema_version": "1.0", "map_id": "ch01_playable_hd2d_drowned_cathedral",
    "display_name": "第1章　落日の水聖堂", "status": "contest_entry",
    "dimensions": {"width": 17, "height": 15, "tile_size_m": 1.0, "elevation_step_m": STEP,
                   "coord_contract": "x west->east (+X), y north->south (+Z), y=0 is the statue apse"},
    "objectives": {
        "victory": {"type": "defeat_boss", "target_unit_id": "ch01_boss", "summary": "祭壇の敵将を撃破"},
        "defeat": {"type": "protagonist_fallen", "target_unit_id": "protag_sword", "summary": "エリアスの撃破"},
        "rewind_uses": 3},
    "tile_legend": LEGEND, "grid_rows": ROWS,
    "chests": [{"chest_id": "chest_choir_01", "x": 14, "y": 1, "locked": False, "reward_item_id": "choir_reward"}],
    "player_spawns": [
        dict(unit_id="protag_sword", name="エリアス", class_id="lord", weapon_id="iron_sword", x=8, y=12),
        dict(unit_id="ally_lance", name="セリア", class_id="soldier", weapon_id="iron_lance", x=7, y=12),
        dict(unit_id="ally_armor_axe", name="ベルン", class_id="armor_knight", weapon_id="iron_axe", x=9, y=12),
        dict(unit_id="ally_archer", name="ルッツ", class_id="archer", weapon_id="iron_bow", x=10, y=13),
        dict(unit_id="ally_mage", name="アルマ", class_id="mage", weapon_id="fire_tome", x=6, y=13),
        dict(unit_id="ally_cleric", name="テレーゼ", class_id="cleric", weapon_id="heal_staff", x=8, y=13)],
    "enemies": [
        foe("e_a1_axe", "帝国斧兵", "fighter", "iron_axe", 7, 8, "squad_linked", "squad_a"),
        foe("e_a2_sword", "帝国剣士", "myrmidon", "iron_sword", 11, 8, "squad_linked", "squad_a"),
        foe("e_a3_lance", "前衛隊長", "soldier", "iron_lance", 9, 7, "squad_linked", "squad_a", skills=["adjacent_guard"]),
        foe("e_b1_armor", "階の重装兵", "armor_knight", "iron_axe", 8, 5, "squad_linked", "squad_b", break_immune=True),
        foe("e_b2_sword", "帝国傭兵", "mercenary", "iron_sword", 6, 5, "squad_linked", "squad_b"),
        foe("e_b3_axe", "帝国斧兵", "fighter", "iron_axe", 10, 5, "squad_linked", "squad_b"),
        foe("e_h1_archer", "回廊の弓兵", "archer", "iron_bow", 14, 6, "guard", "high_east"),
        foe("e_h2_mage", "足場の魔道士", "mage", "wind_tome", 2, 4, "guard", "high_west"),
        foe("e_g1_lance", "近衛槍兵", "soldier", "steel_lance", 7, 1, "formation_hold", "boss_guard", skills=["adjacent_boost"]),
        foe("e_g2_cleric", "従軍司祭", "cleric", "heal_staff", 9, 1, "objective_heal", "boss_guard"),
        foe("ch01_boss", "帝国の敵将", "general_or_captain_provisional", "steel_axe", 8, 1, "formation_hold", "boss_guard",
            is_boss=True, shields=3, shield_weaknesses=["sword", "fire", "combat_art"],
            telegraphed_ultimate_art=dict(art_id="boss_cleave_smash", name="破砕の大薙ぎ", telegraph_turns=1,
                                          cancel_on_shield_break=True, target_pattern="front_3_tiles"))],
    "reinforcements": {"enabled": False},
}


def check():
    w = MAP["dimensions"]["width"]
    for i, r in enumerate(ROWS):
        assert len(r) == w, (i, len(r), r)
    T = lambda x, y: LEGEND[ROWS[y][x]]

    def step(a, b, broken):
        ta, tb = T(*a), T(*b)
        if tb.get("becomes_tile_on_destroy") and broken: tb = LEGEND[tb["becomes_tile_on_destroy"]]
        if ta.get("becomes_tile_on_destroy") and broken: ta = LEGEND[ta["becomes_tile_on_destroy"]]
        if not (ta["passable"]["infantry"] and tb["passable"]["infantry"]): return None
        if ta["elevation"] != tb["elevation"] and not (tb["elevation"] in ta.get("connects_elevations", []) or ta["elevation"] in tb.get("connects_elevations", [])): return None
        return tb["move_cost"]

    def flood(start, broken=False, ban=()):
        cost = {start: 0}; q = [(0, start)]
        while q:
            c, p = heapq.heappop(q)
            if c > cost[p]: continue
            for d in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                n = (p[0] + d[0], p[1] + d[1])
                if not (0 <= n[0] < w and 0 <= n[1] < len(ROWS)) or n in ban: continue
                s = step(p, n, broken)
                if s is not None and c + s < cost.get(n, 999):
                    cost[n] = c + s; heapq.heappush(q, (c + s, n))
        return cost
    f = flood((8, 12))
    print("to boss front centre:", f[(8, 2)], " east gallery (14,6):", f[(14, 6)], " scaffold (2,3):", f[(2, 3)])
    ban = {(x, y) for y in range(4, 5) for x in range(7, 10)}
    print("boss front without main stairs: east", flood((8, 12), False, ban).get((8, 2)), " west+barricade", flood((8, 12), True, ban | {(14, 5), (15, 5)}).get((8, 2)))
    lost = [(x, y) for y in range(len(ROWS)) for x in range(w) if T(x, y)["passable"]["infantry"] and (x, y) not in f]
    print("unreachable walkable tiles:", lost)


if __name__ == "__main__":
    check()
    base = json.load(open(os.path.join(HERE, "../../../data/units_ch01.json"), encoding="utf-8"))
    base["map"] = "res://scenes/ch01_playable_hd2d/field/data/map_drowned_cathedral.json"
    base["rewards"] = {"choir_reward": "armorslayer"}
    base["squads"] = {"squad_a": "参道の前衛", "squad_b": "階の守備隊", "high_west": "足場の見張り", "high_east": "回廊の見張り", "boss_guard": "近衛隊"}
    json.dump(MAP, open(os.path.join(OUT, "map_drowned_cathedral.json"), "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
    json.dump(base, open(os.path.join(OUT, "chapter.json"), "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
