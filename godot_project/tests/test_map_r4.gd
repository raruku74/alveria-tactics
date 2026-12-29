extends SceneTree

const Core := preload("res://scripts/core/battle.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const DATA := "res://data/units_map_r4.json"
const WEST := Vector2i(5, 7)
const EAST := Vector2i(15, 7)

var failures: int = 0


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	return ok


func _initialize() -> void:
	var b := Core.new(DATA)
	if check(b.data.error == "", b.data.error):
		check(b.data.validate() == "" and b.data.map.id == "MAP_R4", "map validation")
		check(b.state.bases == {"divider": WEST, "depot": EAST} and b.state.hold_turns == 8, "bases")
		check(b.state.living("player").size() == 10 and b.state.living("enemy").size() == 6, "deployment")
		for unit: Core.Unit in b.state.living("player"):
			check(unit.job.movement in ["infantry", "cavalry"], "ground units only")
			check(not b.danger_zone().has(unit.pos), "initial safety " + unit.id)
		for prop: Dictionary in b.data.map.props:
			check(prop.glb.ends_with(".glb") and FileAccess.file_exists("res://assets/props/" + prop.glb), prop.glb)
		play(true)
		play(false)
		group()
		test_field()
		test_invalid_orders()
		test_passive_defense()
	print("MAP_R4 failures=", failures)
	quit(int(failures != 0))


# Anchor the two garrisons. Use legal forecasts within each assigned sector.
func defend(b: Core, id: String, anchor: Vector2i, radius: int) -> void:
	var s := b.state
	var actor: Core.Unit = s.units[id]
	if not s.ready(actor):
		return
	var best: Dictionary = {}
	var score: int = -9999
	var options := Core.Actions.options(actor)
	var danger := b.danger_zone()
	for pos: Vector2i in s.destinations(actor):
		var dist := Core.Grid.distance(anchor, pos)
		if dist > radius:
			continue
		var penalty: int = 2 * dist + 10 * danger.get(pos, []).size()
		if -penalty > score:
			best = {"to": pos, "target": Core.Grid.NONE, "slot": -1, "art": ""}
			score = -penalty
		for other: Core.Unit in s.units.values():
			if not other.alive() or Core.Grid.distance(pos, other.pos) > 3:
				continue
			for option: Dictionary in options:
				var plan := Core.Actions.forecast_from(s, actor, pos, other.pos, option.slot, option.art)
				if plan.is_empty():
					continue
				var value: int = 0
				if plan.kind == "heal":
					value = int(plan.amount) * 2
				if plan.kind == "attack":
					value = 2 * (other.hp - int(plan.target_hp)) + 50 * int(plan.target_hp == 0) - (actor.hp - int(plan.hp))
				if value - penalty > score:
					best = plan
					score = value - penalty
	if not best.is_empty():
		check(b.act(id, best.to, best.target, best.slot, best.art), "act " + id)


func play(water: bool) -> void:
	var b := Core.new(DATA)
	var s := b.state
	var announced: Dictionary = {}
	var arrived: Dictionary = {}
	for t: int in range(1, 9):
		if not check(s.turn == t and s.phase == "player" and s.result == "", "start turn %d" % t):
			return
		for event: Dictionary in s.events:
			if event.kind == "telegraph" and event.type == "reinforcement":
				check(event in s.warnings and event.turn == t and event.due > t, "visible advance notice")
				check(not announced.has(event.unit) and not s.units.has(event.unit), "reserve absent")
				announced[event.unit] = event
			if event.kind == "reinforcement":
				if not check(announced.has(event.unit) and not arrived.has(event.unit), "announced once"):
					return
				var notice: Dictionary = announced[event.unit]
				check(notice.due == t and event.to in notice.area and notice not in s.warnings, "arrival as marked")
				check(s.units[event.unit].spawn_turn == t, "arrival turn")
				arrived[event.unit] = t
		if t == 2:
			check(s.grid.water_tiles.size() == (4 if water else 0), "water timing")
			check(s.grid.tile(Vector2i(5, 4)).passable.infantry != water, "northern crossing")
			check(s.grid.tile(Vector2i(9, 10)).passable.cavalry == water, "southern crossing")
		if t == 5:
			check(s.units.north1.pos == (Vector2i(3, 3) if water else Vector2i(5, 5)), "detour")
		if water and t == 1:
			check(b.divert("hero"), "lever")
		for side: String in ["w", "e"]:
			var base := WEST if side == "w" else EAST
			var inward := Vector2i.RIGHT if side == "w" else Vector2i.LEFT
			defend(b, side + "shield", base, 0)
			defend(b, side + "bow", base + inward, 3)
			defend(b, side + "mage", base + inward, 3)
			defend(b, side + "heal", base + inward * (4 if t == 7 else 2), 2)
		defend(b, "hero", WEST, 3)
		var post := EAST
		if not water and t in [3, 5]:
			post = Vector2i(10, 7)
		elif not water and t == 4:
			post = WEST
		defend(b, "rider", post, 2)
		check(Core.Grid.distance(s.units.rider.pos, post) <= 2, "mobile reserve")
		if not check(b.end_turn() and s.result == "", "must face enemy phase"):
			return
		for id: String in arrived:
			if arrived[id] == t:
				check(not s.ready(s.units[id]) and Core.Actions.threat(s, s.units[id]).is_empty(), "arrival lock")
		while b.enemy_step():
			for event: Dictionary in s.events:
				check(arrived.get(event.get("unit", "")) != t, "no same-turn enemy action")
		check(s.captured == "" and s.units.hero.alive(), "hold both points")
	check(s.result == "victory" and s.turn == 8 and s.living("player").size() == 10, "defense clear")
	check(b.rewinds == 3 and s.diverted == water, "route constraints")
	check(announced.size() == 12 and arrived.size() == 12 and s.warnings.is_empty(), "all waves")
	check(not b.end_turn() and not b.enemy_step(), "terminal lock")
	print("R4 water=", water, " result=", s.result, " turn=", s.turn, " allies=", s.living("player").size(),
			" arrived=", arrived.size(), " rewinds left=", b.rewinds)


func group() -> void:
	var b := Core.new(DATA)
	var s := b.state
	for t: int in range(1, 3):
		for id: String in ["wshield", "wbow", "wheal", "wmage", "hero", "rider", "emage", "eheal", "ebow", "eshield"]:
			var unit: Core.Unit = s.units[id]
			if not s.ready(unit):
				continue
			var closest: Vector2i = unit.pos
			for p: Vector2i in s.destinations(unit):
				if Core.Grid.distance(p, WEST) < Core.Grid.distance(closest, WEST):
					closest = p
			check(b.act(id, closest), "group")
			if t == 2:
				check(Core.Grid.distance(closest, WEST) <= 4, "concentrated west")
		b.end_turn()
		while b.enemy_step():
			pass
	check(s.result == "defeat" and s.captured == "depot" and s.turn == 2, "undefended east")
	check(s.unit_at(EAST) != null and s.unit_at(EAST).team == "enemy" and s.units.hero.alive(), "occupation")
	check(s.events.back().kind == "capture" and not b.enemy_step(), "immediate defeat")
	print("R4 concentration: ", s.result, " point=", s.captured, " turn=", s.turn)


func round_trip(b: Core) -> Core:
	var path := "user://test_r4_%d_%d.bin" % [OS.get_process_id(), Time.get_ticks_usec()]
	var restored := Core.new(DATA)
	if not check(Suspend.save(b, path) == OK, "isolated suspend"):
		return b
	var ok := Suspend.resume(restored, path)
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove test slot")
	if not check(ok, "resume"):
		return b
	check(restored.state.snapshot() == b.state.snapshot() and restored.history == b.history
			and restored.rewinds == b.rewinds, "complete suspend parity")
	return restored


func finish_round(b: Core) -> void:
	check(b.end_turn(), "end turn")
	while b.enemy_step():
		pass


func test_field() -> void:
	var b := Core.new(DATA)
	var initial := b.state.snapshot()
	check(not b.divert("eshield") and b.history.is_empty(), "out-of-range switch")
	check(b.divert("hero") and not b.divert("wmage"), "single switch")
	var pending := b.state.snapshot()
	var warning: Dictionary = b.state.events.back()
	check(warning.kind == "telegraph" and warning.type == "water" and warning.due == 2
			and warning.area.size() == 4 and warning in b.state.warnings and warning.occupied_tile == "s", "water notice")
	check(b.state.grid.water_tiles.is_empty() and b.state.units.hero.acted, "no immediate flood")
	b = round_trip(b)
	var flood := Vector2i(5, 4)
	var entry := Vector2i(9, 14)
	check(b.act("wshield", flood) and b.act("rider", Vector2i(9, 9)), "occupy bed")
	check(b.end_turn(), "pre-flood")
	var hp: int = b.state.units.wshield.hp
	while b.enemy_step():
		hp = b.state.units.wshield.hp
	var g := b.state.grid
	check(b.state.units.wshield.pos == flood and hp == b.state.units.wshield.hp and hp > 0, "no flood damage")
	check(g.tile(flood).depth == "shallow" and g.step_cost(flood, Vector2i(5, 5), "infantry") == 1,
			"permanent safe exit")
	check(g.tile(Vector2i(6, 4)).depth == "deep" and g.tile(Vector2i(9, 10)).depth == "dry", "diversion")
	var wave_pending := b.state.snapshot()
	var index := b.history.size()
	check(b.act("wmage", WEST) and b.act("eshield", EAST) and b.act("rider", entry), "block marked cell")
	finish_round(b)
	check(b.state.turn == 3 and b.state.warnings.size() == 1 and not b.state.units.has("south1"), "delay")
	var retry: Dictionary = b.state.warnings.front()
	check(retry.unit == "south1" and retry.area == [entry] and retry.due == 4 and retry in b.state.events,
			"renewed warning")
	b = round_trip(b)
	check(b.act("rider", Vector2i(9, 13)), "vacate entry")
	finish_round(b)
	b = round_trip(b)
	check(b.state.turn == 4 and b.state.units.south1.pos == entry and b.state.units.south1.spawn_turn == 4,
			"delayed arrival restored")
	var hit := b.preview("rider", Vector2i(9, 13), entry, 1)
	check(not hit.is_empty() and not hit.can_reply, "no arrival counterattack")
	check(b.rewind(index) and b.state.snapshot() == wave_pending, "rewind across spawns")
	check(b.rewind(1) and b.state.snapshot() == pending, "rewind across flood")
	b = round_trip(b)
	check(b.rewind(0) and b.state.snapshot() == initial and b.rewinds == 0, "rewind before switch")
	check(b.divert("hero") and not b.rewind(), "no fourth rewind")
	print("R4 occupied ford, delayed wave, suspend and three rewinds verified")


func test_invalid_orders() -> void:
	var data := Core.Data.new(DATA)
	var wave: Dictionary = data.map.reinforcements.entries.front()
	wave.same_turn_action = true
	check(data.validate() != "", "reject immediate action")
	wave.same_turn_action = false
	wave.notice = 0
	check(data.validate() != "", "reject invisible reinforcement")
	wave.notice = 1
	data.map.diversion.notice = 0
	check(data.validate() != "", "reject invisible flood")


func test_passive_defense() -> void:
	var b := Core.new(DATA)
	var s := b.state
	check(b.act("wshield", WEST) and b.act("eshield", EAST), "initial guards")
	for t: int in range(8):
		finish_round(b)
		if s.result != "":
			break
	check(s.result == "defeat" and s.captured == "" and not s.units.hero.alive(), "protagonist fallen")
	print("R4 passive defense: ", s.result, " turn=", s.turn, " captured=", s.captured, " hero=", s.units.hero.hp)
	b = Core.new(DATA)
	check(b.act("eshield", EAST), "guard only downstream")
	for t: int in range(8):
		finish_round(b)
		if b.state.result != "":
			break
	check(b.state.result == "defeat" and b.state.captured == "divider", "upstream capture")
