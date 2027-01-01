extends RefCounted
## Per-strike numbers. A preview supplies the proposed square and equipment,
## so height, terrain, adjacency, weight and retaliation use the same positions.

const State := preload("res://scripts/core/battle_state.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")


static func speed(unit: Unit, weapon: Dictionary, adjacent: bool = false) -> int:
	return _speed(unit, weapon, unit.effects(weapon, adjacent, ""))


static func _speed(unit: Unit, weapon: Dictionary, effects: Dictionary) -> int:
	var weight: int = int(weapon.get("weight", 0)) + int(unit.accessory().get("weight", 0))
	var relief: int = floori(unit.value("str", effects) / 5.0)
	return unit.value("spd", effects) - maxi(0, weight - relief)


static func offensive(item: Dictionary) -> bool:
	return item.get("kind", "") in ["physical", "magic"]


static func effective(item: Dictionary, target: Unit) -> bool:
	for key: String in item.get("effective", []):
		if target.has_trait(key) and key != target.accessory().get("guard", ""):
			return true
	return false


static func weak_shield(target: Unit, item: Dictionary, art: Dictionary) -> bool:
	var weaknesses: Array = target.spawn.get("shield_weaknesses", [])
	return item.family in weaknesses or (not art.is_empty() and "combat_art" in weaknesses)


static func profile(s: State, src: Unit, dst: Unit, origin: Vector2i, target: Vector2i,
		item: Dictionary, other: Dictionary, art: Dictionary = {}, initiating: bool = true,
		moved: bool = false) -> Dictionary:
	var r: Dictionary = s.data.rules
	var near: bool = not src.skills.is_empty() and s.adjacent_ally(src, origin)
	var defended: bool = not dst.skills.is_empty() and s.adjacent_ally(dst, target)
	var initiator: Unit = src if initiating else dst
	var stationary: bool = not moved and initiator.move_spent == 0 and \
			(origin if initiating else target) == initiator.pos
	var offense: Dictionary = src.effects(item, near, s.phase, "initiate" if initiating else "defend",
			stationary if initiating else true)
	var guard: Dictionary = dst.effects(other, defended, s.phase, "defend" if initiating else "initiate",
			true if initiating else stationary)
	var attack_speed: int = _speed(src, item, offense)
	var target_speed: int = _speed(dst, other, guard)
	var height: float = s.grid.elevation(origin) - s.grid.elevation(target)
	var high: bool = height >= 1.0
	var height_hit: int = int(r.high_hit) if high else (int(r.low_hit) if height <= -1.0 else 0)
	var cover: Dictionary = s.grid.tile(target)
	var advantage: int = s.data.triangle(item.family, other.get("family", ""))
	var special: bool = effective(item, dst)
	var magic: bool = item.kind == "magic"
	var might: int = int(item.might) * (int(r.effective_multiplier) if special else 1)
	if initiating and stationary:
		might += int(item.get("stationary_might", 0))
	might += src.value("might", offense)
	var attack: int = src.value("mag" if magic else "str", offense) + might \
			+ int(art.get("might", 0)) + advantage * int(r.triangle_might)
	var defense: int = dst.value("res" if magic else "def", guard)
	defense = floori(maxi(0, defense) * (1.0 - float(item.get("pierce", 0.0))))
	if not magic:
		defense += int(cover.def_bonus)
	var damage: int = maxi(0, attack - defense - dst.value("damage_reduction", guard) + (int(r.high_damage) if high else 0))
	var skill: int = src.value("skl", offense)
	var luck: int = dst.value("lck", guard)
	var hit: int = int(item.hit) + skill * 2 + floori(src.value("lck", offense) / 2.0) \
			+ src.value("hit", offense) + int(art.get("hit", 0)) + advantage * int(r.triangle_hit) + height_hit
	var avoid: int = target_speed * 2 + luck + int(cover.avoid_bonus) + dst.value("avoid", guard)
	var crit: int = int(item.crit) + floori(skill / 2.0) - luck + src.value("crit", offense) + int(art.get("crit", 0))
	crit -= dst.value("crit_avoid", guard)
	var breaks: bool = not other.is_empty() and dst.max_shields == 0 \
			and not dst.break_immune() and (advantage > 0 or special)
	return {
		"item": item.id, "art": art.get("id", ""), "speed": attack_speed, "target_speed": target_speed,
		"attack": attack, "defense": defense, "height": height, "height_hit": height_hit,
		"height_damage": int(r.high_damage) if high else 0,
		"range_bonus": s.grid.range_bonus(origin, target, item),
		"advantage": advantage, "effective": special, "avoid": avoid, "base_damage": damage,
		"damage": scaled(damage, dst.shield_broken(), r), "hit": clampi(hit - avoid, 0, 100),
		"crit": 0 if item.get("no_crit", false) else clampi(crit, 0, 100),
		"follow": attack_speed >= target_speed + int(r.double_threshold) and \
				not item.get("no_follow", false) and art.get("follow", art.is_empty()),
		"breaks": breaks, "shred": dst.shields > 0 and weak_shield(dst, item, art),
		"shield_cap": int(item.get("shield_cap", 99)), "debuff": item.get("debuff", {}).duplicate(),
		"heal": src.value("post_combat_heal", offense), "target_heal": dst.value("post_combat_heal", guard),
		"strikes": [], "total": 0, "landed": 0
	}


static func scaled(base: int, vulnerable: bool, rules: Dictionary) -> int:
	return floori(base * float(rules.shield_break_multiplier)) if vulnerable else base


static func two_rn(hit: int, a: int, b: int) -> bool:
	return a + b < hit * 2


static func roll(rng: RandomNumberGenerator, hit: int, crit: int) -> Dictionary:
	var a: int = rng.randi_range(0, 99)
	var b: int = rng.randi_range(0, 99)
	var success: bool = two_rn(hit, a, b)
	var c: int = rng.randi_range(0, 99) if success and crit > 0 else -1
	return {"rn": [a, b, c], "hit": success, "critical": c >= 0 and c < crit}


static func structure_damage(unit: Unit, item: Dictionary, art: Dictionary, hp: int,
		adjacent: bool = false, phase: String = "", stationary: bool = true) -> int:
	if item.get("burns_barricade", false):
		return hp
	var bonuses := unit.effects(item, adjacent, phase, "initiate", stationary)
	var power: int = unit.value("mag" if item.kind == "magic" else "str", bonuses) + unit.value("might", bonuses)
	if stationary:
		power += int(item.get("stationary_might", 0))
	return clampi(power + int(item.might) + int(art.get("might", 0)), 0, hp)


static func healing(src: Unit, dst: Unit, item: Dictionary,
		adjacent: bool = false, phase: String = "") -> int:
	var bonuses := src.effects(item, adjacent, phase)
	return clampi(int(item.might) + src.value("mag", bonuses), 0, int(dst.stats.hp) - dst.hp)
