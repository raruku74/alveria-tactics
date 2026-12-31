extends RefCounted
## Forecast and execution walk the same strike order. Only live execution rolls
## the battle RNG, spends uses, writes events and commits the two participants' state.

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
	var drained: int = 0
	var healed: int = 0

	func _init(actor: Unit, slot: int, technique: Dictionary = {}) -> void:
		unit = actor
		item = actor.weapon(slot)
		art = technique
		hp = actor.hp
		shields = actor.shields
		limit = 4 if item.get("broken", false) else actor.durability(slot)

	func blocked() -> bool:
		return unit.broken > 0 or broken or (unit.max_shields > 0 and shields == 0)

	func recover(amount: int) -> int:
		var gain: int = clampi(amount, 0, maxi(0, int(unit.stats.hp) - hp)) if hp > 0 else 0
		hp += gain
		return gain

	func commit(s: State, opponent: Combatant, end: Vector2i) -> void:
		unit.hp = hp
		unit.broken = 1 if broken else maxi(0, unit.broken - 1)
		unit.miracle_used = unit.miracle_used or miracle
		if unit.shields > 0 and shields == 0 and not unit.stance.is_empty() \
				and unit.ultimate.get("cancel_on_shield_break", true):
			unit.stance = {}
			s.events.append({"kind": "cancel", "unit": unit.id})
		unit.shields = shields
		if opponent.line.get("landed", 0) > 0:
			unit.statuses.erase("sleep")
			unit.apply_debuff(opponent.item)
		if healed > 0:
			s.events.append({"kind": "post_combat_heal", "unit": unit.id, "amount": healed, "hp": hp})
		if unit.pos != end:
			unit.pos = end
			s.events.append({"kind": "push", "unit": opponent.unit.id, "target": unit.id, "to": end})
		unit.clear_spent()
		s.fallen(unit)


static func exchange(s: State, src: Unit, dst: Unit, origin: Vector2i, slot: int,
		art: Dictionary = {}, live: bool = false, moved: bool = false,
		nominal: bool = false) -> Dictionary:
	# AI scoring uses nominal hits. Exact forecasts simulate the same rolls on a private stream.
	var rolls: RandomNumberGenerator = null
	if live:
		rolls = s.rng
	elif not nominal:
		rolls = RandomNumberGenerator.new()
		rolls.state = s.rng.state
	var a: Combatant = Combatant.new(src, slot, art)
	var b: Combatant = Combatant.new(dst, dst.equipped)
	if not src.can_use(a.item):
		return {}
	a.line = Math.profile(s, src, dst, origin, dst.pos, a.item, b.item, art, true, moved)
	if a.item.get("double_initiation", false) and art.is_empty():
		a.count = 2
	if dst.spawn_turn < s.turn and dst.can_use(b.item) and Math.offensive(b.item) and s.grid.in_range(dst.pos, origin, b.item):
		b.line = Math.profile(s, dst, src, dst.pos, origin, b.item, a.item, {}, false, moved)
	var possible_reply: bool = not b.line.is_empty() and not b.blocked()
	_volley(s, a, b, false, live, rolls)
	if possible_reply and not b.blocked():
		_volley(s, b, a, false, live, rolls)
	if a.line.follow:
		_volley(s, a, b, true, live, rolls)
	elif possible_reply and not b.blocked() and b.line.follow:
		_volley(s, b, a, true, live, rolls)

	# End-of-exchange effects happen once, even for a multi-hit weapon.
	a.healed = a.recover(a.line.heal)
	b.healed = b.recover(a.line.target_heal)
	var post: Array[Dictionary] = []
	if b.hp > 0 and "poison_strike" in src.skills:
		var percent: int = int(s.data.skills.poison_strike.percent)
		var damage := mini(b.hp - 1, floori(dst.stats.hp * percent / 100.0))
		post.append({"kind": "poison_strike", "unit": src.id, "target": dst.id,
				"amount": damage, "hp": b.hp - damage})
	_seal(s, a, b, post)
	_seal(s, b, a, post)
	var swap: bool = "lunge" in src.skills and a.hp > 0 and b.hp > 0 and a.item.kind == "physical" \
			and _can_swap(s, src, origin, dst.pos) and _can_swap(s, dst, dst.pos, origin)
	if swap:
		post.append({"kind": "lunge", "unit": src.id, "target": dst.id, "from": origin,
				"to": dst.pos, "target_from": dst.pos, "target_to": origin})
	var end_a: Vector2i = dst.pos if swap else _pushed(s, b, a, dst.pos, origin, src)
	var end_b: Vector2i = origin if swap else _pushed(s, a, b, origin, dst.pos, src)
	if live:
		a.commit(s, b, src.pos if swap or end_a == origin else end_a)
		b.commit(s, a, dst.pos if swap else end_b)
	for event: Dictionary in post:
		if event.kind == "poison_strike":
			b.hp = event.hp
		if not live:
			continue
		var target: Unit = s.units[event.target]
		match event.kind:
			"poison_strike":
				target.hp = event.hp
			"seal_def":
				# A defender sealing the attacker must not lose the effect
				# at the end of the phase already in progress.
				target.timed.seal_def = {"amount": event.amount, "turns": event.turns,
						"skip_decay": target.team == s.phase}
			"lunge":
				src.pos = end_a
				dst.pos = end_b
		s.events.append(event)
	return {
		"post_combat": post,
		"end_pos": end_a, "target_end_pos": end_b,
		"drain": a.drained, "target_drain": b.drained,
		"post_combat_heal": a.healed, "target_post_combat_heal": b.healed,
		"attack": a.line, "counter": b.line, "can_reply": possible_reply,
		"countered": not b.line.get("strikes", []).is_empty(),
		"hp": a.hp, "target_hp": b.hp, "shields": a.shields, "target_shields": b.shields,
		"broken": a.broken, "target_broken": b.broken,
		"shield_break": b.unit.max_shields > 0 and b.shields == 0 and a.line.shred,
		"miracle": a.miracle, "target_miracle": b.miracle
	}


static func _seal(s: State, src: Combatant, dst: Combatant, post: Array[Dictionary]) -> void:
	if dst.hp > 0 and "seal_def" in src.unit.skills:
		post.append({"kind": "seal_def", "unit": src.unit.id, "target": dst.unit.id,
				"stat": "def", "amount": int(s.data.skills.seal_def.amount), "turns": 1})


static func _can_swap(s: State, unit: Unit, origin: Vector2i, dest: Vector2i) -> bool:
	if s.escorts.has(unit.id):
		return false
	if unit.spawn.get("is_boss", false) or unit.id == s.boss_id:
		if unit.ai == "guard" or unit.spec.get("leash", -1) == 0 or unit.stats.mov == 0:
			return false
	return s.grid.step_cost(origin, dest, unit.job.movement) > 0


static func _pushed(s: State, src: Combatant, dst: Combatant, origin: Vector2i,
		target: Vector2i, mover: Unit) -> Vector2i:
	if dst.hp <= 0 or not src.item.get("push", 0) or src.line.get("landed", 0) == 0:
		return target
	# One cardinal step on the dominant axis. Horizontal wins a diagonal tie.
	var delta: Vector2i = target - origin
	var step := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
	var end: Vector2i = target + step
	var occupant: Unit = s.unit_at(end)
	if (occupant != null and occupant != mover) or s.grid.step_cost(target, end, dst.unit.job.movement) < 0:
		return target
	return end


static func _volley(s: State, src: Combatant, dst: Combatant, follow: bool, live: bool,
		rolls: RandomNumberGenerator) -> void:
	for index: int in src.count:
		if src.hp <= 0 or dst.hp <= 0 or src.line.strikes.size() >= src.limit:
			return
		var line: Dictionary = src.line
		var roll: Dictionary = {"hit": line.hit > 0, "critical": false}
		if rolls != null:
			roll = Math.roll(rolls, line.hit, line.crit)
		if live:
			src.unit.spend(src.art)
		var hit: bool = roll.hit
		var damage: int = 0
		var drain: int = 0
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
			drain = src.recover(floori(mini(dst.hp, damage) * float(src.item.get("drain", 0))))
			src.drained += drain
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
			if drain > 0:
				s.events.append({"kind": "drain", "unit": src.unit.id, "amount": drain, "hp": src.hp})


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
			dst.statuses.erase("sleep")
			dst.apply_debuff(item)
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
