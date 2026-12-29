extends SceneTree

const Core := preload("res://scripts/core/battle.gd")
const DATA := "res://data/units_map_k7.json"

const FENCE := Vector2i(12, 7)
const LADDER := Vector2i(13, 5)
const CHEST := Vector2i(14, 3)

# Commands are [actor, destination, optional target ID ("B" for fence), slot, art].
# Let the real AI choose every response. No state edits, rewinds or RNG overrides.
const BRIDGE := [
	[ # Turn 1
		["tank", Vector2i(8, 9)],
		["hero", Vector2i(7, 10)],
		["horse", Vector2i(9, 10)],
		["bow", Vector2i(7, 11)],
		["mage", Vector2i(9, 11)],
		["heal", Vector2i(8, 11)]
	],
	[ # Turn 2
		["mage", Vector2i(9, 11), "blade"],
		["bow", Vector2i(7, 11), "pike", 0, "aim"],
		["tank", Vector2i(8, 9), "pike", 0, "smash"],
		["hero", Vector2i(7, 8), "axe", 1, "heavy_slash"],
		["horse", Vector2i(9, 8)],
		["heal", Vector2i(7, 9), "hero"]
	],
	[ # Turn 3
		["hero", Vector2i(7, 8), "raider", 1, "heavy_slash"],
		["bow", Vector2i(9, 9), "throw", 0, "aim"],
		["horse", Vector2i(9, 7), "throw", 0, "thrust"],
		["tank", Vector2i(8, 7), "throw", 1, "smash"],
		["heal", Vector2i(9, 8), "horse"],
		["mage", Vector2i(8, 8)]
	]
]

const FRONT := [
	[ # Turn 4
		["mage", Vector2i(7, 7), "wall"],
		["tank", Vector2i(7, 6), "wall", 0, "smash"],
		["hero", Vector2i(8, 5)],
		["heal", Vector2i(8, 6), "hero"],
		["horse", Vector2i(8, 4), "fire", 1, "thrust"],
		["bow", Vector2i(9, 6), "fire", 0, "aim"]
	],
	[ # Turn 5
		["hero", Vector2i(6, 4), "sniper", 1, "heavy_slash"],
		["mage", Vector2i(7, 4), "sniper"],
		["heal", Vector2i(8, 5), "horse"],
		["tank", Vector2i(8, 3)],
		["horse", Vector2i(9, 3), "guard", 1, "thrust"],
		["bow", Vector2i(8, 2), "guard", 0, "aim"]
	],
	[ # Turn 6
		["mage", Vector2i(7, 2), "guard"],
		["bow", Vector2i(8, 4), "guard", 0, "aim"],
		["tank", Vector2i(8, 2), "guard", 0, "smash"],
		["hero", Vector2i(9, 2), "priest", 1, "heavy_slash"],
		["horse", Vector2i(8, 1), "priest", 0, "thrust"],
		["heal", Vector2i(8, 3), "tank"]
	],
	[ # Turn 7
		["bow", Vector2i(10, 4), "captain", 0, "aim"],
		["horse", Vector2i(8, 1), "captain", 1, "thrust"],
		["mage", Vector2i(10, 3), "captain"],
		["hero", Vector2i(9, 1), "captain", 1, "heavy_slash"],
		["tank", Vector2i(10, 2), "captain", 0, "smash"]
	]
]

const FLANK := [
	[ # Turn 4
		["hero", Vector2i(11, 7), "B", 1, "heavy_slash"],
		["mage", Vector2i(12, 7)],
		["tank", Vector2i(10, 7)],
		["heal", Vector2i(11, 8), "hero"],
		["bow", Vector2i(11, 6)]
	],
	[ # Turn 5
		["mage", Vector2i(13, 4)],
		["hero", Vector2i(13, 5)],
		["bow", Vector2i(13, 7)],
		["tank", Vector2i(13, 6)],
		["heal", Vector2i(12, 7)]
	],
	[ # Turn 6
		["hero", Vector2i(14, 3)],
		["mage", Vector2i(12, 2), "priest"],
		["bow", Vector2i(13, 4), "fire", 0, "aim"],
		["tank", Vector2i(13, 3)],
		["heal", Vector2i(13, 5)]
	],
	[ # Turn 7
		["bow", Vector2i(13, 4), "fire", 0, "aim"],
		["hero", Vector2i(12, 1), "priest", 1, "heavy_slash"],
		["tank", Vector2i(11, 2)],
		["mage", Vector2i(12, 2)],
		["heal", Vector2i(12, 3)]
	],
	[ # Turn 8
		["bow", Vector2i(11, 3), "captain", 0, "aim"],
		["tank", Vector2i(10, 2), "captain", 0, "smash"],
		["mage", Vector2i(11, 2), "captain"],
		["hero", Vector2i(11, 1), "captain", 3, "heavy_slash"]
	]
]

var failures: int = 0


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL MAP_K7 ", label)
	return ok


func _initialize() -> void:
	var b := Core.new(DATA)
	if check(b.data.error == "", b.data.error):
		check(b.data.validate() == "", "BattleData.validate")
		check_board(b)
		play(false)
		play(true)
	print("MAP_K7 failures=", failures)
	quit(int(failures != 0))


func check_board(b: Core) -> void:
	var s := b.state
	var g := s.grid
	check(b.data.map.id == "MAP_K7" and g.size == Vector2i(18, 14), "board")
	check(s.living("enemy").size() == 11 and s.living("player").size() == 6, "deployment")
	check(s.hero_id == "hero" and s.boss_id == "captain" and s.units.captain.shields == 3, "objectives")
	for prop: Dictionary in b.data.map.props:
		check(prop.glb.ends_with(".glb") and FileAccess.file_exists("res://assets/props/" + prop.glb), prop.glb)
	var foot := Vector2i(13, 6)
	var top := Vector2i(13, 4)
	check(g.step_cost(foot, LADDER, "infantry") == 2 and g.step_cost(LADDER, top, "infantry") == 1, "climb")
	check(s.units.horse.job.movement == "cavalry" and g.step_cost(foot, LADDER, "cavalry") < 0
			and g.step_cost(top, LADDER, "cavalry") < 0, "mounted restriction")
	check(g.path(Vector2i(11, 7), FENCE, "infantry").is_empty(), "closed fence")
	check(g.step_cost(Vector2i(9, 5), Vector2i(9, 4), "infantry") < 0, "wall")
	check(g.tile(Vector2i(10, 6)).def_bonus > 0 and g.tile(Vector2i(10, 6)).avoid_bonus > 0, "pillar")
	for x: int in range(7, 10):
		check(g.path(Vector2i(x, 11), Vector2i(x, 7), "cavalry", 4).size() == 5, "bridge and stairs")
	check(g.step_cost(Vector2i(7, 9), Vector2i(6, 9), "infantry") < 0, "river")
	var gate := g.path(s.units.horse.pos, Vector2i(8, 3), "cavalry")
	check(Vector2i(7, 4) in gate or Vector2i(8, 4) in gate, "mounted gate route")
	var sniper: Core.Unit = s.units.sniper
	check(g.in_range(sniper.pos, Vector2i(6, 7), sniper.weapon(0))
			and not g.in_range(sniper.pos, Vector2i(9, 4), sniper.weapon(0)), "downhill range 4 only")
	var danger := b.danger_zone()
	for unit: Core.Unit in s.living("player"):
		check(not danger.has(unit.pos), "spawn risk " + unit.id)
		check(s.destinations(unit).size() > 1, "blocked " + unit.id)
	check(b.end_turn(), "idle opening")
	while b.enemy_step():
		check(false, "enemy acted against idle deployment")
	for unit: Core.Unit in s.units.values():
		check(unit.pos == unit.home and unit.hp == unit.stats.hp, "idle opening " + unit.id)


func play(flank: bool) -> void:
	var b := Core.new(DATA)
	var s := b.state
	var boss: Core.Unit = s.units.captain
	var route: Array = BRIDGE + (FLANK if flank else FRONT)
	var visited: Dictionary = {}
	var collected: bool = false
	var due: int = -1
	var cancelled: bool = false
	var shields: Array[int] = []
	var reward_hit: bool = false
	for turn: Array in route:
		for cmd: Array in turn:
			var target := Core.Grid.NONE
			if cmd.size() > 2:
				target = FENCE if cmd[2] == "B" else s.units[cmd[2]].pos
			var slot: int = cmd[3] if cmd.size() > 3 else 0
			var art: String = cmd[4] if cmd.size() > 4 else ""
			var plan := b.preview(cmd[0], cmd[1], target, slot, art)
			if not check(not plan.is_empty() and b.act(cmd[0], cmd[1], target, slot, art),
					"turn %d command %s" % [s.turn, cmd]):
				return
			for pos: Vector2i in plan.path:
				visited[pos] = true
				if pos == LADDER:
					check(s.units[cmd[0]].job.movement == "infantry", "ladder user")
			for e: Dictionary in s.events:
				match e.kind:
					"barricade":
						check(e.to == FENCE and e.hp == 0 and s.grid.step_cost(
								Vector2i(11, 7), FENCE, "infantry") == 1, "breach")
					"chest":
						collected = e.unit == "hero" and e.item == "armorslayer" and not e.convoy
					"strike":
						if e.target == boss.id and e.hit:
							if e["break"] in ["shield", "shield_break"]:
								shields.append(int(e.shields))
							if e.item == "armorslayer" and e.hp == 0:
								reward_hit = true
					"cancel":
						cancelled = e.unit == boss.id and due == s.turn and boss.alive() \
								and boss.stance.is_empty() and boss.shields == 0
		if s.result != "":
			break
		if not check(b.end_turn(), "end turn"):
			return
		while b.enemy_step():
			for e: Dictionary in s.events:
				check(e.kind != "ultimate", "ultimate fired")
				if e.kind == "telegraph" and e.unit == boss.id:
					check(boss.shields == 3 and e.due == s.turn + 1 and not boss.stance.is_empty(), "warning")
					due = e.due
		if s.turn == 2:
			check(s.living("player").size() == 6 and not s.units.throw.active, "controlled bridge pull")
			check(s.units.pike.active and s.units.blade.active and s.units.axe.active, "bridge squad")
	check(s.result == "victory" and not boss.alive() and s.units.hero.alive(), "win")
	check(s.living("player").size() == 6 and b.rewinds == 3 and s.turn == route.size(), "clean clear")
	check(cancelled and shields == [2, 1, 0], "live shield interruption")
	var gate: bool = Vector2i(7, 4) in visited or Vector2i(8, 4) in visited
	check(gate != flank and visited.has(LADDER) == flank and visited.has(FENCE) == flank, "route")
	check(s.grid.obstacles.has(FENCE) != flank and s.grid.chests.has(CHEST) != flank, "terrain state")
	check(collected == flank and reward_hit == flank and visited.has(CHEST) == flank, "optional reward")
	if flank:
		check(s.units.wall.alive() and s.units.sniper.alive() and s.units.guard.alive(), "bypass")
	print("MAP_K7 ", "B" if flank else "A", " turn=", s.turn, " result=", s.result,
			" allies=", s.living("player").size(), " enemies=", s.living("enemy").size(),
			" shields=", shields, " cancelled=", cancelled, " reward kill=", reward_hit)
