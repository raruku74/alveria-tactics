extends RefCounted
## Words for weapons, traits and skills (from ch01_playable_hd2d/kit/link.gd). This battle stands alone: there is no camp, no money and no
## experience behind it, and nothing of the campaign is ever read or written.

const TRAITS: Dictionary = {"flier": "飛行", "cavalry": "騎馬", "armor": "重装", "monster": "魔物"}
const STAT_WORDS: Dictionary = {"hp": "HP", "str": "力", "mag": "魔力", "skl": "技", "spd": "速さ", "lck": "幸運", "def": "守備", "res": "魔防", "mov": "移動", "hit": "命中", "avoid": "回避", "crit": "必殺", "might": "威力", "crit_avoid": "必殺回避", "damage_reduction": "ダメージ", "post_combat_heal": "戦闘後HP"}
const STATUS_WORDS: Dictionary = {"poison": "毒", "sleep": "睡眠", "silence": "沈黙"}
const WORDS: Dictionary = {"sword": "剣", "axe": "斧", "lance": "槍", "bow": "弓", "crossbow": "弩", "gauntlet": "格闘", "hidden": "暗器", "staff": "杖", "fire": "炎", "wind": "風", "thunder": "雷", "ice": "氷", "anima": "理", "light": "光", "dark": "闇"}
const KINDS: Array = [["all", "全て", []], ["sword", "剣", ["sword"]], ["lance", "槍", ["lance"]], ["axe", "斧", ["axe"]], ["bow", "弓", ["bow", "crossbow"]], ["magic", "魔", ["fire", "wind", "thunder", "ice", "light", "dark"]], ["staff", "杖", ["staff"]], ["other", "他", []]]


static func word(family: String) -> String:
	return WORDS.get(family, family)


static func reach(d: Dictionary) -> String:
	return str(int(d["min"])) if int(d["min"]) == int(d["max"]) else "%d–%d" % [int(d["min"]), int(d["max"])]


static func bonus_words(bonus: Dictionary, way: int = 1) -> String:
	var out: PackedStringArray = PackedStringArray()
	for k: String in bonus:
		if k == "mov" and int(bonus[k]) * way <= -50:            # nobody walks that far: it means rooted to the spot
			out.append("移動不可")
			continue
		out.append("%s%+d" % [STAT_WORDS.get(k, k), int(bonus[k]) * way])
	return "・".join(out)


static func skill_words(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var bonus: Dictionary = d["bonus"]
	var when: String = {"always": "常に", "adjacent_ally": "味方隣接時", "no_adjacent_ally": "味方が隣にいない時", "initiate": "自分から攻撃時",
		"defend": "被弾時" if bonus.has("damage_reduction") else "攻撃された時", "stationary": "移動していない時", "player_phase": "自軍の番",
		"enemy_phase": "敵の番", "hp_below_50": "HP半分未満の時", "hp_above_50": "HPが半分より多い時", "full_hp": "HP満タン時",
		"weapon_family": word(d.get("family", d.get("weapon_family", ""))) + "を装備時"}.get(d["condition"], "")
	var out: PackedStringArray = PackedStringArray()
	for k: String in bonus:
		out.append("%s%+d" % [STAT_WORDS.get(k, k), -int(bonus[k]) if k == "damage_reduction" else int(bonus[k])])
	return when + " " + "・".join(out)


static func traits_of(d: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not (d.get("effective", []) as Array).is_empty():
		out.append("特効 " + "・".join((d["effective"] as Array).map(func(t: String) -> String: return TRAITS.get(t, t))))
	if d.has("bonus"):
		out.append(bonus_words(d["bonus"]))
	if d.get("no_follow", false):
		out.append("追撃不可")
	if d.get("no_crit", false):
		out.append("必殺不可")
	if d.has("pierce"):
		out.append("守備を%d%%無視" % roundi(float(d["pierce"]) * 100.0))
	if d.has("debuff"):
		out.append(("相手を%dターン" % int(d["status_turns"]) if d.has("status_turns") else "相手の") + bonus_words(d["debuff"], -1))
	if d.get("burns_barricade", false):
		out.append("柵を焼く")
	if d.has("regen"):
		out.append("毎ターンHP+%d" % int(d["regen"]))
	if d.has("miracle"):
		out.append("致命傷を一度耐える")
	if d.has("guard"):
		out.append("%s特効を防ぐ" % TRAITS.get(d["guard"], d["guard"]))
	if d.has("description") and out.is_empty():
		out.append(d["description"])
	return out
