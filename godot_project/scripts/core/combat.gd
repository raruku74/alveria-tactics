extends RefCounted
## Forecast and execution walk the same strike order. Only live execution rolls
## dice, spends uses, writes events and commits the two participants' state.

const State := preload("res://scripts/core/battle_state.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Math := preload("res://scripts/core/combat_math.gd")


class Combatant:
	var unit: Unit
	var item: Dictionary
	var art: Dictionary
	var line: Dictionary = {}
	var hp: int
	var shields: int
	var broken: bool = false
	var miracle: bool = false
	var count: int = 1
	var limit: int

	func _init(actor: Unit, slot: int, technique: Dictionary = {}) -> void:
		unit = actor
		item = actor.weapon(slot)
		art = technique
		hp = actor.hp
		shields = actor.shields
		limit = 4 if item.get("broken", false) else actor.durability(slot)

	func blocked() -> bool:
		return unit.broken > 0 or broken or (unit.max_shields > 0 and shields == 0)

	func commit(s: State, opponent: Combatant) -> void:
		unit.hp = hp
		unit.broken = 1 if broken else maxi(0, unit.broken - 1)
		unit.miracle_used = unit.miracle_used or miracle
		if unit.shields > 0 and shields == 0 and not unit.stance.is_empty() \
				and unit.ultimate.get("cancel_on_shield_break", true):
			unit.stance = {}
			s.events.append({"kind": "cancel", "unit": unit.id})
		unit.shields = shields
		if opponent.line.get("landed", 0) > 0:
			unit.apply_debuff(opponent.item)
		unit.clear_spent()
		s.fallen(unit)


static func exchange(s: State, src: Unit, dst: Unit, origin: Vector2i, slot: int,
		art: Dictionary = {}, live: bool = false) -> Dictionary:
	var a: Combatant = Combatant.new(src, slot, art)
	var b: Combatant = Combatant.new(dst, dst.equipped)
	a.line = Math.profile(s, src, dst, origin, dst.pos, a.item, b.item, art)
	if a.item.get("double_initiation", false) and art.is_empty():
		a.count = 2
	if Math.offensive(b.item) and s.grid.in_range(dst.pos, origin, b.item):
		b.line = Math.profile(s, dst, src, dst.pos, origin, b.item, a.item)
	var possible_reply: bool = not b.line.is_empty() and not b.blocked()
	_volley(s, a, b, false, live)
	if possible_reply and not b.blocked():
		_volley(s, b, a, false, live)
	if a.line.follow:
		_volley(s, a, b, true, live)
	elif possible_reply and not b.blocked() and b.line.follow:
		_volley(s, b, a, true, live)

	if live:
		a.commit(s, b)
		b.commit(s, a)
	return {
		"attack": a.line, "counter": b.line, "can_reply": possible_reply,
		"countered": not b.line.get("strikes", []).is_empty(),
		"hp": a.hp, "target_hp": b.hp, "shields": a.shields, "target_shields": b.shields,
		"broken": a.broken, "target_broken": b.broken,
		"shield_break": b.unit.max_shields > 0 and b.shields == 0 and a.line.shred,
		"miracle": a.miracle, "target_miracle": b.miracle
	}


static func _volley(s: State, src: Combatant, dst: Combatant, follow: bool, live: bool) -> void:
	for index: int in src.count:
		if src.hp <= 0 or dst.hp <= 0 or src.line.strikes.size() >= src.limit:
			return
		var line: Dictionary = src.line
		var roll: Dictionary = {"hit": line.hit > 0, "critical": false}
		if live:
			roll = Math.roll(s.rng, line.hit, line.crit)
			src.unit.spend(src.art)
		var hit: bool = roll.hit
		var damage: int = 0
		var break_kind: String = ""
		if hit:
			var vulnerable: bool = dst.unit.max_shields > 0 and dst.shields == 0
			damage = Math.scaled(line.base_damage, vulnerable, s.data.rules)
			if roll.critical:
				damage *= int(s.data.rules.critical_multiplier)
			if damage >= dst.hp and dst.hp * 2 >= dst.unit.stats.hp and not dst.unit.miracle_used \
					and not dst.miracle and dst.unit.accessory().get("miracle", false):
				damage = dst.hp - 1
				dst.miracle = true
			dst.hp = maxi(0, dst.hp - damage)
			if line.shred and dst.shields > 0 and line.landed < line.shield_cap:
				dst.shields -= 1
				break_kind = "shield_break" if dst.shields == 0 else "shield"
			elif line.breaks and not dst.broken:
				dst.broken = true
				break_kind = "break"
			line.landed += 1
		line.strikes.append(damage)
		line.total += damage
		if live:
			var points: int = 2 if hit and not follow else 1
			src.unit.gain(src.item.family, points + int(dst.hp == 0) + int(not src.art.is_empty()))
			s.events.append({
				"kind": "strike", "unit": src.unit.id, "target": dst.unit.id,
				"item": src.item.id, "art": line.art, "follow": follow, "amount": damage,
				"hit": hit, "critical": roll.critical, "rn": roll.rn, "break": break_kind,
				"shields": dst.shields, "hp": dst.hp
			})


static func ultimate_cells(s: State, boss: Unit) -> Array[Vector2i]:
	var area: Array[Vector2i] = []
	if boss.ultimate.is_empty():
		return area
	var art: Dictionary = s.data.arts[boss.ultimate.art_id]
	for offset: Array in art.patterns[boss.ultimate.target_pattern]:
		var cell: Vector2i = boss.pos + Vector2i(int(offset[0]), int(offset[1]))
		if s.grid.cells.has(cell):
			area.append(cell)
	return area


static func telegraph(s: State, boss: Unit) -> void:
	var area: Array[Vector2i] = ultimate_cells(s, boss)
	boss.stance = {"area": area, "due": s.turn + int(boss.ultimate.telegraph_turns)}
	s.events.append({"kind": "telegraph", "unit": boss.id, "area": area, "due": boss.stance.due})


## Once announced the tiles are locked. A dodge still spends the limited art.
static func release(s: State, boss: Unit) -> void:
	var art: Dictionary = s.data.arts[boss.ultimate.art_id]
	var item: Dictionary = boss.weapon()
	var area: Array = boss.stance.area
	boss.stance = {}
	s.events.append({"kind": "ultimate", "unit": boss.id, "area": area})
	boss.spend(art)
	for pos: Vector2i in area:
		var dst: Unit = s.unit_at(pos)
		if dst == null or dst.team == boss.team:
			continue
		var line: Dictionary = Math.profile(s, boss, dst, boss.pos, pos, item, dst.weapon(), art)
		var roll: Dictionary = Math.roll(s.rng, line.hit, line.crit)
		var damage: int = 0
		if roll.hit:
			damage = dst.take_damage(int(line.damage) * (int(s.data.rules.critical_multiplier) if roll.critical else 1))
			if line.breaks:
				dst.broken = 1
		s.events.append({"kind": "strike", "unit": boss.id, "target": dst.id, "art": art.id,
				"item": item.id, "amount": damage, "hit": roll.hit, "critical": roll.critical,
				"rn": roll.rn, "break": "break" if roll.hit and line.breaks else "", "hp": dst.hp})
		s.fallen(dst)
		if s.result != "":
			break
	boss.clear_spent()
