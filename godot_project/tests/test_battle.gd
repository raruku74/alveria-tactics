extends "res://tests/test_suite.gd"

const Suspend := preload("res://scripts/core/battle_suspend.gd")


func test_validate_preview_and_action_boundary() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var before: Dictionary = s.snapshot()
	var hero: Unit = s.units[s.hero_id]
	var to: Vector2i = Vector2i(6, 7)
	var enemy: Vector2i = Vector2i(6, 6)
	check(not b.act("unknown", to), "unknown unit")
	check(not b.act("e_a1_axe", enemy), "cannot drive enemy")
	check(not b.act(hero.id, enemy), "occupied")
	check(not b.act(hero.id, Vector2i(7, 2)), "unreachable")
	check(not b.act(hero.id, to, Vector2i(8, 6)), "out of range")
	check(not b.act(hero.id, hero.pos, Vector2i(6, 10)), "no friendly fire")
	check(not b.act(hero.id, to, enemy, 1), "unknown slot")
	check(not b.act(hero.id, to, enemy, 0, "thrust"), "wrong art")
	check(not b.act(hero.id, to, enemy, 0, "boss_cleave_smash"), "no unannounced ultimate")
	check(not b.act(hero.id, to, enemy, 0, "", Vector2i(7, 7)), "no illegal canto")
	var preview: Dictionary = b.preview(hero.id, to, enemy)
	eq(preview.kind, "attack", "move-and-attack forecast")
	eq(preview.cost, 4, "preview movement cost")
	eq(preview.path.front(), hero.pos, "path from real origin")
	eq(preview.path.back(), to, "path to proposed origin")
	check(preview.target_broken, "predicted break")
	eq(s.snapshot(), before, "previews and rejected actions have no side effects")
	eq(b.history.size(), 0, "no spurious history")
	preview.attack.damage = 999
	check(b.act(hero.id, to, enemy), "commit")
	eq(hero.pos, to, "moved")
	eq(b.history.size(), 1, "move + attack = one action")
	eq(s.events[1].amount, 11, "recalculation ignores tampered forecast")
	check(not b.act(hero.id, to), "one action per phase")
	return true


func test_nominal_lethal_keeps_counter_profile_without_rng() -> bool:
	var b := Battle.new()
	var s := b.state
	var hero := s.units[s.hero_id]
	var foe := s.units.e_a2_sword
	isolate(s, [hero.id, foe.id])
	foe.pos = hero.pos + Vector2i.RIGHT
	foe.hp = 1
	foe.buffs.spd = 19
	hero.debuffs.hit = 1
	s.rng.seed = 0
	var before := s.snapshot()
	var stream := s.rng
	s.rng = null # A copied stream would also fail this test.
	var plan := b.preview(hero.id, hero.pos, foe.pos)
	var direct := Actions.forecast_from(s, hero, hero.pos, foe.pos, -1)
	eq(b.preview(hero.id, hero.pos, foe.pos, -1, "", Grid.NONE, false), plan, "no RNG opt-out")
	s.rng = stream
	eq(s.snapshot(), before, "forecast needs no RNG or mutation")
	eq([plan.attack.hit, plan.attack.strikes, plan.target_hp], [62, [11], 0], "nominal lethal")
	check(plan.can_reply and not plan.countered and plan.hp == hero.hp, "risk only, no timeline damage")
	var reply := Math.profile(s, foe, hero, foe.pos, hero.pos, foe.weapon(), hero.weapon(), {}, false)
	eq(plan.counter, reply, "full reverse profile including damage, hit and crit")
	eq(direct.counter, reply, "direct forecast has the same risk")
	check(plan.counter.follow and plan.counter.strikes.is_empty() and plan.counter.total == 0, "potential follow")
	check(b.act(hero.id, hero.pos, foe.pos), "execute uncertain strike")
	var miss: Dictionary = s.events[1]
	eq([miss.rn, miss.hit, miss.amount, foe.hp], [[83, 83, -1], false, 0, 1], "live 2RN miss")
	eq([s.events[2].unit, s.events[3].unit, s.events[3].follow], [foe.id, foe.id, true], "reply and follow")
	var after := s.snapshot()
	var path := "user://test_nominal_%d.bin" % OS.get_process_id()
	var copy := Battle.new()
	check(Suspend.save(b, path) == OK and Suspend.resume(copy, path), "resume after miss")
	eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK, "remove test slot")
	eq(copy.state.snapshot(), after, "resume actual rolls and effects")
	check(copy.rewind() and b.rewind(), "rewind both timelines")
	eq(copy.state.snapshot(), before, "pre-attack stream restored")
	check(copy.act(hero.id, hero.pos, foe.pos), "replay without preview")
	eq(copy.state.snapshot(), after, "same miss and counter rolls")
	foe.broken = 1
	var blocked := b.preview(hero.id, hero.pos, foe.pos)
	check(not blocked.can_reply and blocked.counter.is_empty(), "already broken")
	foe.broken = 0
	arm(foe, "iron_bow", "archer")
	blocked = b.preview(hero.id, hero.pos, foe.pos)
	check(not blocked.can_reply and blocked.counter.is_empty(), "bow cannot reply at one tile")
	arm(foe, "iron_axe", "fighter")
	foe.buffs.clear()
	blocked = b.preview(hero.id, hero.pos, foe.pos)
	check(blocked.attack.hit == 100 and blocked.target_broken and not blocked.can_reply \
			and blocked.counter.is_empty(), "guaranteed break")
	return true


func test_rewind_restores_rng_and_never_refunds_uses() -> bool:
	var b: Battle = Battle.new()
	var start: Dictionary = b.state.snapshot()
	var after: Dictionary = {}
	eq(b.rewinds, 3, "flat 3")
	check(not b.rewind(), "empty history")
	for i: int in 4:
		check(b.act(b.state.hero_id, Vector2i(6, 7), Vector2i(6, 6)), "legal replay")
		if after.is_empty():
			after = b.state.snapshot()
		eq(b.state.snapshot(), after, "same action reproduces rolls and full state")
		if i < 3:
			check(b.rewind(), "rewind")
			eq(b.state.snapshot(), start, "full state restored")
			eq(b.rewinds, 2 - i, "spend one")
	check(not b.rewind(), "no fourth rewind")
	eq(b.state.snapshot(), after, "exhausted rewind no-op")
	return true


func test_staff_and_terrain_healing() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var cleric: Unit = s.units.ally_cleric
	var armor: Unit = s.units.ally_armor_axe
	check(not b.act(cleric.id, cleric.pos, armor.pos), "full HP cannot farm heals")
	check(not b.act(cleric.id, cleric.pos, cleric.pos), "no self-target")
	armor.hp = 10
	cleric.inventory[0].uses = 1
	var plan: Dictionary = b.preview(cleric.id, cleric.pos, armor.pos)
	eq(plan.amount, 19, "heal amount")
	eq(plan.target_hp, 29, "healed HP")
	check(b.act(cleric.id, cleric.pos, armor.pos), "heal")
	eq(armor.hp, 29, "heal applied")
	eq(cleric.inventory.size(), 0, "spent staff disappears")
	eq(cleric.proficiency.staff, 23.0, "heal proficiency")
	check(b.rewind(), "rewind heal")
	eq(armor.hp, 10, "HP restored")
	eq(cleric.durability(), 1, "staff recovered")
	var boss: Unit = s.units[s.boss_id]
	boss.hp = 20
	s.change_phase()
	eq(boss.hp, 28, "fort heals floor(42*20%)")
	s.change_phase()
	eq(boss.hp, 28, "no off-phase healing")
	return true


func test_barricade_damage_open_and_rewind() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var wall: Vector2i = Vector2i(9, 5)
	var archer: Unit = s.units.ally_archer
	var mage: Unit = s.units.ally_mage
	archer.pos = Vector2i(8, 6)
	archer.stats.str = 2
	mage.pos = Vector2i(10, 5)
	eq(s.grid.step_cost(Vector2i(9, 6), wall, "infantry"), -1, "blocks before")
	check(b.act(archer.id, archer.pos, wall), "damage obstacle")
	eq(s.grid.obstacles[wall], 7, "retains remaining HP")
	var before: Dictionary = s.snapshot()
	check(b.act(mage.id, mage.pos, wall), "fire destroys")
	eq(s.grid.tile(wall).terrain, "courtyard", "map-defined replacement")
	eq(s.grid.step_cost(Vector2i(9, 6), wall, "infantry"), 1, "passable")
	check(b.rewind(), "undo destruction")
	eq(s.snapshot(), before, "restores wall HP and fire uses")
	check(b.rewind(), "undo chip")
	eq(s.grid.obstacles[wall], 15, "wall pristine")
	return true


func test_ladder_chest_and_convoy_access() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var hero: Unit = s.units[s.hero_id]
	var chest: Vector2i = Vector2i(11, 1)
	hero.pos = Vector2i(11, 4)
	eq(b.preview(hero.id, chest).reward, "armorslayer", "mapped reward")
	check(b.act(hero.id, chest), "loot by moving onto chest")
	eq(hero.inventory[1].id, "armorslayer", "usable treasure")
	check(s.grid.chests.is_empty(), "cannot loot twice")
	check(b.rewind(), "undo chest")
	eq(hero.inventory.size(), 1, "inventory restored")
	check(s.grid.chests.has(chest), "closed again")
	for i: int in 4:
		hero.inventory.append(s.data.new_item("iron_sword"))
	check(b.act(hero.id, chest), "full inventory")
	eq(hero.inventory.size(), 5, "5 slots")
	eq(s.convoy[0].id, "armorslayer", "no overflow loss")
	check(not b.supply("ally_lance", -1, 0), "not adjacent")
	s.units.ally_lance.pos = chest + Vector2i.LEFT
	check(b.supply("ally_lance", -1, 0), "adjacent supply")
	check(s.convoy.is_empty(), "single withdrawal")
	return true


func test_canto_remaining_cost_both_limits_and_history() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var knight: Unit = s.units.ally_lance
	knight.job = s.data.jobs.cavalier
	var origin: Vector2i = Vector2i(6, 7)
	var victim: Vector2i = Vector2i(6, 6)
	var escape: Vector2i = Vector2i(6, 9)
	var preview: Dictionary = b.preview(knight.id, origin, victim)
	check(preview.canto_area.has(escape), "two remaining")
	check(not preview.canto_area.has(knight.pos), "cannot exceed two")
	knight.stats.mov = 4
	check(not b.act(knight.id, origin, victim, 0, "", escape), "only one remaining")
	knight.stats.mov = 8
	check(not b.act(knight.id, origin, victim, 0, "", knight.pos), "cap two even with five left")
	check(b.act(knight.id, origin, victim, 0, "", escape), "post-combat move")
	eq(knight.pos, escape, "canto applied")
	check(b.rewind(), "undo combined command")
	eq(knight.pos, knight.home, "original position")
	return true


func test_loss_convoy_retreat_and_game_over_rewind() -> bool:
	for id: String in ["ally_archer", "ally_cleric", "protag_sword"]:
		var b: Battle = Battle.new()
		var s: State = b.state
		isolate(s, [id, "e_a1_axe"])
		var victim: Unit = s.units[id]
		victim.hp = 1
		victim.pos = Vector2i(6, 7)
		victim.accessory_id = "speed_ring"
		victim.spec.story_essential = id == "ally_cleric"
		s.data.weapons.iron_axe.hit = 200
		var item_id: String = victim.inventory[0].id
		check(b.end_turn(), "hand over")
		var before: Dictionary = s.snapshot()
		check(b.enemy_step(), "enemy strike")
		eq(victim.lost, "retreat" if id == "ally_cleric" else "lost", "classic loss")
		eq(s.convoy.size(), 2, "items and accessory recovered")
		eq(s.convoy[0].id, item_id, "weapon preserved")
		eq(s.convoy[1].id, "speed_ring", "accessory preserved")
		check(victim.inventory.is_empty() and s.unit_at(victim.pos) == null, "removed")
		eq(s.result, "defeat" if id == s.hero_id else "", "hero defeat only")
		check(b.rewind(), "immediate rewind even on defeat")
		eq(s.snapshot(), before, "undo one enemy action")
		check(b.enemy_step(), "deterministic enemy action")
		check(b.rewind(0), "choose last player decision")
		eq(s.phase, "player", "player regains control")
		check(victim.alive() and s.convoy.is_empty(), "no duplication")
	return true


func test_single_slot_suspend_and_interruption() -> bool:
	var path: String = OS.get_environment("TEMP").path_join("alveria_%s_%s.bin" % [OS.get_process_id(), Time.get_ticks_usec()])
	var b: Battle = Battle.new()
	check(not Suspend.resume(b, path), "no slot yet")
	check(b.act(b.state.hero_id, Vector2i(6, 7), Vector2i(6, 6)), "before save")
	var before: Dictionary = b.state.snapshot()
	eq(Suspend.save(b, path), OK, "write initial slot")
	b.end_turn()
	b.enemy_step()
	eq(Suspend.save(b, path), OK, "replace slot during enemy phase")
	var resumed: Battle = Battle.new()
	check(Suspend.resume(resumed, path), "resume")
	eq(resumed.state.snapshot(), b.state.snapshot(), "phase, RNG, AI, events and inventory")
	eq(resumed.history.size(), b.history.size(), "history restored")
	eq(enemy_phase(resumed), enemy_phase(b), "same remainder of enemy phase")
	check(resumed.rewind(1), "rewind after resume")
	eq(resumed.state.snapshot(), before, "saved history usable")
	eq(Suspend.save(resumed, path), OK, "save spent use")
	check(Suspend.resume(b, path) and b.rewinds == 2, "reload cannot replenish rewinds")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_32(0)
	file.close()
	check(not Suspend.resume(b, path), "reject interrupted write")
	eq(b.state.snapshot(), before, "bad save leaves state untouched")
	DirAccess.remove_absolute(path)
	return true


func test_independent_accessory_slot_and_field_repair_limits() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var hero: Unit = s.units[s.hero_id]
	for i: int in 4:
		hero.inventory.append(s.data.new_item("iron_sword"))
	hero.accessory_id = "buckler"
	s.convoy = [s.data.new_item("training_sword"), {"id": "speed_ring", "accessory": true}]
	check(not b.supply(hero.id, -1, 0), "reject sixth weapon")
	check(b.supply(hero.id, -1, 1), "accessory independent of full inventory")
	eq(hero.inventory.size(), 5, "item count")
	eq(hero.accessory_id, "speed_ring", "accessory equipped")
	eq(s.convoy[1].id, "buckler", "previous accessory returned")
	check(b.rewind(), "undo supply")
	eq(hero.accessory_id, "buckler", "old accessory restored")
	check(b.supply(hero.id, 4, 0), "withdraw with deposit at cap")
	eq(hero.inventory[4].id, "training_sword", "swapped")
	var engineer: Unit = s.units.ally_armor_axe
	engineer.job = s.data.jobs.engineer
	engineer.repairs = 1
	for item: String in ["brave_sword", "fire_tome", "heal_staff", "regalia"]:
		hero.inventory[0] = s.data.new_item(item)
		hero.inventory[0].uses = 1
		check(not b.repair(engineer.id, hero.id, 0), "no field repair " + item)
	hero.inventory[0] = s.data.new_item("iron_sword")
	check(not b.repair(engineer.id, hero.id, 0), "no farming full durability")
	hero.inventory[0].uses = 0
	check(not b.repair(engineer.id, hero.id, 0), "cannot revive destroyed item")
	hero.inventory[0].uses = 10
	check(b.repair(engineer.id, hero.id, 0), "standard weapon repair")
	eq(hero.durability(), 18, "25% capped at 8")
	eq(engineer.repairs, 0, "one repair per map")
	engineer.acted = false
	check(not b.repair(engineer.id, hero.id, 0), "no second repair")
	check(b.rewind(), "undo repair")
	eq(hero.durability(), 10, "repair rewinds")
	eq(engineer.repairs, 1, "repair count rewinds")
	return true


func test_weapon_breakage_no_mid_fight_swap_and_unarmed_wait() -> bool:
	var b: Battle = Battle.new()
	var s: State = b.state
	var mage: Unit = s.units.ally_mage
	mage.inventory[1].uses = 1
	var pos: Vector2i = Vector2i(6, 8)
	var target: Vector2i = Vector2i(6, 6)
	var plan: Dictionary = b.preview(mage.id, pos, target, 1)
	eq(plan.attack.strikes.size(), 1, "final Wind strike only")
	check(b.act(mage.id, pos, target, 1), "last tome use")
	eq(mage.inventory.size(), 2, "spent tome removed")
	eq(mage.weapon().id, "fire_tome", "fallback weapon selected after exchange")
	eq(mage.durability(), 35, "no second strike with replacement item")
	check(b.rewind(), "rewind tome")
	eq(mage.inventory[1].uses, 1, "last use restored")
	var hero: Unit = s.units[s.hero_id]
	hero.inventory[0].uses = 3
	check(b.act(hero.id, Vector2i(6, 7), target, 0, "heavy_slash"), "exact art cost")
	check(hero.inventory.is_empty() and hero.weapon().is_empty(), "consumed final weapon")
	hero.acted = false
	check(not b.act(hero.id, hero.pos, target), "unarmed attack rejected")
	check(b.act(hero.id, hero.pos), "unarmed can wait")
	return true


func test_single_enemy_action_replay_and_canceled_move_events() -> bool:
	var b: Battle = Battle.new()
	var signals: Array = []
	b.changed.connect(func(events: Array) -> void: signals.append(events))
	check(b.act("ally_lance", Vector2i(6, 8)), "first wait")
	check(b.act("ally_armor_axe", Vector2i(8, 8)), "second wait")
	check(b.rewind(), "back one")
	eq(signals[-1], [], "do not emit previous movement a second time")
	eq(b.state.units.ally_lance.pos, Vector2i(6, 8), "first wait retained")
	check(b.end_turn(), "end player phase")
	check(b.enemy_step(), "first enemy action")
	var after: Dictionary = b.state.snapshot()
	check(b.rewind() and b.enemy_step(), "one-step AI replay")
	eq(b.state.snapshot(), after, "deterministic AI and rolls")
	return true
