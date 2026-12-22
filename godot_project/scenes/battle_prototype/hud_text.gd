extends RefCounted

const State := preload("res://scripts/core/battle_state.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const LABELS := {
	"wait": "移動・待機", "attack": "攻撃", "heal": "回復", "status": "妨害",
	"barricade": "柵を攻撃", "telegraph": "奥義予告", "ultimate": "奥義",
	"end": "ターン終了", "supply": "輸送隊", "repair": "修理", "cancel": "奥義中止"
}


static func title(unit: Unit) -> String:
	return unit.title.replace("(仮)", "")


static func weaknesses(unit: Unit) -> String:
	var names: PackedStringArray = []
	for key: String in unit.spawn.get("shield_weaknesses", []):
		names.append(unit.data.rules.family_titles.get(key, key))
	return "・".join(names)


static func weapon_name(unit: Unit, slot: int) -> String:
	var item: Dictionary = unit.weapon(slot)
	if item.is_empty():
		return "装備なし"
	return "%s   %d/%d" % [item.name, unit.durability(slot), item.uses]


static func terrain(s: State, pos: Vector2i) -> String:
	var tile: Dictionary = s.grid.tile(pos)
	var name: String = s.data.rules.terrain_titles.get(tile.terrain, tile.terrain)
	if s.grid.obstacles.has(pos):
		name += " HP %d" % s.grid.obstacles[pos]
	elif tile.has("chest_id") and not s.grid.chests.has(pos):
		name += "・回収済"
	return "%s   %s    高さ %s    守備 +%d    回避 +%d" % [pos, name, str(float(tile.elevation)).trim_suffix(".0"),
		tile.def_bonus, tile.avoid_bonus]


static func equipment(item: Dictionary, art: Dictionary) -> String:
	if item.is_empty():
		return "反撃できません"
	var range_text: String = str(int(item.min))
	var limit: int = int(item.max) + int(art.get("extra_range", 0))
	if item.min != limit:
		range_text += "–%d" % limit
	var might: int = int(item.might) + int(art.get("might", 0))
	if item.kind == "heal":
		return "回復量  魔力 + %d       射程 %s       重さ %d" % [might, range_text, item.weight]
	var crit: int = 0 if item.get("no_crit", false) else int(item.crit) + int(art.get("crit", 0))
	return "威力 %d    命中 %d    必殺 %d    重さ %d    射程 %s" % [might,
		int(item.hit) + int(art.get("hit", 0)), crit, item.weight, range_text]


static func damage(line: Dictionary) -> String:
	if line.is_empty():
		return "―"
	var parts: Array = line.strikes
	if parts.size() < 2:
		return str(line.damage)
	if parts.count(parts[0]) == parts.size():
		return "%d × %d" % [parts[0], parts.size()]
	return " + ".join(parts)


static func modifiers(line: Dictionary) -> String:
	var parts: PackedStringArray = []
	if line.height_hit != 0:
		parts.append("高所 +%d / 命中 +%d" % [line.height_damage, line.height_hit]
				if line.height_hit > 0 else "低所 命中 %d" % line.height_hit)
	if line.range_bonus > 0:
		parts.append("弓射程 +%d" % line.range_bonus)
	if line.advantage != 0:
		parts.append("相性有利" if line.advantage > 0 else "相性不利")
	if line.effective:
		parts.append("特効 ×3")
	if not line.debuff.is_empty():
		parts.append("弱体化")
	return "   ".join(parts)


static func log_lines(s: State) -> PackedStringArray:
	var lines: PackedStringArray = []
	for e: Dictionary in s.events:
		var name: String = title(s.units[e.unit])
		match e.kind:
			"move":
				lines.append("%s   %s へ移動" % [name, e.to])
			"strike":
				if lines.size() == 1 and lines[0].ends_with("へ移動"):
					lines.clear()
				var effect: String = str(e.amount) + " ダメージ" if e.hit else "回避"
				if e.critical:
					effect += "  必殺"
				match e["break"]:
					"break": effect += "  ブレイク"
					"shield": effect += "  盾 -1"
					"shield_break": effect += "  全盾破壊"
				lines.append("%s → %s   %s" % [name, title(s.units[e.target]), effect])
			"heal", "regen":
				lines.append("%s   HP +%d" % [title(s.units[e.get("target", e.unit)]), e.amount])
			"chest":
				lines.append("%sを回収%s" % [s.data.weapons[e.item].name, "  輸送隊へ" if e.convoy else ""])
			"barricade":
				lines.append("バリケードを破壊" if e.hp <= 0 else "バリケード   残りHP %d" % e.hp)
			"lost", "retreat":
				lines.append(name + ("  負傷撤退" if e.kind == "retreat" else "  撃破"))
			"cancel":
				lines.append("シールド破壊   敵将の奥義を中止")
			"telegraph", "ultimate", "supply", "repair", "status":
				lines.append(name + "   " + LABELS[e.kind])
	if lines.is_empty():
		lines.append("青枠は移動   ／   橙枠は攻撃   ／   緑枠は回復")
		lines.append("予測したマスを再タップで確定")
	return lines
