extends SceneTree

const Core := preload("res://scripts/core/battle.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const DATA := "res://data/units_map_v8.json"
const BRIDGE := "canal"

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
		board(b)
		play(true, false)
		play(false, false)
		play(true, true)
		merge()
		orders()
		defeats()
		persistence()
		invalid()
	print("MAP_V8 checks=", checks, " failures=", failures)
	quit(int(failures != 0))


func board(b: Core) -> void:
	var s := b.state
	check(b.data.map.id == "MAP_V8" and s.turn_limit == 12, "chapter")
	check(s.remaining() == 10 and s.escorts.size() == 2 and s.living("enemy").size() == 11, "deployment")
	check(s.reserves.is_empty() and s.warnings.is_empty() and not b.data.map.reinforcements.enabled, "no waves")
	var danger := b.danger_zone()
	for u: Core.Unit in s.living("player"):
		check(u.job.movement in ["infantry", "cavalry"], "ground only")
		check(not danger.has(u.pos), "safe deployment " + u.id)
	for id: String in s.escorts:
		var u := s.units[id]
		check(not s.ready(u) and u.weapon().is_empty() and not b.act(id, u.pos), "automatic only")
	check("wagon1" not in b.trade_partners("wbow", Vector2i(4, 6)), "no cargo trades")
	var plans := b.escort_preview()
	plans.wagon1.route.clear()
	plans.wagon2.to = Vector2i.ZERO
	check(b.escort_preview().wagon1.route.size() == 29 and b.escort_preview().wagon2.to == Vector2i(6, 7), "copy")
	check(b.toggle_bridge("hero", BRIDGE), "lower")
	check(b.escort_preview().wagon1.route.size() == 19, "shortcut")
	for y: int in [7, 8]:
		for x: int in 24:
			check(s.grid.tile(Vector2i(x, y)).passable.cavalry, "two full lanes including deck and pier")
	for y: int in [1, 2]:
		for x: int in range(8, 20):
			check(s.grid.tile(Vector2i(x, y)).passable.cavalry, "north lanes")
	for y: int in range(2, 8):
		for x: int in [8, 9, 18, 19]:
			check(s.grid.tile(Vector2i(x, y)).passable.cavalry, "bank lanes")
	for p: Vector2i in s.grid.cells:
		var terrain: String = s.grid.tile(p).terrain
		if terrain in ["warehouse", "merchant_house"]:
			var neighbors := 0
			for delta: Vector2i in Core.Grid.STEPS:
				neighbors += int(s.grid.tile(p + delta).get("terrain") == terrain)
			check(neighbors >= 2, "multi-cell building " + str(p))


func finish_turn(b: Core) -> void:
	check(b.end_turn(), "end turn")
	while b.enemy_step():
		pass


func play(direct: bool, obstruct: bool) -> void:
	var b := Core.new(DATA)
	var s := b.state
	if direct:
		check(b.toggle_bridge("hero", BRIDGE), "move and lower bridge")
	if obstruct:
		check(b.act("wshield", Vector2i(6, 7)), "deliberate roadblock")
	var crossed := {}
	var north := {}
	var enemies_acted := 0
	var arrived := 0
	for i: int in s.turn_limit:
		if s.result != "":
			break
		screen(b)
		var before := s.snapshot()
		var plans := b.escort_preview()
		check(before == s.snapshot() and plans == b.escort_preview(), "pure preview")
		check(plans.keys()[0] == "wagon1", "nearer first despite reversed JSON")
		if obstruct and i == 0:
			check(plans.wagon1.blocked_by == "wshield" and plans.wagon1.to == Vector2i(5, 7), "safe stop")
		if obstruct and i == 1:
			check(s.units.wshield.pos != Vector2i(6, 7) and plans.wagon1.to == Vector2i(8, 7), "automatic recovery")
		check(b.end_turn(), "commit escort")
		for e: Dictionary in s.events:
			if e.kind != "escort":
				continue
			var plan: Dictionary = plans[e.unit]
			check(plan.route.back() in s.escort_goals and plan.route.slice(0, plan.path.size()) == plan.path, "route")
			check(e.to == plan.to and e.path == plan.path and e.to == s.units[e.unit].pos, "exact movement")
			check(e.path.size() <= 4 and e.path[0] == before.units[e.unit].pos, "speed and origin")
			for j: int in range(1, e.path.size()):
				var pos: Vector2i = e.path[j]
				check(s.grid.step_cost(e.path[j - 1], pos, "cavalry") == 1, "legal ground step")
				if pos in s.bridges.canal.cells:
					crossed[e.unit] = true
				if pos.x == 10 and pos.y <= 2:
					north[e.unit] = true
			if e.arrived:
				arrived += 1
				check(e.to in s.escort_goals and not s.deployed(s.units[e.unit]), "safe unloading")
		check((s.result == "victory") == (arrived == 2), "both required")
		if arrived == 0:
			check(s.units.wagon1.pos != s.units.wagon2.pos, "no overlap")
		while b.enemy_step():
			enemies_acted += 1
	check(enemies_acted > 0 and s.result == "victory" and arrived == 2, "real opposition")
	check(s.turn == (7 if direct else 10) and s.bridges.canal.down == direct, "route timing")
	check(crossed.size() == (2 if direct else 0) and north.size() == (0 if direct else 2), "actual crossings")
	check(s.units.captain.alive() and s.units.hero.alive(), "commander optional")
	check(not b.end_turn() and not b.enemy_step(), "terminal")
	print("V8 bridge=", direct, " block=", obstruct, " turn=", s.turn, " ", s.result,
			" players=", s.living("player").size(), " enemies=", s.living("enemy").size(),
			" captain=", s.units.captain.hp, " carts=", s.units.wagon1.hp, "/", s.units.wagon2.hp)


# Screen ahead of the convoy. Keep the planned corridor open and use only
# legal moves and basic weapons / staves, with no attacks on the captain.
func screen(b: Core) -> void:
	var s := b.state
	var plans := b.escort_preview()
	var lane: Dictionary = {}
	var anchor: Vector2i = plans.wagon2.to
	for plan: Dictionary in plans.values():
		if not plan.arrived:
			anchor = plan.route[mini(6, plan.route.size() - 1)]
			for p: Vector2i in plan.route:
				lane[p] = true
	for id: String in ["rider", "wshield", "eshield", "hero", "wmage", "emage", "wbow", "ebow", "wheal", "eheal"]:
		var actor: Core.Unit = s.units[id]
		if not s.ready(actor):
			continue
		var best := -10000
		var dest := actor.pos
		var target := Core.Grid.NONE
		var weapon := actor.weapon()
		for pos: Vector2i in s.destinations(actor):
			if lane.has(pos) or (not s.bridges.canal.down and pos.y > 5 and pos.x < 17 and s.turn > 2):
				continue
			var score := -3 * Core.Grid.distance(pos, anchor)
			if score > best:
				best = score
				dest = pos
				target = Core.Grid.NONE
			for other: Core.Unit in s.living("player" if weapon.kind == "heal" else "enemy"):
				if other.id == "captain" or not s.grid.in_range(pos, other.pos, weapon):
					continue
				if not s.bridges.canal.down and s.turn > 2 and other.pos.y >= 7 and other.pos.x < 17:
					continue
				var action := Core.Actions.forecast_from(s, actor, pos, other.pos, -1)
				if action.is_empty():
					continue
				var value := score + 3 * absi(other.hp - int(action.target_hp))
				if action.target_hp == 0:
					value += 60
				if s.escorts.has(other.id):
					value += 80
				if value > best:
					best = value
					dest = pos
					target = other.pos
		check(b.act(id, dest, target), "escort guard " + id)


# Isolate a junction: two perpendicular approaches converge on the same
# last lane. Resolve ties by ID, then enter the very same berth in order.
func merge() -> void:
	var b := Core.new(DATA)
	var s := b.state
	s.units.wagon1.pos = Vector2i(18, 7)
	s.units.wagon2.pos = Vector2i(19, 6)
	var p := b.escort_preview()
	check(p.wagon1.path[1] == p.wagon2.path[1] and p.wagon2.blocked_by == "wagon1", "merge queue")
	check(b.end_turn() and s.units.wagon1.pos == Vector2i(21, 7) and s.units.wagon2.pos == Vector2i(20, 7), "queue spacing")
	var berth := Vector2i(22, 7)
	b = Core.new(DATA)
	s = b.state
	s.turn = s.turn_limit
	s.units.wagon1.pos = Vector2i(20, 7)
	s.units.wagon2.pos = Vector2i(21, 7)
	p = b.escort_preview()
	check(p.keys()[0] == "wagon2" and p.wagon1.to == berth and p.wagon2.to == berth, "swapped leader")
	check(b.end_turn() and s.result == "victory" and s.unit_at(berth) == null, "shared goal on last turn")
	check(b.rewind() and b.escort_preview() == p and s.result == "", "undo both deliveries")


func orders() -> void:
	var b := Core.new(DATA)
	var s := b.state
	check(not b.toggle_bridge("wheal", BRIDGE) and not b.toggle_bridge("hero", "unknown"), "range and ID")
	check(not b.set_escort_wait("rider", "wagon2", true) and b.history.is_empty(), "adjacency")
	check(b.set_escort_wait("wbow", "wagon1", true), "wait")
	check(not b.set_escort_wait("wbow", "wagon1", false), "one action")
	check(b.toggle_bridge("hero", BRIDGE) and b.history.size() == 2, "lever")
	check(b.escort_preview().wagon1.path.size() == 1 and b.escort_preview().wagon1.route.size() == 19, "held preview")
	finish_turn(b)
	check(s.units.wagon1.pos == Vector2i(4, 7) and s.escorts.wagon1.paused, "persistent wait")
	check(b.set_escort_wait("wbow", "wagon1", false), "resume")
	check(b.escort_preview().wagon1.to == Vector2i(7, 7), "progress")
	check(b.can_toggle_bridge("hero", BRIDGE) and b.toggle_bridge("hero", BRIDGE), "raise")
	check(not s.bridges.canal.down and b.escort_preview().wagon1.route.size() == 29, "rerouted")
	check(b.rewind() and s.bridges.canal.down, "undo raising")
	check(b.act("rider", Vector2i(10, 8)), "occupy deck")
	locked(b)
	check(b.rewind(), "undo occupation")
	s.units.captain.pos = Vector2i(11, 7)
	locked(b)


func locked(b: Core) -> void:
	var s := b.state
	var saved := s.snapshot()
	var size := b.history.size()
	check(s.ready(s.units.hero) and s.units.hero.pos == s.bridges.canal.lever, "operator available")
	check(not b.can_toggle_bridge("hero", BRIDGE) and not b.toggle_bridge("hero", BRIDGE), "occupied deck")
	check(s.snapshot() == saved and size == b.history.size(), "rejection is atomic")


func defeats() -> void:
	for cause: String in ["wagon", "hero", "timeout"]:
		var b := Core.new(DATA)
		var s := b.state
		if cause == "hero":
			check(b.toggle_bridge("hero", BRIDGE), "unguarded lever")
		if cause == "timeout":
			check(b.set_escort_wait("wbow", "wagon1", true), "hold first")
			check(b.set_escort_wait("wheal", "wagon2", true, Vector2i(3, 6)), "approach and hold second")
		for i: int in s.turn_limit:
			if s.result != "":
				break
			if cause == "timeout":
				check(s.turn == i + 1 and s.phase == "player", "inclusive limit")
			finish_turn(b)
		check(s.result == "defeat", cause)
		match cause:
			"wagon":
				check(not s.units.wagon1.alive() and s.units.wagon2.alive() and s.units.hero.alive(), "one destroyed")
			"hero":
				check(not s.units.hero.alive() and s.units.wagon1.alive() and s.units.wagon2.alive(), "hero fell")
			"timeout":
				check(s.turn == 12 and s.events.back().kind == "timeout" and s.living("player").size() == 12, "deadline")
		print("V8 ", cause, " ", s.result, " turn=", s.turn)


func capture(b: Core) -> Dictionary:
	return {"state": b.state.snapshot(), "plans": b.escort_preview(), "history": b.history.duplicate(true)}


func persistence() -> void:
	var b := Core.new(DATA)
	var initial := capture(b)
	check(b.toggle_bridge("hero", BRIDGE), "open road")
	finish_turn(b)
	var approach := capture(b)
	finish_turn(b)
	var deck := capture(b)
	locked(b)
	check(b.state.unit_at(Vector2i(10, 7)).id == "wagon1", "occupied by the lead wagon")
	for id: String in b.state.escorts:
		var u := b.state.units[id]
		check(u.hp > 0 and u.hp < u.stats.hp, "real damage " + id)
	check(b.state.units.wagon1.pos in b.state.bridges.canal.cells, "cart alone locks deck")
	check(b.set_escort_wait("rider", "wagon1", true, Vector2i(10, 8)), "hold on bridge")
	check(b.set_escort_wait("hero", "wagon2", true, Vector2i(8, 7)), "hold at approach")
	var paused := capture(b)
	for plan: Dictionary in paused.plans.values():
		check(plan.paused and plan.path.size() == 1 and plan.route.back() in b.state.escort_goals, "hold with route")
	var slot := "user://test_v8_%d.bin" % OS.get_process_id()
	var resumed := Core.new(DATA)
	if not check(Suspend.save(b, slot) == OK and Suspend.resume(resumed, slot), "suspend"):
		return
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(slot)) == OK, "isolated slot")
	check(capture(resumed) == paused and resumed.rewinds == 3, "full suspend equality")
	for point: Dictionary in [deck, approach, initial]:
		var index: int = point.history.size()
		check(resumed.rewind(index) and capture(resumed) == point, "rewind to %d" % index)
		for pos: Vector2i in resumed.state.bridges.canal.cells:
			check(resumed.state.grid.tile(pos).passable.cavalry == resumed.state.bridges.canal.down, "restored deck")
	check(resumed.rewinds == 0 and resumed.toggle_bridge("hero", BRIDGE) and not resumed.rewind(), "three uses")
	finish_turn(resumed)
	finish_turn(resumed)
	check(capture(resumed) == deck, "exact replay through combat and convoy")


func invalid() -> void:
	var b := Core.new(DATA)
	var m := b.data.map
	m.bridges[0].cells.append(m.bridges[0].cells[0])
	check(b.data.validate() != "", "duplicate deck")
	m.bridges[0].cells.pop_back()
	m.objectives.victory.goals[0].x = 99
	check(b.data.validate() != "", "bad pier")
	m.objectives.victory.goals[0].x = 22
	m.objectives.victory.turns = 0
	check(b.data.validate() != "", "missing deadline")
	m.objectives.victory.turns = 12
	m.escorts[0].unit_id = "hero"
	check(b.data.validate() != "", "duplicate escort ID")
