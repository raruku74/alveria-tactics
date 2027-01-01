extends "res://tests/test_suite.gd"


func test_speed_damage_and_follow_threshold() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var axe: Unit = s.units.e_a1_axe
	axe.pos = Vector2i(7, 9)
	var line: Dictionary = Math.profile(s, hero, axe, hero.pos, axe.pos, hero.weapon(), axe.weapon())
	eq(line.speed, 11, "14 - (5 - floor(10/5))")
	eq(line.target_speed, 2, "axe weight")
	eq(line.damage, 11, "10 + 5 + 1 - 5")
	eq(line.avoid, 6, "2 * AS + LCK")
	eq(line.hit, 100, "display capped")
	eq(line.crit, 4, "floor(SKL/2) - target luck")
	var back: Dictionary = Math.profile(s, axe, hero, axe.pos, hero.pos, axe.weapon(), hero.weapon())
	eq(back.hit, 44, "75 + 14 + 1 - 15 - 31")
	eq(back.damage, 10, "triangle disadvantage")
	hero.stats.spd = 8
	check(not Math.profile(s, hero, axe, hero.pos, axe.pos, hero.weapon(), axe.weapon()).follow, "AS+3 single")
	hero.stats.spd = 9
	check(Math.profile(s, hero, axe, hero.pos, axe.pos, hero.weapon(), axe.weapon()).follow, "AS+4 double")
	hero.stats.str = 9
	eq(Math.speed(hero, hero.weapon()), 5, "relief floors")
	hero.stats.str = 60
	eq(Math.speed(hero, hero.weapon()), 9, "no negative weight penalty")
	hero.accessory_id = "buckler"
	hero.stats.str = 10
	eq(Math.speed(hero, hero.weapon()), 5, "shield weight")
	return true


func test_two_rn_and_crit_multiplier() -> bool:
	var count: int = 0
	for a: int in 100:
		for b: int in 100:
			count += int(Math.two_rn(50, a, b))
	eq(count, 5050, "50%: all 10,000 ordered pairs")
	check(not Math.two_rn(0, 0, 0), "zero always misses")
	check(Math.two_rn(100, 99, 99), "100 always lands")
	check(not Math.two_rn(70, 80, 60) and Math.two_rn(70, 79, 60), "strict 2RN cutoff")
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var axe: Unit = s.units.e_a1_axe
	s.data.weapons.iron_sword.crit = 100
	var result: Dictionary = Combat.exchange(s, hero, axe, Vector2i(6, 7), 0, {}, true)
	eq(result.attack.strikes, [33], "critical triples damage, lethal prevents follow")
	eq(s.events[0].rn.size(), 3, "logged hit pair + crit")
	check(s.events[0].critical and not axe.alive(), "critical kill")
	return true


func test_physical_and_magic_triangles() -> bool:
	var d: Data = Data.new()
	for cycle: Array in [["sword", "axe", "lance"], ["fire", "wind", "thunder"]]:
		for i: int in 3:
			eq(d.triangle(cycle[i], cycle[(i + 1) % 3]), 1, "advantage")
			eq(d.triangle(cycle[(i + 1) % 3], cycle[i]), -1, "inverse")
	for family: String in ["fire", "wind", "thunder", "ice"]:
		eq(d.triangle(family, "light"), 1, "anima > light")
		eq(d.triangle("dark", family), 1, "dark > anima")
		eq(d.triangle(family, "dark"), -1, "anima < dark")
	eq(d.triangle("light", "dark"), 1, "light > dark")
	for family: String in ["fire", "wind", "thunder"]:
		eq(d.triangle("ice", family), 0, "ice outside minor triangle")
	for family: String in ["bow", "crossbow", "gauntlet", "hidden", "fire", "sword"]:
		eq(d.triangle("sword", family), 0, "neutral")
	eq(d.triangle(d.weapons.katana.family, "axe"), 1, "katana")
	eq(d.triangle(d.weapons.naginata.family, "sword"), 1, "naginata")
	eq(d.weapons.yumi.family, "bow", "yumi")
	return true


func test_effective_damage_and_magic() -> bool:
	var s: State = State.new(Data.new())
	var caster: Unit = s.units.ally_mage
	var target: Unit = s.units.e_b1_armor
	var line: Dictionary = Math.profile(s, caster, target, caster.pos, target.pos, caster.weapon(), target.weapon())
	eq(line.damage, 14, "MAG + Mt - RES")
	check(not line.breaks, "ordinary armor immune")
	# The map's gatekeeper explicitly carries break_immune on top of its class.
	target = s.units.e_a2_sword
	for pair: Array in [["iron_bow", "pegasus_knight"], ["wind_tome", "pegasus_knight"],
			["horseslayer", "cavalier"], ["armorslayer", "armor_knight"], ["light_tome", "fighter"]]:
		target.job = s.data.jobs[pair[1]]
		target.spawn.monster = pair[0] == "light_tome"
		var item: Dictionary = s.data.weapons[pair[0]]
		var attack: Dictionary = Math.profile(s, caster, target, caster.pos, target.pos, item, item)
		var power: int = caster.stats.mag if item.kind == "magic" else caster.stats.str
		eq(attack.attack, power + int(item.might) * 3, "effective triples might only")
		check(attack.effective, "effective " + str(pair[0]))
		eq(attack.breaks, pair[1] != "armor_knight", "effective and armor immunity")
		var unarmed := Math.profile(s, caster, target, caster.pos, target.pos, item, {})
		check(unarmed.effective and not unarmed.breaks, "effective against unarmed without break")
	target.job = s.data.jobs.pegasus_knight
	target.accessory_id = "sky_guard"
	check(not Math.effective(s.data.weapons.wind_tome, target), "charm")
	return true


func test_height_terrain_and_counter() -> bool:
	var s: State = State.new(Data.new())
	var a: Unit = s.units.ally_mage
	var b: Unit = s.units.e_h2_mage
	var high: Vector2i = Vector2i(10, 2)
	var low: Vector2i = Vector2i(10, 4)
	a.stats.skl = 0
	b.stats.skl = 0
	var flat: Dictionary = Math.profile(s, a, b, low, Vector2i(9, 4), a.weapon(), b.weapon())
	var up: Dictionary = Math.profile(s, a, b, low, high, a.weapon(), b.weapon())
	eq(up.hit, flat.hit - 5, "low hit")
	eq(up.damage, flat.damage, "low damage unchanged")
	eq(up.crit, flat.crit, "no height crit")
	var down: Dictionary = Math.profile(s, a, b, high, Vector2i(6, 8), a.weapon(), b.weapon())
	eq(down.hit, flat.hit + 10, "two tiers non-cumulative hit")
	eq(down.damage, flat.damage + 1, "two tiers non-cumulative damage")
	var result: Dictionary = Combat.exchange(s, a, b, low, 0)
	eq(result.attack.height_hit, -5, "origin in preview")
	eq(result.counter.height_hit, 10, "counter evaluates reverse slope")
	var other: Dictionary = s.data.weapons.iron_lance
	var pillar: Dictionary = Math.profile(s, a, b, low, Vector2i(10, 5), other, {})
	eq(pillar.defense, int(b.stats.def) + 1, "pillar DEF")
	eq(pillar.avoid, int(b.stats.spd) * 2 + int(b.stats.lck) + 20, "pillar avoid")
	var throne: Dictionary = Math.profile(s, a, b, high, Vector2i(7, 1), other, {})
	eq(throne.defense, int(b.stats.def) + 2, "fort DEF")
	return true


func test_normal_break_directions_expiry_and_miss() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var axe: Unit = s.units.e_a1_axe
	hero.pos = Vector2i(6, 7)
	axe.hp = 120
	var first: Dictionary = Combat.exchange(s, hero, axe, hero.pos, 0, {}, true)
	check(first.can_reply and not first.countered, "break prevents immediate counter")
	eq(axe.broken, 1, "one further combat")
	var lance: Unit = s.units.ally_lance
	var second: Dictionary = Combat.exchange(s, lance, axe, hero.pos, 0, {}, true)
	check(not second.countered and axe.broken == 0, "next combat blocked, then expires")
	var third: Dictionary = Combat.exchange(s, lance, axe, hero.pos, 0)
	check(third.countered, "counter returns")
	s.data.weapons.iron_axe.hit = 200
	axe.pos = Vector2i(6, 9)
	lance.hp = 100
	var foe: Dictionary = Combat.exchange(s, axe, lance, axe.pos, 0, {}, true)
	check(not foe.countered and lance.broken == 1, "enemy can break player")
	hero.pos = Vector2i(7, 9)
	s.data.weapons.iron_sword.hit = -200
	var miss: Dictionary = Combat.exchange(s, hero, axe, hero.pos, 0, {}, true)
	check(miss.countered and axe.broken == 0, "miss does not break")
	var armor: Unit = s.units.ally_armor_axe
	var sword: Unit = s.units.e_a2_sword
	armor.hp = 100
	s.data.weapons.iron_sword.hit = 200
	var guarded: Dictionary = Combat.exchange(s, sword, armor, Vector2i(8, 9), 0, {}, true)
	check(guarded.countered and armor.broken == 0, "player armor immune")
	return true


func test_boss_shields_priority_cancel_and_recovery() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var boss: Unit = s.units[s.boss_id]
	hero.pos = Vector2i(7, 2)
	hero.hp = 100
	s.data.weapons.iron_sword.hit = 200
	s.data.weapons.iron_sword.no_crit = true
	Combat.telegraph(s, boss)
	check(boss.job.break_immune and not boss.break_immune(), "shields supersede armor")
	var first: Dictionary = Combat.exchange(s, hero, boss, hero.pos, 0, {}, true)
	check(first.countered and boss.shields == 1, "two weak hits remove two")
	check(not boss.stance.is_empty(), "partial shields keep ultimate")
	var second: Dictionary = Combat.exchange(s, hero, boss, hero.pos, 0, {}, true)
	eq(second.attack.strikes, [4, 6], "break hit then vulnerable follow")
	check(second.shield_break and not second.countered, "last shield denies counter")
	check(boss.stance.is_empty() and boss.shield_broken(), "forced cancel")
	var again: Dictionary = Combat.exchange(s, hero, boss, hero.pos, 0)
	eq(again.attack.damage, 6, "post-break 1.5x")
	s.change_phase()
	check(boss.shield_broken(), "remainder of round")
	s.change_phase()
	eq(boss.shields, 3, "reset next turn")
	var lance: Unit = s.units.ally_lance
	var neutral: Dictionary = Combat.exchange(s, lance, boss, hero.pos, 0)
	eq(neutral.target_shields, 3, "resists non-weakness")
	check(Combat.exchange(s, lance, boss, hero.pos, 0, s.data.arts.thrust).attack.shred, "art weakness")
	check(Combat.exchange(s, s.units.ally_mage, boss, hero.pos, 0).attack.shred, "fire weakness")
	return true


func test_multi_strike_limits_and_throwing_weapons() -> bool:
	for id: String in ["javelin", "hand_axe", "piercing_crossbow"]:
		var s: State = State.new(Data.new())
		var src: Unit = s.units.ally_lance
		var dst: Unit = s.units.e_b1_armor
		var job: String = "crossbowman" if id == "piercing_crossbow" else "armor_knight"
		arm(src, id, job)
		src.stats.spd = 60
		src.stats.skl = 100
		var line: Dictionary = Combat.exchange(s, src, dst, Vector2i(7, 6), 0).attack
		eq(line.strikes.size(), 1, "throw/crossbow cannot follow")
		if id != "piercing_crossbow":
			eq(line.crit, 0, "throw cannot crit")
		else:
			eq(line.defense, 6, "50% pierce")
	for id: String in ["brave_sword", "gauntlets"]:
		var s: State = State.new(Data.new())
		var a: Unit = s.units[s.hero_id]
		var b: Unit = s.units.e_a2_sword
		arm(a, id, "lord" if id == "brave_sword" else "brawler")
		a.pos = Vector2i(8, 7)
		b.hp = 100
		a.hp = 100
		a.stats.spd = 40
		var attack: Dictionary = Combat.exchange(s, a, b, a.pos, 0)
		eq(attack.attack.strikes.size(), 4, "double volley + follow")
		var counter: Dictionary = Combat.exchange(s, b, a, b.pos, 0)
		eq(counter.counter.strikes.size(), 2, "counter one + speed follow")
		a.inventory[0].uses = 1
		var last: Dictionary = Combat.exchange(s, a, b, a.pos, 0, {}, true)
		eq(last.attack.strikes.size(), 1, "limited by durability")
		eq(a.inventory.size(), 0, "empty item removed")
	return true


func test_combat_art_and_special_breakage() -> bool:
	var s: State = State.new(Data.new())
	var a: Unit = s.units[s.hero_id]
	var b: Unit = s.units.e_a1_axe
	var art: Dictionary = s.data.arts.heavy_slash
	var plan: Dictionary = Combat.exchange(s, a, b, Vector2i(6, 7), 0, art, true)
	eq(plan.attack.strikes.size(), 1, "no follow after art")
	eq(a.durability(), 37, "cost 3")
	a.inventory[0].uses = 2
	check(not a.can_use_art(art.id), "insufficient uses")
	arm(a, "regalia", "lord", 1)
	Combat.exchange(s, a, b, Vector2i(6, 7), 0, {}, true)
	eq(a.inventory.size(), 1, "S-rank retained")
	eq(a.weapon().might, 1, "broken might")
	check(not a.can_use_art(art.id), "no art on broken weapon")
	return true


func test_combo_shield_cap_miracle_and_personal_equipment() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var boss: Unit = s.units[s.boss_id]
	hero.pos = Vector2i(7, 2)
	arm(hero, "gauntlets", "brawler")
	hero.stats.spd = 40
	boss.spawn.shield_weaknesses.append("gauntlet")
	s.data.weapons.gauntlets.hit = 200
	var plan: Dictionary = Combat.exchange(s, hero, boss, hero.pos, 0)
	eq(plan.attack.strikes.size(), 4, "four blows")
	eq(plan.target_shields, 2, "gauntlets cap at one shield")
	hero.accessory_id = "miracle_ring"
	hero.hp = 15
	hero.stats.def = 0
	s.data.weapons.steel_axe.hit = 200
	var visible: Dictionary = Combat.exchange(s, boss, hero, boss.pos, 0)
	eq(visible.target_hp, 1, "lethal from 50% predicted to survive")
	check(visible.target_miracle and not hero.miracle_used, "preview keeps miracle")
	Combat.exchange(s, boss, hero, boss.pos, 0, {}, true)
	check(hero.miracle_used and hero.hp == 1, "miracle consumed")
	hero.hp = 15
	Combat.exchange(s, boss, hero, boss.pos, 0, {}, true)
	eq(hero.hp, 0, "cannot survive twice")
	var ally: Unit = s.units.ally_archer
	s.data.weapons.iron_bow.personal = true
	ally.inventory[0].uses = 1
	ally.spend()
	ally.clear_spent()
	check(ally.inventory.size() == 1 and ally.weapon().broken, "personal stays broken")
	return true


func test_miss_cost_aptitude_and_debuff_effects() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var target: Unit = s.units.e_a2_sword
	hero.spec.aptitudes = ["sword"]
	s.data.weapons.iron_sword.hit = -200
	Combat.exchange(s, hero, target, Vector2i(8, 7), 0, s.data.arts.heavy_slash, true)
	eq(hero.durability(), 37, "missed art still costs three")
	check(is_equal_approx(hero.proficiency.sword, 62.3), "miss + art and fractional aptitude")
	var mage: Unit = s.units.ally_mage
	arm(mage, "ice_tome")
	s.data.weapons.ice_tome.hit = 200
	target.hp = 100
	var before: int = target.movement_points()
	var old: Dictionary = Math.profile(s, mage, target, Vector2i(8, 8), target.pos, mage.weapon(), target.weapon())
	Combat.exchange(s, mage, target, Vector2i(8, 8), 0, {}, true)
	var now: Dictionary = Math.profile(s, mage, target, Vector2i(8, 8), target.pos, mage.weapon(), target.weapon())
	eq(target.movement_points(), before - 2, "ice slows")
	eq(now.avoid, old.avoid - 10, "ice lowers avoid")
	target.decay()
	eq(target.movement_points(), before - 1, "one point recovers")
	return true


func test_adjacent_skills_apply_at_preview_destination() -> bool:
	var s: State = State.new(Data.new())
	var captain: Unit = s.units.e_a3_lance
	var hero: Unit = s.units[s.hero_id]
	var guard: Unit = s.units.e_g1_lance
	var alone: Dictionary = Math.profile(s, hero, captain, Vector2i(7, 6), captain.pos, hero.weapon(), captain.weapon())
	s.units.e_b1_armor.pos = Vector2i(4, 5)
	var open: Dictionary = Math.profile(s, hero, captain, Vector2i(7, 6), captain.pos, hero.weapon(), captain.weapon())
	eq(alone.defense, open.defense + 1, "adjacent guard")
	var near: Dictionary = Math.profile(s, guard, hero, guard.pos, Vector2i(6, 2), guard.weapon(), hero.weapon())
	var far: Dictionary = Math.profile(s, guard, hero, Vector2i(5, 1), Vector2i(6, 2), guard.weapon(), hero.weapon())
	eq(near.attack, far.attack + 1, "leaving formation loses STR")
	eq(near.hit, far.hit + 5, "leaving formation loses hit")
	return true


func test_downhill_bow_counter_and_siege_range() -> bool:
	var s: State = State.new(Data.new())
	var a: Unit = s.units.ally_archer
	var b: Unit = s.units.e_h1_archer
	arm(a, "longbow")
	a.pos = Vector2i(4, 5)
	var p: Dictionary = Combat.exchange(s, a, b, a.pos, 0)
	check(p.countered, "high guard returns fire at range 3")
	eq(p.attack.height_hit, -5, "low shooter")
	eq(p.counter.height_hit, 10, "high bow")
	eq(p.counter.height_damage, 1, "bonus damage on counter")
	eq(p.counter.range_bonus, 1, "display extended retaliation range")
	b.pos = Vector2i(7, 5)
	check(not Combat.exchange(s, a, b, a.pos, 0).can_reply, "level 2-range bow cannot counter")
	var siege: Dictionary = s.data.weapons.meteor
	check(not s.grid.in_range(Vector2i(7, 1), Vector2i(7, 3), siege), "siege min range")
	check(s.grid.in_range(Vector2i(7, 1), Vector2i(7, 11), siege), "siege max range")
	check(not s.grid.in_range(Vector2i(7, 1), Vector2i(6, 11), siege), "no magic height range bonus")
	return true
