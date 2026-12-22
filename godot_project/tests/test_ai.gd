extends "res://tests/test_suite.gd"


func test_danger_union_roles_and_squad_activation() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var original: Dictionary = s.snapshot()
	var danger: Dictionary = b.danger_zone()
	eq(s.snapshot(), original, "danger is pure")
	check("e_h1_archer" in danger[Vector2i(4, 5)], "guard archer shoots downhill to three")
	check(not "e_h1_archer" in danger.get(Vector2i(4, 6), []), "guard cannot chase")
	check(not "e_h2_mage" in danger.get(Vector2i(10, 5), []), "mage gets no third tile")
	check(not "e_g2_cleric" in danger[Vector2i(7, 1)], "healer excluded")
	check(danger[s.units[s.hero_id].pos].size() >= 2, "overlapping threats")
	for enemy: Unit in s.living("enemy"):
		for cell: Vector2i in Actions.threat(s, enemy):
			check(enemy.id in danger.get(cell, []), "batch contains exact single-unit threat")
	check(not s.units.e_a1_axe.active and not s.units.e_b1_armor.active, "linked units dormant")
	b.act("ally_cleric", s.units.ally_cleric.pos)
	for enemy: Unit in s.living("enemy"):
		if enemy.squad == "squad_a":
			check(enemy.active, "A triggered")
		elif enemy.squad == "squad_b":
			check(not enemy.active, "B still dormant")
	check(b.act(s.hero_id, Vector2i(6, 7), Vector2i(6, 6)), "chip front line")
	if s.units.e_a1_axe.alive():
		check(b.act("ally_archer", Vector2i(6, 8), Vector2i(6, 6)), "open lane for B")
	check(not s.units.e_a1_axe.alive(), "front blocker removed")
	for enemy: Unit in s.living("enemy"):
		if enemy.squad == "squad_b":
			check(enemy.active, "B now linked")
	return true


func test_charge_range_trigger_and_no_same_turn_reinforcement() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var unit: Unit = s.units.e_b2_sword
	isolate(s, [s.hero_id, unit.id])
	unit.ai = "range_triggered"
	unit.active = false
	enemy_phase(b)
	eq(unit.pos, unit.home, "outside range")
	s.units[s.hero_id].pos = Vector2i(6, 6)
	b.end_turn()
	check(unit.active, "entered attack range")
	check(b.enemy_step() and unit.acted, "range trigger acts")
	var charge: Battle = Battle.new()
	s = charge.state
	unit = s.units.e_b2_sword
	isolate(s, [s.hero_id, unit.id])
	unit.ai = "charge"
	unit.active = true
	unit.spawn_turn = s.turn
	check(Actions.threat(s, unit).is_empty(), "no spawn turn threat")
	enemy_phase(charge)
	eq(unit.pos, unit.home, "inactive until next enemy phase")
	enemy_phase(charge)
	check(unit.pos != unit.home and unit.pos.y > unit.home.y, "charges via bridge")
	return true


func test_guard_formation_and_healer() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var archer: Unit = s.units.e_h1_archer
	var guard: Unit = s.units.e_g1_lance
	var healer: Unit = s.units.e_g2_cleric
	var boss: Unit = s.units[s.boss_id]
	var hero: Unit = s.units[s.hero_id]
	isolate(s, [hero.id, archer.id, guard.id, healer.id, boss.id])
	hero.pos = Vector2i(4, 5)
	boss.hp = 10
	var start_uses: int = healer.durability()
	var events: Array = enemy_phase(b)
	eq(archer.pos, archer.home, "guard holds post")
	check(archer.durability() < 40, "guard attacks in range")
	eq(guard.pos, guard.home, "formation does not pursue")
	eq(boss.hp, 34, "fort 8 then staff 16")
	eq(healer.durability(), start_uses - 1, "enemy staff uses")
	check(not events.is_empty(), "enemy actions")
	hero.pos = Vector2i(5, 2)
	var plan: Dictionary = AI.best_action(s, guard)
	check(not plan.is_empty() and Grid.distance(guard.home, plan.to) <= 1, "limited formation move")
	eq(plan.art, "thrust", "finite enemy art")
	guard.art_uses.thrust = 0
	eq(AI.best_action(s, guard).art, "", "exhausted enemy art disabled")
	return true


func test_zero_wall_and_debuff_before_breaker_before_finisher() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var wall: Unit = s.units.ally_armor_axe
	var ninja: Unit = s.units.e_a2_sword
	isolate(s, [wall.id, ninja.id])
	wall.pos = Vector2i(8, 7)
	wall.stats.def = 40
	enemy_phase(b)
	eq(ninja.durability(), 40, "no 0 damage waste")
	eq(wall.hp, int(wall.stats.hp), "wall intact")
	arm(ninja, "shuriken", "shinobi")
	s.data.weapons.shuriken.hit = 200
	enemy_phase(b)
	eq(ninja.durability(), 38, "0 with useful debuff is legal, including speed follow")
	eq(wall.debuffs.def, 3, "postcombat debuff")
	wall.apply_debuff(ninja.weapon())
	eq(wall.debuffs.def, 3, "max, no stacking")
	s.change_phase()
	eq(wall.debuffs.def, 2, "decay one per turn")

	b = Battle.new()
	s = b.state
	isolate(s, ["ally_lance", "e_a1_axe", "e_a2_sword", "e_a3_lance"])
	ninja = s.units.e_a2_sword
	arm(ninja, "shuriken", "shinobi")
	s.data.weapons.shuriken.hit = 200
	s.data.weapons.iron_axe.hit = 200
	var target: Unit = s.units.ally_lance
	target.pos = Vector2i(7, 7)
	target.hp = 100
	target.stats.spd = 5
	b.end_turn()
	eq(AI.choose(s).unit, ninja.id, "debuffer first")
	b.enemy_step()
	eq(AI.choose(s).unit, "e_a1_axe", "breaker second")
	b.enemy_step()
	check(target.broken == 1, "target broken")
	eq(AI.choose(s).unit, "e_a3_lance", "finisher last")
	b.enemy_step()
	check(not s.events.any(func(event: Dictionary) -> bool: return event.unit == target.id), "no retaliation")
	return true


func test_status_staff_first_then_attack_and_expiry() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	isolate(s, [s.hero_id, "e_a1_axe", "e_a2_sword"])
	var caster: Unit = s.units.e_a2_sword
	var hero: Unit = s.units[s.hero_id]
	arm(caster, "freeze_staff", "cleric", 1)
	caster.ai = "objective_status"
	caster.active = true
	hero.pos = Vector2i(7, 7)
	hero.hp = 100
	b.end_turn()
	check(b.enemy_step() and caster.acted, "status before damaging attack")
	eq(caster.inventory.size(), 0, "limited staff consumed")
	eq(hero.movement_points(), 0, "frozen")
	enemy_phase(b)
	eq(s.destinations(hero), {hero.pos: 0}, "cannot move on player phase")
	b.end_turn()
	eq(hero.movement_points(), 5, "expires after affected phase")
	return true


func test_kill_priority_and_enemy_canto() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var foe: Unit = s.units.e_a3_lance
	var hero: Unit = s.units[s.hero_id]
	var ally: Unit = s.units.ally_archer
	isolate(s, [hero.id, ally.id, foe.id])
	hero.pos = Vector2i(7, 7)
	ally.pos = Vector2i(6, 6)
	ally.hp = 1
	foe.job = s.data.jobs.cavalier
	foe.stats.mov = 6
	s.data.weapons.iron_lance.hit = 200
	b.end_turn()
	var choice: Dictionary = AI.choose(s)
	eq(choice.other, ally.id, "lethal overrides advantageous attack on hero")
	check(choice.has("canto"), "AI plans canto")
	check(Grid.distance(choice.to, choice.canto) <= 2, "enemy canto cap")
	check(b.enemy_step() and not ally.alive(), "kill")
	eq(foe.pos, choice.canto, "applied after combat")
	return true


func test_telegraph_locked_area_dodge_and_release() -> bool:
	for dodge: bool in [true, false]:
		var b: Battle = Battle.new()
		var s: State = b.state
		var boss: Unit = s.units[s.boss_id]
		var hero: Unit = s.units[s.hero_id]
		isolate(s, [hero.id, boss.id])
		hero.pos = Vector2i(7, 2)
		hero.hp = 100
		s.data.weapons.steel_axe.hit = 200
		var uses: int = boss.durability()
		enemy_phase(b)
		eq(hero.hp, 100, "no surprise attack")
		eq(s.turn, 2, "full player phase to respond")
		eq(boss.stance.due, s.turn, "announced one turn ago")
		eq(boss.stance.area, [Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2)], "front three")
		eq(Actions.threat(s, boss).size(), 3, "only warned cells")
		if dodge:
			check(b.act(hero.id, Vector2i(7, 4)), "evade")
		enemy_phase(b)
		eq(boss.durability(), uses - 6, "one cost for whole area")
		eq(boss.art_uses.boss_cleave_smash, 2, "finite ultimate")
		eq(hero.hp == 100, dodge, "hits only locked area")
		check(boss.stance.is_empty(), "stance ended")
	return true


func test_actual_telegraph_cancel_by_commands() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var boss: Unit = s.units[s.boss_id]
	var hero: Unit = s.units[s.hero_id]
	var mage: Unit = s.units.ally_mage
	isolate(s, [hero.id, boss.id, mage.id])
	hero.pos = Vector2i(7, 2)
	mage.pos = Vector2i(7, 3)
	s.data.weapons.iron_sword.hit = 200
	s.data.weapons.fire_tome.hit = 200
	enemy_phase(b)
	check(not boss.stance.is_empty(), "stance active")
	check(b.act(hero.id, hero.pos, boss.pos), "two sword hits")
	eq(boss.shields, 1, "one shield")
	check(b.act(mage.id, mage.pos, boss.pos), "fire")
	check(boss.shield_broken() and boss.stance.is_empty(), "canceled on third hit")
	check(s.events.any(func(e: Dictionary) -> bool: return e.kind == "cancel"), "cancel event")
	var events: Array = enemy_phase(b)
	check(not events.any(func(e: Dictionary) -> bool: return e.kind == "ultimate"), "no ultimate")
	eq(boss.art_uses.boss_cleave_smash, 3, "no execution cost")
	return true
