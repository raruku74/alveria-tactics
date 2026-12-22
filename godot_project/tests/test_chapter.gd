extends "res://tests/test_suite.gd"

const Route := preload("res://tests/chapter_route.gd")


func test_unmodified_chapter_to_victory_twice() -> bool:
	var previous: Array = []
	for run: int in 2:
		var battle: Battle = Battle.new()
		var s: State = battle.state
		var log: Array = []
		var observed: Dictionary = {}
		for turn: Array in Route.TURNS:
			eq(s.phase, "player", "player phase")
			for step: Dictionary in turn:
				var target: Vector2i = step.get("target", Grid.NONE)
				var slot: int = step.get("slot", -1)
				var art: String = step.get("art", "")
				var plan: Dictionary = battle.preview(step.unit, step.to, target, slot, art)
				check(not plan.is_empty(), "preview turn %s %s" % [s.turn, step])
				check(battle.act(step.unit, step.to, target, slot, art), "commit " + str(step))
				log.append_array(s.events)
			if s.result == "":
				log.append_array(enemy_phase(battle))
		for event: Dictionary in log:
			observed[event.kind] = true
			if event.get("break", "") != "":
				observed[event["break"]] = true
		for feature: String in ["attack", "heal", "chest", "barricade", "break", "shield", "telegraph", "shield_break", "cancel"]:
			check(observed.has("strike" if feature == "attack" else feature), feature + " seen in chapter")
		eq(s.result, "victory", "chapter cleared")
		eq(s.turn, 5, "turn five")
		eq(s.living("player").size(), 6, "whole squad survived")
		eq(battle.rewinds, 3, "no retries or rewinds")
		eq(s.units[s.hero_id].inventory[1].id, "armorslayer", "east chest")
		eq(s.grid.tile(Vector2i(9, 5)).terrain, "courtyard", "barricade destroyed")
		check(not s.units[s.boss_id].alive(), "boss defeated")
		check(not battle.end_turn() and not battle.enemy_step(), "terminal phase locked")
		check(not battle.act("ally_archer", s.units.ally_archer.pos), "no post-victory action")
		if run == 1:
			eq(log, previous, "entire deterministic battle log")
		previous = log
	return true
