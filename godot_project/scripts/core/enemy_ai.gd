extends RefCounted
## Deterministic planning. Re-score against the live board after every command,
## so later attackers see opened squares, lost counters and weakened defenses.

const State := preload("res://scripts/core/battle_state.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const Combat := preload("res://scripts/core/combat.gd")


static func alert(s: State, attacked: Unit = null) -> void:
	var groups: Dictionary = {}
	if attacked != null and attacked.ai == "squad_linked" and attacked.squad != "":
		groups[attacked.squad] = true
	var allies: Array[Unit] = s.living("player")
	for enemy: Unit in s.living("enemy"):
		if enemy.active:
			continue
		var area: Dictionary = Actions.threat(s, enemy)
		var triggered: bool = enemy == attacked
		for ally: Unit in allies:
			if area.has(ally.pos):
				triggered = true
				break
		if triggered:
			enemy.active = true
			if enemy.ai == "squad_linked" and enemy.squad != "":
				groups[enemy.squad] = true
	for enemy: Unit in s.living("enemy"):
		if enemy.ai == "squad_linked" and groups.has(enemy.squad):
			enemy.active = true


static func choose(s: State) -> Dictionary:
	var best: Dictionary = {}
	var marchers: Array[Unit] = []
	for enemy: Unit in s.living("enemy"):
		if not s.ready(enemy) or not enemy.active:
			continue
		if enemy.spawn.get("saboteur", false) and enemy.stance.is_empty():
			for id: String in s.bridges:
				var bridge: Dictionary = s.bridges[id]
				if bridge.enemy_operable and bridge.down and s.bridge_clear(id) and s.destinations(enemy).has(bridge.lever):
					var plan := Actions.forecast_from(s, enemy, bridge.lever, Grid.NONE, enemy.equipped)
					if not plan.is_empty():
						plan.kind = "bridge"
						plan.bridge = id
						return plan
		if enemy.spawn.has("capture_id"):
			var point: Vector2i = s.bases[enemy.spawn.capture_id]
			if s.destinations(enemy).has(point):
				return Actions.forecast_from(s, enemy, point, Grid.NONE, enemy.equipped)
		var choice: Dictionary = best_action(s, enemy)
		if choice.is_empty():
			if enemy.ai in ["squad_linked", "range_triggered", "charge"]:
				marchers.append(enemy)
			continue
		if best.is_empty() or choice.priority > best.priority or \
				(choice.priority == best.priority and choice.score > best.score):
			best = choice
	if not best.is_empty():
		if not s.units[best.unit].spawn.has("capture_id") and best.get("end_pos", best.to) == best.to:
			_add_canto(s, best)
		return best
	for unit: Unit in marchers:
		var move: Dictionary = _advance(s, unit)
		if not move.is_empty():
			return move
	return {}


static func best_action(s: State, enemy: Unit) -> Dictionary:
	var special: Dictionary = _boss_action(s, enemy)
	if not special.is_empty() or not enemy.stance.is_empty():
		return special
	var best: Dictionary = {}
	var origins: Dictionary = s.destinations(enemy)
	for choice: Dictionary in Actions.options(enemy):
		var item: Dictionary = enemy.weapon(choice.slot)
		var targets: Array[Unit] = s.living("enemy" if item.kind == "heal" else "player")
		for other: Unit in targets:
			if other == enemy or (item.kind == "heal" and other.hp == other.stats.hp):
				continue
			for pos: Vector2i in origins:
				if not s.grid.in_range(pos, other.pos, item, s.data.arts.get(choice.art, {})):
					continue
				var plan: Dictionary = Actions.forecast_from(s, enemy, pos, other.pos, choice.slot, choice.art, true)
				if plan.is_empty() or not _score(s, plan, other, origins[pos]):
					continue
				if best.is_empty() or plan.score > best.score:
					best = plan
	return best


static func _score(s: State, plan: Dictionary, other: Unit, cost: int) -> bool:
	# Score selects a target for this unit. Priority separately orders the squad.
	var terrain: Dictionary = s.grid.tile(plan.to)
	var value: int = int(terrain.def_bonus) * 4 + int(terrain.avoid_bonus) - cost
	plan.priority = 1
	match plan.kind:
		"heal":
			plan.priority = 3
			value += int(plan.amount) * 100 + (50 if other.id == s.boss_id else 0)
		"status":
			if plan.hit == 0:
				return false
			plan.priority = 6
			value += 200000 + int(plan.hit) + s.movement_budget(other) * 10
		"attack":
			var line: Dictionary = plan.attack
			var setup: bool = plan.target_broken or plan.shield_break
			var debuff: bool = false
			var poison := 0
			for event: Dictionary in plan.post_combat:
				if event.target == other.id:
					if event.kind == "seal_def" and not other.timed.has("seal_def"):
						debuff = true
					if event.kind == "poison_strike":
						poison = event.amount
			for stat: String in line.debuff:
				if line.debuff[stat] > other.debuffs.get(stat, 0):
					debuff = true
			if (line.hit == 0 or (line.total == 0 and not setup and not debuff)) and poison == 0:
				return false
			if plan.target_hp == 0:
				value += 1000000
				plan.priority = 4
			elif setup or not plan.countered:
				value += 100000
			if debuff:
				plan.priority = 6
			elif setup:
				plan.priority = 5
			value += (int(line.total) + poison) * 200 + int(line.hit) - int(plan.counter.get("total", 0)) * 2
			if plan.art != "":
				value -= 1
		_:
			return false
	plan.score = value
	return true


static func _boss_action(s: State, boss: Unit) -> Dictionary:
	if boss.ultimate.is_empty() or boss.shield_broken():
		return {}
	var plan: Dictionary = Actions.forecast_from(s, boss, boss.pos, Grid.NONE, boss.equipped)
	if not boss.stance.is_empty() and s.turn >= boss.stance.due:
		plan.kind = "ultimate" if boss.can_use_art(boss.ultimate.art_id) else "cancel"
		plan.priority = 7
		plan.score = 0
		return plan
	if boss.stance.is_empty() and boss.can_use_art(boss.ultimate.art_id):
		for pos: Vector2i in Combat.ultimate_cells(s, boss):
			var target: Unit = s.unit_at(pos)
			if target != null and target.team != boss.team:
				plan.kind = "telegraph"
				plan.priority = 2
				plan.score = 0
				return plan
	return {}


## Route to an unoccupied firing square, not into the target. Allied units
## may be crossed but neither a movement endpoint nor the goal can overlap.
static func _advance(s: State, unit: Unit) -> Dictionary:
	var options: Array[Dictionary] = Actions.options(unit)
	var occupied: Dictionary = s.occupancy(unit)
	var reachable: Dictionary = s.destinations(unit)
	if options.is_empty() or reachable.size() <= 1:
		return {}
	if unit.spawn.has("capture_id"):
		var goal: Vector2i = s.bases[unit.spawn.capture_id]
		var approach := occupied.duplicate()
		approach.erase(goal)
		var path := s.grid.path(unit.pos, goal, unit.job.movement, 9999, approach)
		path.reverse()
		for pos: Vector2i in path:
			if pos != unit.pos and reachable.has(pos):
				return Actions.forecast_from(s, unit, pos, Grid.NONE, unit.equipped)
		# A completely sealed approach requires attacking the blocking line.
	var best_cost: int = 2147483647
	var next: Vector2i = unit.pos
	# A pursuing squad can have dozens of candidate firing cells across a
	# canal. Reject unreachable / no-better cells with one flood. Retain the
	# existing A* tie order for the actual route and the movement endpoint.
	var costs := s.grid.reachable(unit.pos, unit.job.movement, 9999, occupied)
	for other: Unit in s.living("player"):
		for option: Dictionary in options:
			var item: Dictionary = unit.weapon(option.slot)
			if option.art != "" or item.kind == "heal":
				continue
			# Starts close first. Include a possible downhill bow shot.
			var radius: int = int(item.max) + int(item.family == "bow")
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius + absi(dy), radius - absi(dy) + 1):
					var goal: Vector2i = other.pos + Vector2i(dx, dy)
					if costs.get(goal, 2147483647) >= best_cost or not s.grid.in_range(goal, other.pos, item):
						continue
					var plan: Dictionary = Actions.forecast_from(s, unit, goal, other.pos, option.slot, "", true)
					if plan.is_empty() or not _score(s, plan, other, 0):
						continue
					var route: Array[Vector2i] = s.grid.path(unit.pos, goal, unit.job.movement, best_cost, occupied)
					if route.is_empty():
						continue
					var cost: int = costs[goal]
					var stop: Vector2i = unit.pos
					for i: int in range(1, route.size()):
						if reachable.has(route[i]):
							stop = route[i]
					if stop != unit.pos and cost < best_cost:
						next = stop
						best_cost = cost
	if next == unit.pos:
		return {}
	return Actions.forecast_from(s, unit, next, Grid.NONE, unit.equipped)


static func _add_canto(s: State, plan: Dictionary) -> void:
	var unit: Unit = s.units[plan.unit]
	if not unit.job.has("canto"):
		return
	var spent: int = s.destinations(unit)[plan.to]
	var best: int = -1
	for pos: Vector2i in s.canto(unit, plan.to, spent):
		var distance: int = 9999
		for player: Unit in s.living("player"):
			distance = mini(distance, Grid.distance(pos, player.pos))
		if distance > best:
			best = distance
			plan.canto = pos
