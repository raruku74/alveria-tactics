extends SceneTree

const Core := preload("res://scripts/core/battle.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const DATA := "res://data/units_map_v8_conquest.json"
const NORMAL := "res://data/units_map_v8.json"


# Legal player inputs, ordered by turn. Each row is [actor, x, y] with
# optional [target x, target y, inventory slot, art]. Finish by escort alone.
const BRIDGE_ROUTE := [
	[ # T1
		["eshield", 8, 10, 8, 11, 1, "thrust"], ["rider", 8, 9, 8, 11, 0, "thrust"],
		["emage", 4, 11, 4, 12, 1], ["wbow", 4, 8, 4, 12, 2, "aim"], ["ebow", 7, 10, 9, 12, 2, "aim"],
		["wmage", 7, 6], ["wshield", 7, 8], ["wheal", 6, 6], ["eheal", 6, 8],
	],
	[ # T2
		["wshield", 9, 9, 9, 11, 0, "smash"], ["wheal", 9, 6, 8, 10, 2], ["hero", 8, 8, 9, 8, 0],
		["rider", 10, 8, 9, 8, 1, "thrust"], ["eheal", 7, 8, 7, 10, 2], ["wbow", 9, 8, 12, 8, 2],
		["ebow", 6, 8, 7, 11, 2, "aim"], ["eshield", 7, 10, 7, 11, 1, "thrust"], ["wmage", 7, 6],
		["emage", 5, 7],
	],
	[ # T3
		["rider", 13, 8, 12, 8, 1, "thrust"], ["wheal", 12, 8, 13, 8, 0], ["wbow", 9, 6, 11, 8, 2, "aim"],
		["wshield", 10, 8, 11, 8, 0, "smash"], ["eheal", 11, 8, 10, 7, 2], ["hero", 12, 9], ["wmage", 8, 7],
		["emage", 9, 8], ["eshield", 7, 7], ["ebow", 8, 8],
	],
	[ # T4
		["hero", 14, 6, 13, 6, 2], ["rider", 13, 8, 13, 6, 0, "thrust"], ["wheal", 13, 6, 14, 6, 0],
		["ebow", 12, 9, 14, 11, 2, "aim"], ["eheal", 12, 8, 13, 8, 0], ["wshield", 14, 8], ["wmage", 12, 6],
		["emage", 11, 8], ["eshield", 9, 7], ["wbow", 10, 8],
	],
	[ # T5
		["wshield", 15, 8, 15, 7, 1, "smash"], ["hero", 15, 6, 15, 7, 0], ["wheal", 11, 7, 15, 6, 2],
		["wbow", 12, 10, 14, 11, 0, "aim"], ["emage", 16, 8, 17, 8, 0], ["ebow", 12, 9, 14, 11, 2, "aim"],
		["wmage", 16, 6, 17, 6, 0], ["eheal", 11, 8, 9, 7, 2], ["rider", 13, 8], ["eshield", 12, 6],
	],
	[ # T6
		["rider", 18, 8, 19, 8, 3], ["hero", 17, 6, 17, 7, 0], ["wshield", 17, 8, 17, 7, 0],
		["wheal", 14, 7, 16, 8, 2], ["eheal", 15, 8, 16, 7, 2], ["emage", 21, 8], ["wmage", 19, 6],
		["eshield", 16, 6], ["wbow", 16, 9], ["ebow", 14, 8],
	],
	[ # T7
		["rider", 13, 7, 12, 7, 3, "thrust"], ["wshield", 13, 8, 12, 7, 0], ["emage", 18, 6, 18, 4, 0],
		["eheal", 19, 8, 19, 6, 2], ["wheal", 18, 8, 17, 6, 2], ["wbow", 20, 8], ["wmage", 21, 8],
		["eshield", 17, 7], ["hero", 19, 9], ["ebow", 17, 6],
	],
	[ # T8
	],
]

const NORTH_ROUTE := [
	[ # T1
		["eshield", 8, 10, 8, 11, 1, "thrust"], ["rider", 8, 9, 8, 11, 0, "thrust"],
		["hero", 4, 11, 4, 12, 0], ["wbow", 4, 8, 4, 12, 2, "aim"], ["ebow", 7, 10, 9, 12, 2, "aim"],
		["wmage", 5, 6], ["wshield", 8, 8], ["emage", 4, 6], ["eheal", 6, 8], ["wheal", 3, 6],
	],
	[ # T2
		["wshield", 9, 9, 9, 11, 0, "smash"], ["wheal", 7, 6, 8, 10, 2], ["eheal", 6, 6, 7, 10, 2],
		["wbow", 8, 8, 7, 11, 2, "aim"], ["eshield", 8, 11, 7, 11, 1, "thrust"], ["rider", 8, 5],
		["ebow", 9, 8], ["wmage", 7, 5], ["emage", 8, 6], ["hero", 4, 6],
	],
	[ # T3
		["emage", 8, 6, 8, 4, 0], ["rider", 6, 2, 7, 2, 1, "thrust"], ["wmage", 8, 3, 7, 2, 0],
		["wheal", 7, 6, 8, 3, 2], ["eheal", 6, 5, 6, 2, 2], ["wbow", 8, 4, 8, 1, 0, "aim"],
		["ebow", 7, 5, 8, 2, 2, "aim"], ["hero", 5, 2], ["wshield", 9, 8], ["eshield", 8, 8],
	],
	[ # T4
		["rider", 10, 1, 9, 1, 1], ["hero", 7, 2, 8, 2, 0, "heavy_slash"], ["wheal", 8, 2, 9, 3, 2],
		["eheal", 9, 5, 9, 3, 2], ["wmage", 11, 1], ["wbow", 9, 1], ["emage", 8, 3], ["ebow", 8, 1],
		["eshield", 8, 4], ["wshield", 9, 6],
	],
	[ # T5
		["wheal", 12, 3, 8, 4, 2], ["eheal", 9, 5], ["rider", 13, 1], ["wshield", 9, 6], ["eshield", 9, 4],
		["hero", 8, 5], ["wmage", 12, 1], ["wbow", 13, 0], ["emage", 9, 3], ["ebow", 11, 1],
	],
	[ # T6
		["rider", 15, 1, 15, 2, 3, "thrust"], ["wbow", 12, 2, 15, 2, 0, "aim"], ["wheal", 12, 3, 14, 2, 2],
		["wshield", 6, 6, 5, 6, 1, "smash"], ["hero", 5, 5, 5, 6, 0], ["ebow", 16, 1, 18, 2, 0, "aim"],
		["wmage", 17, 1, 17, 2, 0], ["eheal", 11, 2, 14, 2, 2], ["eshield", 9, 6], ["emage", 9, 5],
	],
	[ # T7
		["rider", 18, 1, 18, 2, 1, "thrust"], ["wmage", 18, 2, 17, 3, 0], ["ebow", 19, 1, 17, 3, 2, "aim"],
		["wbow", 13, 3, 17, 3, 2, "aim"], ["wheal", 12, 3, 16, 3, 2], ["eheal", 9, 4, 5, 5, 2],
		["wshield", 3, 7, 3, 6, 1, "smash"], ["eshield", 5, 6, 3, 6, 0, "thrust"], ["emage", 9, 2, 9, 0, 3],
		["hero", 9, 5],
	],
	[ # T8
		["eheal", 9, 4, 13, 3, 2], ["wheal", 15, 1, 13, 2, 3], ["wmage", 18, 2, 19, 2, 0],
		["ebow", 18, 5, 19, 2, 2, "aim"], ["rider", 19, 1, 19, 2, 0], ["hero", 10, 1, 9, 1, 0],
		["eshield", 8, 6, 8, 5, 1, "thrust"], ["emage", 9, 6, 8, 5, 3], ["wshield", 7, 7], ["wbow", 12, 0],
	],
	[ # T9
		["wheal", 17, 2, 13, 2, 3], ["rider", 13, 1, 12, 1, 3, "thrust"], ["hero", 12, 2, 12, 1, 0],
		["eheal", 9, 7, 9, 6, 0], ["wmage", 19, 4], ["ebow", 18, 5], ["wbow", 17, 0], ["wshield", 8, 7],
		["eshield", 9, 8], ["emage", 9, 6],
	],
	[ # T10
	],
]


var failures: int = 0
var checks: int = 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	return ok


func _initialize() -> void:
	var b := Core.new(DATA)
	if check(b.data.error == "", b.data.error):
		layout(b)
		play(true)
		play(false)
		skills()
		sabotage()
		staff()
		boss()
		legacy()
	print("MAP_V8_CONQUEST checks=", checks, " failures=", failures)
	quit(int(failures != 0))


func layout(b: Core) -> void:
	var normal := Core.new(NORMAL)
	var m := b.data.map
	var base := normal.data.map
	for key: String in ["dimensions", "grid_rows", "tile_legend", "bridges", "player_spawns", "escorts"]:
		check(m[key] == base[key], "stage parity " + key)
	check(b.state.escort_goals == normal.state.escort_goals, "pier")
	check(m.design_notes.display.landmarks == base.design_notes.display.landmarks, "landmarks")
	check(b.state.bridges.canal.enemy_operable and not normal.state.bridges.canal.enemy_operable, "opt in")
	check(b.state.turn_limit == 10 and normal.state.turn_limit == 12, "deadlines")
	check(b.state.remaining() == 10 and m.enemies.size() == 18 and b.state.reserves.size() == 6, "density")
	for unit: Core.Unit in b.state.living("player"):
		check(unit.stats == normal.state.units[unit.id].stats, "unchanged ally " + unit.id)
	var gear: Array = []
	var squads := {}
	var elites := {}
	for foe: Core.Unit in b.state.living("enemy"):
		check(foe.ai == "squad_linked" and not foe.active, "linked " + foe.id)
		if not squads.has(foe.squad):
			squads[foe.squad] = []
		var role: String = foe.weapon().family
		if role in ["sword", "lance", "axe"]:
			role = "front"
		elif role in ["bow", "crossbow"]:
			role = "ranged"
		elif role in ["hidden", "staff"]:
			role = "support"
		else:
			role = "magic"
		squads[foe.squad].append(role)
		for item: Dictionary in foe.inventory:
			gear.append(item.id)
		for skill: String in foe.skills:
			if skill in ["lunge", "seal_def", "poison_strike"]:
				elites[skill] = foe.id
				var info := foe.skill_details()
				check(info[0].id == skill and not info[0].description.is_empty(), "visible " + skill)
	check(squads.size() == 4 and elites.size() == 3, "four squads and three specialist skills")
	for roles: Array in squads.values():
		check(roles.size() <= 5 and roles.has("front") and roles.has("ranged") and roles.has("magic")
				and roles.has("support"), "mixed squad")
	for item: String in ["shuriken", "ice_tome", "dark_tome", "freeze_staff", "armorslayer", "horseslayer",
			"longbow", "piercing_crossbow", "physic_staff", "heal_staff"]:
		check(item in gear, "equipment " + item)
	var captain: Core.Unit = b.state.units.captain
	check(captain.shields == 3 and captain.ultimate.telegraph_turns == 1 and "adjacent_boost" in captain.skills, "captain")
	check(m.reinforcements.enabled and not m.reinforcements.same_turn_action, "safe waves")
	var s := b.state
	var front := Core.Actions.forecast_from(s, s.units.south_bow, Vector2i(7, 9), s.units.wshield.pos, -1)
	var back := Core.Actions.forecast_from(s, s.units.south_bow, Vector2i(7, 6), s.units.wmage.pos, -1)
	var front_hits := ceili(float(s.units.wshield.hp) / front.attack.base_damage)
	var back_hits := ceili(float(s.units.wmage.hp) / back.attack.base_damage)
	check(front_hits in [2, 3] and back_hits in [1, 2], "piercing crossbow pressure")
	var basic := b.preview("hero", Vector2i(8, 10), s.units.winch.pos)
	check(basic.target_hp > 0 and basic.attack.base_damage < s.units.winch.hp, "basic attack needs support")
	var pike := Core.Actions.forecast_from(s, s.units.pike, Vector2i(5, 7), s.units.wagon1.pos, -1)
	check(pike.attack.effective, "wagon cavalry vulnerability")
	print("V8 Conquest crossbow hits to KO front/back=", front_hits, "/", back_hits)


func play(direct: bool) -> void:
	var b := Core.new(DATA)
	var replay := Core.new(DATA)
	var s := b.state
	var route: Array = BRIDGE_ROUTE if direct else NORTH_ROUTE
	var announced := {}
	var arrived := {}
	var chased := {}
	var crossed := {}
	var north := {}
	var skills := {}
	var arts := 0
	var effective := 0
	var breaks := 0
	var minimum := 45
	if direct:
		check(b.toggle_bridge("hero", "canal"), "lower on T1")
	for i: int in route.size():
		var turn := i + 1
		if not check(s.turn == turn and s.phase == "player" and s.result == "", "player T%d" % turn):
			return
		if turn in [3, 5]:
			check(s.warnings.size() == 3, "three marks")
			for mark: Dictionary in s.warnings:
				check(mark.type == "reinforcement" and mark.turn == turn and mark.due == turn + 1, "one turn notice")
				check(not s.units.has(mark.unit) and not announced.has(mark.unit), "prior notice")
				announced[mark.unit] = mark
		for event: Dictionary in s.events:
			if event.kind != "reinforcement":
				continue
			var mark: Dictionary = announced.get(event.unit, {})
			if not check(not mark.is_empty(), "marked spawn"):
				return
			var actor := s.units[event.unit]
			check(turn in [4, 6] and turn == mark.due and actor.pos in mark.area and actor.ai == "charge", "charge spawn")
			check(actor.spawn_turn == turn and not actor.spawn.same_turn_action and Core.Actions.threat(s, actor).is_empty(), "no threat")
			arrived[actor.id] = turn
		if turn == 4:
			var rider: Core.Unit = s.units.rear_rider
			var retaliation := Core.Actions.forecast_from(s, s.units.hero, Vector2i(1, 7), rider.pos, -1)
			check(not retaliation.can_reply and not retaliation.countered, "arrival turn no counter")
		if turn in [4, 6]:
			check(arrived.values().count(turn) == 3, "wave size")
		for cmd: Array in route[i]:
			var to := Vector2i(cmd[1], cmd[2])
			var target := Vector2i(cmd[3], cmd[4]) if cmd.size() > 3 else Core.Grid.NONE
			var slot: int = cmd[5] if cmd.size() > 3 else -1
			var art: String = cmd[6] if cmd.size() == 7 else ""
			replay.state.restore(s.snapshot())
			var forecast := b.preview(cmd[0], to, target, slot, art)
			if not check(not forecast.is_empty() and b.act(cmd[0], to, target, slot, art), "T%d %s" % [turn, cmd]):
				return
			if forecast.kind == "attack":
				var other := s.units[forecast.other]
				check(replay.act(cmd[0], to, target, slot, art) and replay.state.snapshot() == s.snapshot(),
						"live HP, position, events and RNG reproduce without prior preview")
				var ordinary := true
				for event: Dictionary in s.events:
					if event.kind == "strike":
						ordinary = ordinary and event.hit and not event.critical
						breaks += int(event["break"] == "break" and event.target == other.id)
				if ordinary:
					check(other.hp == forecast.target_hp and other.pos == forecast.target_end_pos, "ordinary hit HP/position")
				else:
					check(forecast.attack.strikes.front() == forecast.attack.damage, "nominal first strike")
				arts += int(art != "")
				effective += int(forecast.attack.effective)
		var preview := b.escort_preview()
		check(b.end_turn(), "end")
		for event: Dictionary in s.events:
			if event.kind == "escort":
				check(preview[event.unit].path == event.path, "actual convoy path")
				for pos: Vector2i in event.path:
					if pos in s.bridges.canal.cells:
						crossed[event.unit] = true
					if pos.x == 10 and pos.y <= 2:
						north[event.unit] = true
		for id: String in arrived:
			if arrived[id] == turn:
				check(not s.ready(s.units[id]), "arrival lock")
		while b.enemy_step():
			var actor: String = b.history.back().unit
			if arrived.has(actor):
				check(turn > arrived[actor], "no spawn turn action")
				if turn == arrived[actor] + 1:
					chased[actor] = turn
			for event: Dictionary in s.events:
				if event.kind in ["poison_strike", "seal_def", "lunge", "status", "telegraph"]:
					skills[event.kind] = true
			for id: String in s.escorts:
				minimum = mini(minimum, s.units[id].hp)
		for ally: Dictionary in b.data.map.player_spawns:
			check(s.units[ally.unit_id].alive(), "survive " + ally.unit_id)
	check(arrived.size() == 6 and chased.values().count(5) == 3 and chased.values().count(7) == 3, "pursuit after both waves")
	check(skills.has("status") and skills.has("seal_def" if direct else "poison_strike"), "actual skill pressure")
	check(crossed.size() == (2 if direct else 0) and north.size() == (0 if direct else 2), "both used chosen route")
	check(s.result == "victory" and s.turn == route.size() and s.turn <= 10 and b.rewinds == 3, "clean clear")
	for id: String in s.escorts:
		check(s.escorts[id].arrived and s.units[id].hp > 0, "delivered " + id)
	check(arts > 0 and effective > 0 and breaks > 0, "arts, effective attacks and breaks")
	print("V8 Conquest bridge=", direct, " result=", s.result, " turn=", s.turn, " allies=", s.living("player").size(),
			" wagons=", s.units.wagon1.hp, "/", s.units.wagon2.hp, " min=", minimum, " skills=", skills.keys(),
			" pursuit=", chased, " arts/effective/breaks=", [arts, effective, breaks])


func capture(b: Core) -> Dictionary:
	return {"state": b.state.snapshot(), "history": b.history.duplicate(true), "route": b.escort_preview(),
			"rewinds": b.rewinds, "bridges": b.state.bridges.duplicate(true)}


func round_trip(b: Core, before: Dictionary, label: String) -> void:
	var after := capture(b)
	var slot := "user://test_v8_conquest_%d.bin" % OS.get_process_id()
	var resumed := Core.new(DATA)
	if not check(Suspend.save(b, slot) == OK and Suspend.resume(resumed, slot), label + " resume"):
		return
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(slot)) == OK, "isolated save")
	check(capture(resumed) == after, label + " full snapshot, routes and history")
	var entry: Dictionary = resumed.history.back()
	if not check(resumed.rewind(), label + " rewind"):
		return
	before.rewinds -= 1
	check(capture(resumed) == before, label + " exact prior state")
	if entry.phase == "enemy":
		check(resumed.enemy_step(), label + " replay enemy")
	else:
		check(resumed.act(entry.unit, entry.to, resumed.state.units[entry.other].pos), label + " replay player")
	after.rewinds -= 1
	check(capture(resumed) == after, label + " replay including RNG and events")


func skills() -> void:
	var b := Core.new(DATA)
	var s := b.state
	var hero: Core.Unit = s.units.hero
	var foe: Core.Unit = s.units.winch
	var origin := Vector2i(8, 10)
	var target := foe.pos
	check(hero.set_skills(["poison_strike", "seal_def", "lunge"]), "player loadout")
	var before := capture(b)
	var plan := b.preview(hero.id, origin, target)
	if not check(not plan.is_empty() and plan.post_combat.size() == 3, "preview all post-combat effects"):
		return
	check(capture(b) == before and plan == b.preview(hero.id, origin, target), "pure forecast")
	check(plan.post_combat[0].amount == 7 and plan.target_hp == foe.hp - plan.attack.total - 7, "20 percent")
	check(plan.end_pos == target and plan.target_end_pos == origin and plan.canto_area.is_empty(), "swap forecast")
	check(b.act(hero.id, origin, target), "execute melee")
	check(s.events.slice(-3) == plan.post_combat and s.events.back().kind == "lunge", "ordered effects")
	check(hero.hp == plan.hp and foe.hp == plan.target_hp and hero.pos == target and foe.pos == origin, "swap result")
	check(s.events.back().target_to == origin and s.events.back().to == target, "animation endpoints")
	check(foe.value("def", {}) == foe.stats.def - 4, "defense sealed")
	round_trip(b, before, "lunge")
	foe.apply_debuff(b.data.weapons.shuriken)
	check(foe.value("def", {}) == foe.stats.def - 4, "no stacking with shuriken")
	s.change_phase()
	check(foe.value("def", {}) == foe.stats.def - 4, "through recipient turn")
	s.change_phase()
	check(not foe.timed.has("seal_def") and foe.value("def", {}) == foe.stats.def - 2, "seal expires independently")

	# Boundary fixtures use the same combat rolls and change just the target HP.
	b = Core.new(DATA)
	hero = b.state.units.hero
	foe = b.state.units.winch
	hero.set_skills(["poison_strike"])
	foe.hp = int(plan.attack.total) + 3
	var cap := b.preview(hero.id, origin, target)
	check(cap.target_hp == 1 and cap.post_combat[0].amount == 2, "nonlethal cap")
	check(b.act(hero.id, origin, target) and foe.hp == 1 and foe.alive(), "HP 1 survived")
	check(b.rewind(), "undo poison")
	foe.hp = 1
	check(b.preview(hero.id, origin, target).post_combat.is_empty(), "no poison on kill")

	b = Core.new(DATA)
	s = b.state
	hero = s.units.hero
	hero.set_skills(["lunge"])
	var boss_plan := Core.Actions.forecast_from(s, hero, Vector2i(12, 6), s.units.captain.pos, -1)
	check(boss_plan.target_hp > 0 and boss_plan.post_combat.is_empty(), "immobile boss")
	var cart := Core.Actions.forecast_from(s, s.units.winch, Vector2i(4, 8), s.units.wagon1.pos, -1)
	check(cart.target_hp > 0 and cart.post_combat.is_empty(), "escort immune")
	var rider: Core.Unit = s.units.rider
	rider.set_skills(["lunge"])
	var far := Core.Actions.forecast_from(s, rider, Vector2i(8, 9), target, 0)
	check(far.post_combat.is_empty(), "no ranged swap")
	var near := Core.Actions.forecast_from(s, rider, origin, target, 1)
	check(near.end_pos == target and near.target_end_pos == origin, "cavalry swap")
	s.grid.cells[target] = s.grid.cells[target].duplicate(true)
	s.grid.cells[target].passable.cavalry = false
	var blocked := Core.Actions.forecast_from(s, rider, origin, target, 1)
	check(blocked.post_combat.is_empty() and blocked.end_pos == origin, "wrong terrain")
	var enemy := Core.Actions.forecast_from(s, s.units.winch, Vector2i(5, 7), hero.pos, -1)
	check(enemy.end_pos == hero.pos and enemy.target_end_pos == Vector2i(5, 7), "enemy initiator")

	b = Core.new(DATA)
	s = b.state
	s.units.winch.set_skills(["seal_def", "poison_strike"])
	var reply := b.preview("hero", origin, s.units.winch.pos)
	check(reply.post_combat.size() == 1 and reply.post_combat[0].kind == "seal_def", "defender seal only")
	check(b.act("hero", origin, s.units.winch.pos), "counter seal")
	s.change_phase()
	check(s.units.hero.timed.has("seal_def"), "not lost at current phase end")
	s.change_phase()
	s.change_phase()
	check(not s.units.hero.timed.has("seal_def"), "expires after next own phase")


func sabotage() -> void:
	var b := Core.new(DATA)
	var s := b.state
	check(b.toggle_bridge("hero", "canal") and b.end_turn(), "open bridge")
	check(s.bridges.canal.down and s.unit_at(Vector2i(8, 8)) == s.units.hero, "occupied lever")
	for id: String in ["winch", "south_bow", "south_blade", "south_ice"]:
		check(s.units[id].active, "linked warehouse squad")
	while b.enemy_step():
		check(s.bridges.canal.down, "lever held")
	check(s.units.wagon1.hp == 1 and s.units.wagon1.pos == Vector2i(7, 7), "no enemy lunge on wagon")
	check(b.act("hero", Vector2i(9, 7)), "step off lever and stop wagons")
	check(not s.bridge_clear("canal"), "enemy on deck")
	check(b.act("wbow", Vector2i(9, 6), Vector2i(11, 8), 2, "aim"), "cover bridge")
	check(b.act("rider", Vector2i(12, 7), Vector2i(11, 8), 0, "thrust"), "clear deck")
	check(b.end_turn() and s.bridge_clear("canal"), "unoccupied")
	var before := capture(b)
	check(b.enemy_step() and b.history.back().kind == "bridge", "enemy prioritizes lever")
	check(s.events.back() == {"kind": "bridge", "unit": "winch", "bridge": "canal", "down": false}, "sabotage")
	check(s.units.winch.acted and s.units.winch.pos == Vector2i(8, 8) and not s.bridges.canal.down, "operator")
	check(not s.grid.tile(Vector2i(10, 7)).passable.cavalry, "actual raised bridge")
	check(b.escort_preview().wagon1.route.has(Vector2i(10, 2)), "new route over north bank")
	round_trip(b, before, "enemy bridge")
	# Same legal position, remove each required permission in isolation.
	s.restore(before.state)
	s.bridges.canal.enemy_operable = false
	check(Core.AI.choose(s).get("kind") != "bridge", "disabled by bridge")
	s.bridges.canal.enemy_operable = true
	s.units.winch.active = false
	check(Core.AI.choose(s).get("kind") != "bridge", "inactive")
	s.units.winch.active = true
	s.units.wagon1.pos = Vector2i(10, 7)
	check(Core.AI.choose(s).get("kind") != "bridge", "convoy lock")
	var d := Core.Data.new(DATA)
	d.map.erase("bridge_rules")
	d.map.bridges[0].enemy_operable = true
	check(d.validate() == "" and Core.State.new(d).bridges.canal.enemy_operable, "inline opt-in")
	d.map.bridges[0].enemy_operable = "false"
	check(d.validate() != "", "invalid permission")


func staff() -> void:
	# Only the staff and a physical finisher are active. Both can reach a rider.
	var b := Core.new(DATA)
	var s := b.state
	var rider: Core.Unit = s.units.rider
	rider.pos = Vector2i(17, 9)
	s.change_phase()
	for enemy: Core.Unit in s.living("enemy"):
		enemy.active = enemy.id in ["frost", "quay_sword"]
	check(not Core.AI.best_action(s, s.units.quay_sword).is_empty(), "competing attack")
	var plan := Core.AI.choose(s)
	if not check(plan.get("kind") == "status" and plan.unit == "frost" and plan.other == "rider", "staff first"):
		return
	var before := capture(b)
	check(b.enemy_step() and s.events.back().hit and s.movement_budget(rider) == 0, "freeze hit")
	round_trip(b, before, "freeze")
	s.change_phase()
	check(s.destinations(rider) == {rider.pos: 0}, "frozen during player turn")
	s.change_phase()
	check(s.movement_budget(rider) == 7, "freeze expires")


func boss() -> void:
	var b := Core.new(DATA)
	var s := b.state
	var captain: Core.Unit = s.units.captain
	s.units.hero.pos = Vector2i(13, 7)
	s.change_phase()
	for enemy: Core.Unit in s.living("enemy"):
		enemy.active = enemy == captain
	check(b.enemy_step() and s.events.back().kind == "telegraph", "boss warning")
	check(captain.stance.due == 2 and s.units.hero.pos in captain.stance.area, "one turn to dodge")
	s.change_phase()
	s.change_phase()
	check(b.enemy_step() and s.events[1].kind == "ultimate", "telegraphed release")


func legacy() -> void:
	var b := Core.new(NORMAL)
	var slot := "user://test_v8_skill_catalog_%d.bin" % OS.get_process_id()
	check(b.toggle_bridge("hero", "canal") and b.end_turn(), "legacy board")
	for id: String in ["poison_strike", "seal_def", "lunge"]:
		b.data.skills.erase(id)
	check(Suspend.save(b, slot) == OK, "pre-expansion catalog")
	var normal := Core.new(NORMAL)
	check(Suspend.resume(normal, slot) and capture(b) == capture(normal), "old normal save accepted")
	check(not Suspend.resume(Core.new(DATA), slot), "reject different map")
	var changed := Core.new(NORMAL)
	changed.data.skills.stride.bonus.mov = 2
	check(not Suspend.resume(changed, slot), "reject changed existing definitions")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(slot)) == OK, "clean up")
