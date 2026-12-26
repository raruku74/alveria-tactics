extends SceneTree
## Plays the chapter headless with many seeds: how hard is it, how long does it take, who falls?
##   godot --headless --path godot_project --script res://scenes/ch01_playable_hd2d/field/dev/gauge.gd -- --runs=20

const Battle := preload("res://scripts/core/battle.gd")
const Pilot := preload("res://scenes/ch01_playable_hd2d/field/dev/pilot.gd")


func _initialize() -> void:
	var runs: int = 12
	var care: float = 1.0
	var bold: float = 1.0
	var log_it: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--care="):
			care = float(a.get_slice("=", 1))
		elif a.begins_with("--bold="):
			bold = float(a.get_slice("=", 1))
		elif a == "--log":
			log_it = true
	var wins: int = 0
	var began: int = Time.get_ticks_msec()
	for i: int in range(runs):
		var game: Battle = Battle.new("res://scenes/ch01_playable_hd2d/field/data/chapter.json")
		if i > 0:
			game.state.rng.seed = 1000 + i * 77
		var pilot: Pilot = Pilot.new()
		pilot.care = care
		pilot.bold = bold
		if log_it:
			game.changed.connect(_note.bind(game))
		var orders: int = 0
		while game.state.result == "" and game.state.turn < 25:
			if game.state.phase == "player":
				var o: Dictionary = pilot.order(game)
				if o.is_empty() or not game.act(o["unit"], o["to"], o["target"], o["slot"], o["art"]):
					game.end_turn()
				orders += 1
			else:
				game.enemy_step()
		wins += int(game.state.result == "victory")
		var fell: Array = []
		for u: RefCounted in game.state.units.values():
			if u.team == "player" and not u.alive():
				fell.append(u.id)
		print("seed %d: %s, turn %d, orders %d, fallen %s, enemies left %d" % [i, game.state.result, game.state.turn, orders, fell, game.state.remaining()])
		if Time.get_ticks_msec() - began > 55000:
			print("stopped after %d runs" % (i + 1))
			break
	print("wins %d" % wins)
	quit()


func _note(events: Array, game: Battle) -> void:
	for e: Dictionary in events:
		if e["kind"] == "strike":
			print("  t%d %s > %s %s %s %d (hp %d)" % [game.state.turn, e["unit"], e["target"], e["art"], "hit" if e["hit"] else "miss", e["amount"], e["hp"]])
		elif e["kind"] in ["lost", "retreat", "telegraph", "ultimate", "cancel", "chest"]:
			print("  t%d == %s %s" % [game.state.turn, e["kind"], e["unit"]])
