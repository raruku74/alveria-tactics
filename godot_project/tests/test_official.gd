extends "res://tests/test_suite.gd"

const Catalog := preload("res://scripts/campaign/campaign_catalog.gd")
const Campaign := preload("res://scripts/campaign/campaign_state.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const CLASSES := "res://scripts/campaign/fixtures/r03/classes_master.json"
const BOOSTS := {
	"seraph_robe": "hp", "energy_drop": "str", "spirit_dust": "mag", "secret_book": "skl",
	"speedwing": "spd", "goddess_icon": "lck", "dracoshield": "def", "talisman": "res", "boots": "mov"
}


func test_official_catalog() -> bool:
	var d := Data.new()
	var c := Catalog.new()
	eq(d.error, "", "battle definitions")
	check(c.load_files(CLASSES, Data.MASTER), "official gear + R03 classes " + c.error)
	eq([d.weapons.size(), d.accessories.size(), d.items.size(), d.arts.size()], [154, 17, 20, 13], "counts")
	eq([c.weapons.size(), c.accessories.size(), c.items.size(), c.arts.size()], [154, 17, 20, 13], "campaign")
	for id: String in c.weapons:
		var definition: Dictionary = d.weapons[id].duplicate()
		definition.erase("id")
		eq(Catalog.V.parse_object(JSON.stringify(definition, "", true, true)), c.weapons[id], id)
		eq(d.new_item(id).uses, c.weapons[id].uses, id + " uses")
	for id: String in ["meteor", "tempest", "bolting", "hailstorm", "purge", "slime"]:
		var row: Dictionary = d.weapons[id]
		eq([row.kind, row.min, row.max], ["magic", 3.0, 10.0], id)
	eq([d.weapons.javelin.might, d.weapons.hand_axe.might, d.weapons.meteor.might], [4.0, 5.0, 8.0], "approved")
	return true


func test_boosters() -> bool:
	var c := Catalog.new()
	if not c.load_files(CLASSES):
		check(false, c.error)
		return false
	for id: String in BOOSTS:
		var stat: String = BOOSTS[id]
		var amount: int = 7 if stat == "hp" else (1 if stat == "mov" else 2)
		eq(c.shop_mode(id), "none", "excluded from normal shops")
		for source: String in ["convoy", "bag"]:
			var camp := Campaign.new(c)
			var unit := camp.enlist("u", "lord", "率先垂範", {"cap_mod": {stat: 1}})
			var start: int = unit.stats()[stat]
			var limit: int = c.classes.lord.stat_caps.get(stat, start + 1) + 1
			eq(unit.cap(stat), limit, "class plus character")
			for i: int in 3:
				check(camp.inventory.grant(id), id)
				if source == "bag":
					check(camp.inventory.withdraw(unit, 0), "transfer")
			check(camp.use_booster("u", source, 0), id)
			eq(unit.stats()[stat], start + amount, "permanent " + id)
			unit.gains[stat] = limit - start - 1
			check(camp.use_booster("u", source, 0), "partial at cap")
			eq(unit.gains[stat], limit - start, "no hidden overflow")
			eq(unit.stats()[stat], limit, "clamp")
			var remaining: Array = unit.bag if source == "bag" else camp.inventory.convoy
			eq(remaining.size(), 1, "exhausted items removed")
			var saved := camp.serialize()
			check(not saved.is_empty(), "valid save")
			check(not camp.use_booster("u", source, 0), "no waste")
			eq(camp.serialize(), saved, "cap rejection atomic")
			var restored := Campaign.new(c)
			check(restored.restore(saved), "load")
			eq(restored.serialize(), saved, "identical save")
			eq(restored.units.u.stats()[stat], limit, "permanent after load")
	return true


func test_booster_rejections() -> bool:
	var c := Catalog.new()
	check(c.load_files(CLASSES), c.error)
	var camp := Campaign.new(c)
	var u := camp.enlist("u", "lord", "p")
	camp.inventory.grant("vulnerary")
	camp.inventory.grant("boots")
	var saved := camp.serialize()
	check(not camp.use_booster("u", "convoy", 0), "medicine")
	check(not camp.use_booster("u", "other", 1), "source")
	check(not camp.use_booster("u", "bag", -1), "index")
	check(not camp.use_booster("absent", "convoy", 1), "unit")
	eq(camp.serialize(), saved, "no mutation")
	camp.inventory.convoy[1].uses = 0
	check(not camp.use_booster("u", "convoy", 1), "empty")
	camp.inventory.convoy[1].uses = 1
	camp.fallen(u.id)
	check(not camp.use_booster("u", "convoy", 1), "lost")
	return true


func _round_trip(b: Battle, before: Dictionary) -> void:
	var path: String = "user://official_test_%s.bin" % OS.get_process_id()
	var saved: Dictionary = b.state.snapshot()
	var resumed := Battle.new()
	eq(Suspend.save(b, path), OK, "save")
	check(Suspend.resume(resumed, path), "resume")
	eq(resumed.state.snapshot(), saved, "suspend state including events, hp and rng")
	eq(resumed.history, b.history, "suspend command history")
	eq(resumed.rewinds, b.rewinds, "remaining rewinds")
	check(resumed.rewind(), "rewind after load")
	eq(resumed.state.snapshot(), before, "restore pre-command snapshot")
	eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK, "test slot cleanup")


func test_consumables() -> bool:
	var gains := {"vulnerary": 10, "concoction": 20, "elixir": 29, "antitoxin": 0, "pure_water": 0}
	for id: String in gains:
		var b := Battle.new()
		var s := b.state
		var u: Unit = s.units[s.hero_id]
		u.inventory.push_front(b.data.new_item(id))
		u.select_available()
		eq(u.equipped, 1, "skip " + id)
		check(not u.can_equip(b.data.items[id]) and u.weapon(0).is_empty(), "not equipment")
		check(Actions.range_from(s, u, {u.pos: 0}, 0).is_empty(), "not a weapon range")
		var to := Vector2i(7, 9)
		if id != "pure_water":
			check(not b.act(u.id, to, to, 0), "no effect rejected")
		u.hp = 1
		u.statuses.poison = 2
		var before := s.snapshot()
		check(not b.act(u.id, to, u.pos, 0), "self at destination only")
		check(not b.act(u.id, to, to, 0, "heavy_slash"), "no art")
		var plan := b.preview(u.id, to, to, 0)
		eq(plan.kind, "item", "item plan")
		eq(s.snapshot(), before, "invalid and preview are pure")
		eq(b.history.size(), 0, "no history")
		check(b.act(u.id, to, to, 0), id)
		eq(u.hp, 1 + gains[id], "heal")
		eq(u.statuses.has("poison"), id != "antitoxin", "cure only poison")
		eq(u.stat("res", u.weapon()), 12 if id == "pure_water" else 5, "res")
		eq(u.inventory[0].uses, 2, "one use")
		check(u.acted and u.equipped == 1 and u.pos == to, "end turn without unequipping")
		eq(s.events.back().kind, "item", "event")
		_round_trip(b, before)
		s.change_phase()
		if id == "pure_water":
			eq(u.buffs.res, 7, "enemy turn retains bonus")
		s.change_phase()
		if id == "pure_water":
			eq(u.buffs.res, 6, "own turn decay")
			for i: int in 6:
				s.change_phase()
				s.change_phase()
			check(u.buffs.is_empty(), "expired")
		u.inventory[0].uses = 1
		u.hp = 28
		u.statuses.poison = 1
		check(b.act(u.id, to, to, 0), "last use")
		eq(u.inventory.size(), 1, "removed")
		eq(u.equipped, 0, "weapon slot shifted")
		if gains[id] > 0:
			eq(u.hp, 30, "no overheal")
	return true


func test_mixed_inventory() -> bool:
	var b := Battle.new()
	var spec: Dictionary = b.data.chapter.units.protag_sword
	spec.extra_items = ["pure_water", "antitoxin", "elixir", "vulnerary"]
	eq(b.data.validate(), "", "mixed five slots")
	spec.extra_items.append("concoction")
	check(not b.data.validate().is_empty(), "six slots")
	var u: Unit = b.state.units.protag_sword
	u.inventory = [b.data.new_item("vulnerary"), b.data.new_item("boots")]
	u.select_available()
	eq(u.equipped, -1, "items only")
	check(Actions.options(u).is_empty(), "no attacks")
	check(not b.act(u.id, u.pos, u.pos, 1), "no permanent boost in battle")
	u.hp = 2
	check(b.act(u.id, u.pos, u.pos, 0), "unarmed self-heal")
	eq(u.equipped, -1, "still unarmed")
	return true


func _duel() -> Battle:
	var b := Battle.new()
	isolate(b.state, ["protag_sword", "e_a1_axe"])
	var a: Unit = b.state.units.protag_sword
	var t: Unit = b.state.units.e_a1_axe
	a.pos = Vector2i(6, 10)
	t.pos = Vector2i(7, 10)
	t.stats.hp = 100
	t.hp = 100
	return b


func _compare(b: Battle, to: Vector2i) -> Dictionary:
	var s := b.state
	var src: Unit = s.units.protag_sword
	var dst: Unit = s.units.e_a1_axe
	var before := s.snapshot()
	var plan := b.preview(src.id, to, dst.pos)
	eq(s.snapshot(), before, "no forecast side effects")
	for line: Dictionary in [plan.attack, plan.counter]:
		for damage: int in line.get("strikes", []):
			eq(damage, line.damage if line.hit > 0 else 0, "nominal non-critical strike")
	check(b.act(src.id, to, dst.pos), "commit")
	var after := s.snapshot()
	var ordinary := true
	for e: Dictionary in s.events:
		if e.kind == "strike":
			var line: Dictionary = plan.attack if e.unit == src.id else plan.counter
			var scale: int = int(s.data.rules.critical_multiplier) if e.critical else 1
			eq(e.amount, line.damage * scale if e.hit else 0, "live strike follows actual roll")
			ordinary = ordinary and not e.critical and e.hit == (line.hit > 0)
	if ordinary:
		eq([src.hp, dst.hp], [plan.hp, plan.target_hp], "ordinary hit HP")
		eq([src.pos, dst.pos], [plan.end_pos, plan.target_end_pos], "ordinary hit positions")
	check(b.rewind() and b.act(src.id, to, dst.pos), "replay duel")
	eq(s.snapshot(), after, "same HP, positions, strikes and RNG")
	return plan


func test_magic_weapons_and_pierce() -> bool:
	for id: String in ["storm_sword", "flame_lance", "gale_axe", "luna_tome"]:
		var b := _duel()
		var u: Unit = b.state.units.protag_sword
		var t: Unit = b.state.units.e_a1_axe
		var weapon: Dictionary = b.data.weapons[id]
		arm(u, id, {"sword": "lord", "lance": "soldier", "axe": "fighter", "dark": "dark_mage"}[weapon.family])
		u.stats.mag = 17
		t.stats.res = 9
		t.stats.def = 30
		var line: Dictionary = _compare(b, u.pos).attack
		var triangle: int = {"sword": 1, "lance": -1, "axe": 0, "dark": 0}[weapon.family]
		eq(line.advantage, triangle, id)
		eq(line.attack, 17 + weapon.might + triangle, "MAG")
		eq(line.defense, 4 if id == "luna_tome" else 9, "RES and pierce")
		check(u.proficiency[weapon.family] > 430, "family xp")
	return true


func test_drain_and_stationary() -> bool:
	var b := _duel()
	var u: Unit = b.state.units.protag_sword
	var t: Unit = b.state.units.e_a1_axe
	arm(u, "nosferatu_tome", "dark_mage")
	u.stats.skl = 80
	u.hp = 10
	t.hp = 5
	var before := b.state.snapshot()
	var plan := _compare(b, u.pos)
	eq(plan.drain, 2, "drain uses actual damage, rounded down")
	eq(u.hp, 12, "heal")
	eq(b.state.events[2].kind, "drain", "event")
	check(b.rewind(), "rewind drain")
	eq(b.state.snapshot(), before, "drain restored")
	for moved: bool in [false, true]:
		b = _duel()
		u = b.state.units.protag_sword
		arm(u, "siege_crossbow", "crossbowman")
		u.stats.skl = 60
		u.pos = Vector2i(4, 10)
		var origin := Vector2i(5, 10) if moved else u.pos
		plan = _compare(b, origin)
		eq(plan.attack.attack, 24 if moved else 28, "stationary +4")
		check(plan.attack.landed > 0, "test measured real strike")
	return true


func test_push_and_debuff() -> bool:
	for scenario: String in ["clear", "edge", "blocked", "occupied", "miss"]:
		var b := _duel()
		var u: Unit = b.state.units.protag_sword
		var t: Unit = b.state.units.e_a1_axe
		arm(u, "tornado", "mage")
		u.stats.skl = 60
		match scenario:
			"edge":
				u.pos = Vector2i(7, 10)
				t.pos = Vector2i(7, 11)
			"blocked":
				u.pos = Vector2i(3, 10)
				t.pos = Vector2i(2, 10)
			"occupied":
				b.state.units.ally_armor_axe.hp = 1
			"miss":
				t.stats.spd = 200
		var start := t.pos
		var before := b.state.snapshot()
		var plan := _compare(b, u.pos)
		eq(plan.attack.landed > 0, scenario != "miss", "hit prerequisite")
		eq(t.pos, start + Vector2i.RIGHT if scenario == "clear" else start, scenario)
		check(b.rewind(), "rewind push")
		eq(b.state.snapshot(), before, "push restored")
	var duel := _duel()
	var ninja: Unit = duel.state.units.protag_sword
	var foe: Unit = duel.state.units.e_a1_axe
	arm(ninja, "steel_shuriken", "shinobi")
	ninja.stats.skl = 80
	_compare(duel, ninja.pos)
	eq(foe.debuffs, {"def": 4, "res": 3, "spd": 2}, "multi-stat")
	foe.apply_debuff(duel.data.weapons.shuriken)
	eq(foe.debuffs.def, 4, "max only")
	duel.state.change_phase()
	duel.state.change_phase()
	eq(foe.debuffs, {"def": 3, "res": 2, "spd": 1}, "decay together")
	return true


func test_poison() -> bool:
	# The official staff rows cover sleep and silence. Exercise the same
	# inflicts property for poison without introducing a new catalog weapon.
	var b := _duel()
	var u: Unit = b.state.units.protag_sword
	var t: Unit = b.state.units.e_a1_axe
	u.weapon().inflicts = "poison"
	var before := b.state.snapshot()
	_compare(b, u.pos)
	eq(t.statuses.poison, 3, "poison on hit")
	check(b.rewind(), "rewind poison")
	eq(b.state.snapshot(), before, "poison gone")
	var game := Battle.new()
	var enemy: Unit = game.state.units.e_a1_axe
	enemy.apply_debuff({"inflicts": "poison", "status_turns": 2})
	enemy.hp = 7
	before = game.state.snapshot()
	check(game.end_turn(), "poisoned side begins")
	eq(enemy.hp, 2, "five damage")
	_round_trip(game, before)
	game.state.change_phase()
	eq(enemy.hp, 2, "no damage on opposing phase")
	game.state.change_phase()
	eq(enemy.hp, 1, "nonlethal")
	game.state.change_phase()
	check(enemy.statuses.is_empty(), "expired")
	return true


func test_sleep_and_silence() -> bool:
	for status: String in ["sleep", "silence"]:
		var b := Battle.new()
		var s := b.state
		var caster: Unit = s.units.ally_cleric
		var t: Unit = s.units.e_a2_sword
		arm(caster, status + "_staff", "cleric")
		caster.stats.skl = 50
		var before := s.snapshot()
		var plan := b.preview(caster.id, caster.pos, t.pos)
		eq(plan.kind, "status", "staff without stat debuff")
		eq(plan.hit, 100, "guaranteed")
		check(b.act(caster.id, caster.pos, t.pos), status)
		eq(t.statuses[status], 1, "staff applied")
		_round_trip(b, before)
		s.change_phase()
		eq(s.ready(t), status != "sleep", "sleep blocks action")
		if status == "sleep":
			check(s.destinations(t).is_empty() and Actions.threat(s, t).is_empty(), "no movement or threat")
			check(Actions.forecast_from(s, t, t.pos, Grid.NONE, 0).is_empty(), "no wait either")
		else:
			check(t.can_use(t.weapon()), "physical allowed")
			for id: String in ["fire_tome", "storm_sword", "heal_staff", "sleep_staff"]:
				check(not t.can_use(b.data.weapons[id]), id)
		s.change_phase()
		check(t.statuses.is_empty(), "one own phase")
	var duel := _duel()
	var src: Unit = duel.state.units.protag_sword
	var foe: Unit = duel.state.units.e_a1_axe
	arm(foe, "iron_sword", "lord")
	foe.statuses.sleep = 2
	src.stats.skl = 60
	check(not _compare(duel, src.pos).countered, "sleep blocks reply")
	check(not foe.statuses.has("sleep"), "woken by hit")
	var game := Battle.new()
	var mage: Unit = game.state.units.ally_mage
	mage.statuses.silence = 1
	check(Actions.options(mage).is_empty(), "no spells")
	var cast_from := Vector2i(6, 8)
	var target := Vector2i(6, 6)
	check(not game.act(mage.id, cast_from, target), "silenced")
	mage.statuses.clear()
	check(not game.preview(mage.id, cast_from, target).is_empty(), "same spell is otherwise legal")
	mage.statuses.silence = 1
	check(game.act(mage.id, mage.pos), "wait allowed")
	return true


func test_avoid_and_terrain() -> bool:
	var b := _duel()
	var s := b.state
	var u: Unit = s.units.protag_sword
	var t: Unit = s.units.e_a1_axe
	t.pos = Vector2i(2, 10)
	u.pos = Vector2i(3, 10)
	t.accessory_id = "avoid_ring"
	t.weapon().bonus = {"avoid": 7}
	t.skills = ["lone_wolf"]
	eq(t.stat("avoid", t.weapon()), 15, "combined cap")
	t.debuffs.avoid = 6
	eq(t.stat("avoid", t.weapon()), 9, "penalty applies after cap")
	var line: Dictionary = _compare(b, u.pos).attack
	eq(s.grid.tile(t.pos).avoid_bonus, 20, "forest")
	eq(line.avoid, line.target_speed * 2 + t.stats.lck + 20 + 9, "terrain outside cap")
	return true


func test_skill_conditions_and_slots() -> bool:
	var b := _duel()
	var s := b.state
	var u: Unit = s.units.protag_sword
	var t: Unit = s.units.e_a1_axe
	for condition: String in ["always", "adjacent_ally", "no_adjacent_ally", "initiate", "defend",
			"player_phase", "enemy_phase", "hp_below_50", "hp_above_50", "full_hp", "weapon_family"]:
		b.data.skills["condition_test"] = {"condition": condition, "family": "sword", "bonus": {"might": 3}}
		u.skills = ["condition_test"]
		for active: bool in [true, false]:
			u.hp = 30
			s.phase = "player"
			var ally: Unit = s.units.ally_lance
			ally.hp = 0
			var reply: bool = false
			match condition:
				"adjacent_ally", "no_adjacent_ally":
					ally.hp = int(active == (condition == "adjacent_ally"))
					ally.pos = u.pos + Vector2i.LEFT
				"initiate", "defend":
					reply = active == (condition == "defend")
				"enemy_phase", "player_phase":
					s.phase = "enemy" if active == (condition == "enemy_phase") else "player"
				"hp_below_50": u.hp = 14 if active else 15
				"hp_above_50": u.hp = 16 if active else 15
				"full_hp": u.hp = 30 if active else 29
				"weapon_family": b.data.skills.condition_test.family = "sword" if active else "axe"
			var line: Dictionary = Math.profile(s, u, t, u.pos, t.pos, u.weapon(), t.weapon(), {}, not reply)
			eq(line.attack, 19 if active or condition == "always" else 16, condition + " " + str(active))
	s.phase = "player"
	check(u.set_skills(["率先垂範", "lord_class", "stride", "lone_wolf", "鷹の目"]), "5 skills")
	check(not u.set_skills(u.skills + ["鉄壁"]), "sixth rejected")
	check(not u.set_skills(["unknown"]), "unknown")
	eq(u.skills.size(), 5, "failed change atomic")
	eq(u.movement_points(), 6, "mov bonus")
	check(not s.destinations(u).has(t.pos), "cannot stop on enemy")
	eq(s.destinations(u).get(Vector2i(3, 11)), 4, "reachable")
	check(u.set_skills(["率先垂範", "lord_class", "", "", ""]), "empty free slots")
	eq(u.skills.size(), 2, "empty skills skipped")
	var spec: Dictionary = b.data.chapter.units.protag_sword
	spec.personal_skill = "率先垂範"
	spec.class_skill = "lord_class"
	spec.free_skills = ["stride", "lone_wolf", "鷹の目"]
	eq(b.data.validate(), "", "structured skills")
	eq(State.new(b.data).units.protag_sword.skills.size(), 5, "spawn")
	spec.free_skills.append("鉄壁")
	check(b.data.validate() != "", "no fourth free slot")
	return true


func test_skills_forecast_and_counter() -> bool:
	var b := _duel()
	var u: Unit = b.state.units.protag_sword
	var t: Unit = b.state.units.e_a1_axe
	arm(t, "iron_sword", "lord")
	u.hp = 14
	t.hp = 70
	u.stats.spd = 12
	t.stats.spd = 12
	u.stats.def = 25
	u.stats.skl = 10
	t.stats.lck = 1
	b.data.skills["attack"] = {"condition": "initiate", "bonus": {
		"str": 2, "mag": 3, "skl": 4, "spd": 1, "lck": 2, "hit": 6, "crit": 11, "might": 1}}
	b.data.skills["guard"] = {"condition": "defend", "bonus": {
		"str": 1, "def": 2, "res": 3, "crit_avoid": 4, "damage_reduction": 2, "post_combat_heal": 2}}
	u.skills = ["attack", "白百合の祈り"]
	t.skills = ["guard"]
	var magic: Dictionary = Math.profile(b.state, u, t, u.pos, t.pos, b.data.weapons.storm_sword, t.weapon())
	eq(magic.attack, u.stats.mag + 3 + b.data.weapons.storm_sword.might + 1, "magic bonus")
	eq(magic.defense, t.stats.res + 3, "res bonus")
	var plan := _compare(b, u.pos)
	eq(plan.attack.attack, 18, "STR and might")
	eq(plan.attack.speed, 10, "SPD")
	eq(plan.attack.defense, 7, "DEF")
	eq(plan.attack.damage, 9, "flat reduction")
	eq(plan.attack.crit, 13, "skill crit and crit avoid")
	eq(plan.counter.attack, t.stats.str + 6, "defend on counter")
	eq(plan.counter.avoid, 31, "attacker keeps SPD and LCK on reply")
	eq(plan.post_combat_heal, 3, "low HP at exchange start")
	eq(plan.target_post_combat_heal, 2, "heal defender")
	eq(u.hp, 17, "real recovery")
	return true


func test_all_conditions_nominal_and_live_exchange() -> bool:
	for key: String in ["always", "adjacent_ally", "no_adjacent_ally", "initiate", "defend",
			"player_phase", "enemy_phase", "hp_below_50", "hp_above_50", "full_hp", "weapon_family"]:
		var b := _duel()
		var s := b.state
		var hero: Unit = s.units.protag_sword
		var foe: Unit = s.units.e_a1_axe
		arm(foe, "iron_sword", "lord")
		var defending: bool = key in ["defend", "enemy_phase"]
		var src: Unit = foe if defending else hero
		var dst: Unit = hero if defending else foe
		s.phase = src.team
		if key == "adjacent_ally":
			s.units.ally_lance.hp = 1
			s.units.ally_lance.pos = hero.pos + Vector2i.LEFT
		if key == "hp_below_50":
			hero.hp = 14
		b.data.skills["probe"] = {"condition": key, "family": "sword", "bonus": {"might": 3, "hit": 7}}
		hero.skills = ["probe"]
		var original := s.snapshot()
		var forecast := Combat.exchange(s, src, dst, src.pos, 0)
		eq(s.snapshot(), original, "pure " + key)
		var line: Dictionary = forecast.counter if defending else forecast.attack
		eq(line.attack, 18, "active " + key)
		var resolved := Combat.exchange(s, src, dst, src.pos, 0, {}, true)
		var live_line: Dictionary = resolved.counter if defending else resolved.attack
		eq([live_line.attack, live_line.hit, live_line.crit], [line.attack, line.hit, line.crit], "live " + key)
		s.restore(original)
		eq(Combat.exchange(s, src, dst, src.pos, 0, {}, true), resolved, "replay every field " + key)
	return true


func test_hit_and_movement_and_random_outcomes() -> bool:
	var b := _duel()
	var u: Unit = b.state.units.protag_sword
	var t: Unit = b.state.units.e_a1_axe
	arm(t, "iron_sword", "lord")
	t.pos = Vector2i(7, 9)
	var dest := Vector2i(11, 11)
	check(not b.state.destinations(u).has(dest), "six tiles outside base movement")
	u.skills = ["stride"]
	check(b.state.destinations(u).has(dest), "six tiles with movement skill")
	t.pos = Vector2i(7, 10)
	u.weapon().hit = 35
	u.weapon().crit = 48
	var baseline := Combat.exchange(b.state, u, t, u.pos, 0)
	u.skills = ["鷹の目"]
	var enhanced := Combat.exchange(b.state, u, t, u.pos, 0)
	eq(enhanced.attack.hit, baseline.attack.hit + 10, "hit")
	eq(enhanced.attack.crit, baseline.attack.crit + 5, "crit")
	var seen: Dictionary = {}
	var before := b.state.snapshot()
	var nominal := b.preview(u.id, u.pos, t.pos)
	check(nominal.attack.hit > 0 and nominal.attack.hit < 100 and nominal.attack.damage > 0, "uncertain hit")
	eq(nominal.attack.strikes.front(), nominal.attack.damage, "nominal first blow")
	for seed_value: int in 16:
		b.state.restore(before)
		b.state.rng.seed = seed_value
		var start := b.state.snapshot()
		eq(b.preview(u.id, u.pos, t.pos), nominal, "seed-independent forecast")
		eq(Actions.forecast_from(b.state, u, u.pos, t.pos, -1).attack, nominal.attack, "same default")
		eq(b.state.snapshot(), start, "preview preserves RNG")
		check(b.act(u.id, u.pos, t.pos), "execute seed " + str(seed_value))
		var first: Dictionary = b.state.events[1]
		eq(first.hit, Math.two_rn(nominal.attack.hit, first.rn[0], first.rn[1]), "2RN only on execute")
		var scale: int = int(b.data.rules.critical_multiplier) if first.critical else 1
		eq(first.amount, nominal.attack.damage * scale if first.hit else 0, "actual damage")
		seen["critical" if first.critical else ("hit" if first.hit else "miss")] = true
		var after := b.state.snapshot()
		b.state.restore(start)
		check(b.act(u.id, u.pos, t.pos), "repeat seed " + str(seed_value))
		eq(b.state.snapshot(), after, "same live rolls and state")
	check(seen.has_all(["critical", "hit", "miss"]), "exercised all roll outcomes")
	return true


func test_explicit_movement_cap_and_multiple_uses() -> bool:
	var c := Catalog.new()
	var jobs := Catalog.V.read_object(CLASSES)
	jobs.classes.lord.stat_caps["mov"] = 9
	var gear := Catalog.V.read_object(Catalog.OFFICIAL)
	gear.items.boots.uses = 3
	check(c.configure(jobs, gear, Catalog.V.read_object(Catalog.DEFAULT_RULES)), "explicit movement cap")
	var camp := Campaign.new(c)
	var unit := camp.enlist("u", "lord", "p", {"cap_mod": {"mov": -2}})
	eq(unit.cap("mov"), 7, "explicit cap plus negative modifier")
	camp.inventory.grant("boots")
	check(camp.use_booster("u", "convoy", 0), "first use")
	check(camp.use_booster("u", "convoy", 0), "second use")
	check(not camp.use_booster("u", "convoy", 0), "cap")
	eq(camp.inventory.convoy[0].uses, 1, "one use left")
	var copy := Campaign.new(c)
	check(copy.restore(camp.serialize()), "load")
	eq(copy.units.u.stats().mov, 7, "movement preserved")
	eq(copy.inventory.convoy[0].uses, 1, "remaining uses preserved")
	return true
