extends "res://tests/test_suite.gd"


func test_map_and_catalog() -> bool:
	var data: Data = Data.new()
	eq(data.error, "", "chapter validates")
	var state: State = State.new(data)
	eq(state.grid.size, Vector2i(15, 12), "dimensions")
	eq(state.grid.cells.size(), 180, "all cells")
	eq(state.living("player").size(), 6, "player count")
	eq(state.living("enemy").size(), 11, "enemy count")
	eq(state.units[state.hero_id].pos, Vector2i(7, 10), "hero spawn")
	eq(state.units[state.boss_id].pos, Vector2i(7, 1), "boss spawn")
	eq(state.units[state.boss_id].shields, 3, "map shields")
	eq(state.grid.obstacles[Vector2i(9, 5)], 15, "barricade")
	eq(state.grid.chests[Vector2i(11, 1)].chest_id, "chest_east_01", "chest")
	eq(state.units["ally_mage"].inventory.size(), 3, "three tomes")
	data.chapter.units[state.hero_id].extra_items = ["fire_tome"]
	check(not data.validate().is_empty(), "invalid equipment rejected")
	data.chapter.units[state.hero_id].extra_items = []
	data.map.enemies[0].x = 8
	check(not data.validate().is_empty(), "duplicate spawn rejected")
	return true


func test_terrain_connections() -> bool:
	var grid: Grid = Grid.new(Data.new().map)
	for y: int in [3, 7]:
		for mode: String in ["infantry", "cavalry"]:
			var north: Vector2i = Vector2i(7, y - 1)
			var south: Vector2i = Vector2i(7, y + 1)
			eq(grid.path(north, south, mode, 2).size(), 3, "down stairs")
			eq(grid.path(south, north, mode, 2).size(), 3, "up stairs")
	var top: Vector2i = Vector2i(11, 2)
	var foot: Vector2i = Vector2i(11, 4)
	eq(grid.path(foot, top, "infantry", 3), [foot, Vector2i(11, 3), top], "ladder")
	eq(grid.path(top, foot, "infantry", 3).size(), 3, "descend")
	eq(grid.path(foot, top, "infantry", 2).size(), 0, "ladder cost")
	eq(grid.path(foot, top, "cavalry", 3).size(), 0, "no horse ladder")
	eq(grid.path(foot, top, "flier", 2).size(), 3, "fly over")
	eq(grid.path(Vector2i(5, 10), Vector2i(5, 6), "infantry", 4).size(), 0, "river")
	eq(grid.path(Vector2i(5, 10), Vector2i(5, 6), "flier", 4).size(), 5, "fly river")
	eq(grid.path(Vector2i(5, 4), Vector2i(5, 2), "flier", 2).size(), 3, "fly wall")
	eq(grid.path(top, Vector2i(12, 2), "flier").size(), 0, "turret")
	eq(grid.elevation(Vector2i(7, 7)), 0.5, "half height")
	eq(grid.elevation(Vector2i(11, 3)), 1.5, "ladder height")
	eq(grid.step_cost(Vector2i(3, 10), Vector2i(2, 10), "infantry"), 2, "forest")
	eq(grid.step_cost(Vector2i(3, 10), Vector2i(2, 10), "cavalry"), 3, "mounted forest")
	grid.cells[Vector2i(7, 7)] = grid.legend["1"]
	eq(grid.step_cost(Vector2i(7, 8), Vector2i(7, 7), "infantry"), -1, "no direct ascent")
	return true


func test_astar_matches_flood_and_occupancy() -> bool:
	var s: State = State.new(Data.new())
	var hero: Unit = s.units[s.hero_id]
	var area: Dictionary = s.destinations(hero)
	check(not area.has(Vector2i(6, 10)), "cannot stop on ally")
	check(area.has(Vector2i(5, 10)), "can transit ally")
	check(not area.has(Vector2i(6, 6)), "cannot stop on enemy")
	var line: Dictionary = {Vector2i(6, 8): true, Vector2i(7, 8): true, Vector2i(8, 8): true}
	check(s.grid.path(hero.pos, Vector2i(7, 6), "infantry", 99, line).is_empty(), "blocked bridge")
	for mode: String in ["infantry", "cavalry", "flier"]:
		var costs: Dictionary = s.grid.reachable(hero.pos, mode, 16)
		for pos: Vector2i in costs:
			var path: Array[Vector2i] = s.grid.path(hero.pos, pos, mode, costs[pos])
			var cost: int = 0
			for i: int in range(1, path.size()):
				cost += s.grid.step_cost(path[i - 1], path[i], mode)
			check(not path.is_empty() and path.front() == hero.pos and path.back() == pos \
					and cost == costs[pos], "%s optimal path to %s" % [mode, pos])
	return true


func test_ranges() -> bool:
	var s: State = State.new(Data.new())
	var bow: Dictionary = s.data.weapons.iron_bow
	var high: Vector2i = Vector2i(4, 2)
	var low: Vector2i = Vector2i(4, 5)
	check(low in s.grid.targets(high, bow), "bow down three")
	check(not s.grid.in_range(low, high, bow), "no uphill bonus")
	check(not s.grid.in_range(high, high + Vector2i.RIGHT, bow), "no bow at one")
	check(not s.grid.in_range(high, low, s.data.weapons.fire_tome), "no tome bonus")
	check(not s.grid.in_range(high, low, s.data.weapons.piercing_crossbow), "bow only")
	check(not s.grid.in_range(Vector2i(7, 3), Vector2i(7, 6), bow), "half tier not high")
	eq(s.grid.targets(high, s.data.weapons.heal_staff).size(), 4, "heal diamond")
	check(s.grid.in_range(low, high, bow, s.data.arts.aim), "art extends range")
	return true


func test_data_contract_rejects_bad_references_and_loadouts() -> bool:
	var bad: Data = Data.new()
	bad.map.grid_rows[0] = "invalid"
	check(not bad.validate().is_empty(), "wrong row width")
	bad = Data.new()
	bad.chapter.units.ally_mage.ranks.light = "E"
	bad.chapter.units.ally_mage.ranks.dark = "D"
	check(not bad.validate().is_empty(), "exclusive light / dark")
	bad = Data.new()
	bad.chapter.units.ally_lance.ranks.lance = "D"
	check(not bad.validate().is_empty(), "javelin requires C")
	bad = Data.new()
	bad.chapter.units.protag_sword.extra_items = ["iron_sword", "iron_sword", "iron_sword", "iron_sword", "iron_sword"]
	check(not bad.validate().is_empty(), "five items max")
	bad = Data.new()
	bad.chapter.units.ally_lance.arts = ["thrust", "thrust", "thrust", "thrust"]
	check(not bad.validate().is_empty(), "three arts max")
	bad = Data.new()
	bad.chapter.units.e_g1_lance.art_uses.clear()
	check(not bad.validate().is_empty(), "finite enemy arts required")
	bad = Data.new()
	bad.map.enemies[-1].telegraphed_ultimate_art.telegraph_turns = 0
	check(not bad.validate().is_empty(), "no unannounced ultimate")
	bad = Data.new()
	bad.map.enemies[-1].shields = 0
	check(not bad.validate().is_empty(), "invalid shield count")
	bad = Data.new()
	bad.map.tile_legend.B.becomes_tile_on_destroy = "?"
	check(not bad.validate().is_empty(), "invalid barricade replacement")
	bad = Data.new()
	bad.chapter.rewards.clear()
	check(not bad.validate().is_empty(), "invalid chest item")
	bad = Data.new()
	bad.map.objectives.victory.target_unit_id = "protag_sword"
	check(not bad.validate().is_empty(), "objective side validation")
	return true


func test_all_origins_match_staff_and_attack_ranges() -> bool:
	var s: State = State.new(Data.new())
	var archer: Unit = s.units.ally_archer
	var priest: Unit = s.units.ally_cleric
	var axe: Unit = s.units.e_a1_axe
	var armor: Unit = s.units.ally_armor_axe
	armor.hp -= 10
	for unit: Unit in [archer, priest]:
		var origins: Dictionary = s.destinations(unit)
		var reach: Dictionary = Actions.range_from(s, unit, origins, 0)
		var mark: Unit = axe if unit == archer else armor
		var legal: bool = false
		for pos: Vector2i in origins:
			var available: bool = s.grid.in_range(pos, mark.pos, unit.weapon())
			var plan: Dictionary = Actions.forecast_from(s, unit, pos, mark.pos, 0)
			eq(not plan.is_empty(), available, "preview and range agree at %s" % pos)
			legal = legal or available
		check(legal and reach.has(mark.pos), "reachable target in aggregate")
	return true
