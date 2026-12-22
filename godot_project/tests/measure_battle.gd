extends SceneTree
## Optional local replay timings in microseconds, isolated from the user's slot.

const Battle := preload("res://scripts/core/battle.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const Route := preload("res://tests/chapter_route.gd")

var samples: Dictionary = {}


func _initialize() -> void:
	var path: String = OS.get_environment("TEMP").path_join("alveria_bench_%s_%s.bin" % [OS.get_process_id(), Time.get_ticks_usec()])
	var b: Battle = Battle.new()
	for turn: Array in Route.TURNS:
		for step: Dictionary in turn:
			var start: int = Time.get_ticks_usec()
			b.preview(step.unit, step.to, step.get("target", Grid.NONE), step.get("slot", -1), step.get("art", ""))
			_sample("preview", start)
			start = Time.get_ticks_usec()
			b.act(step.unit, step.to, step.get("target", Grid.NONE), step.get("slot", -1), step.get("art", ""))
			_sample("player", start)
			start = Time.get_ticks_usec()
			b.danger_zone()
			_sample("danger", start)
			start = Time.get_ticks_usec()
			Suspend.save(b, path)
			_sample("save", start)
		if b.state.result == "":
			b.end_turn()
			while b.state.phase == "enemy":
				var start: int = Time.get_ticks_usec()
				b.enemy_step()
				_sample("enemy", start)
	for name: String in samples:
		var values: Array = samples[name]
		values.sort()
		print(name, " median ", values[floori(values.size() * 0.5)], " max ", values.back())
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	print("slot ", file.get_length(), " B at action ", b.history.size())
	file.close()
	DirAccess.remove_absolute(path)
	quit(0 if b.state.result == "victory" else 1)


func _sample(key: String, start: int) -> void:
	if not samples.has(key):
		samples[key] = []
	samples[key].append(Time.get_ticks_usec() - start)
