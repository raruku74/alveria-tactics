extends "res://tests/test_suite.gd"

const Driver := preload("res://tests/prototype_driver.gd")
const Route := preload("res://tests/chapter_route.gd")


func test_two_step_cancel_drag_and_duplicate_events() -> bool:
	var d: Driver = Driver.new()
	await d.tree.process_frame
	var b: Battle = d.screen.game
	var hero: Unit = b.state.units[b.state.hero_id]
	var before: Dictionary = b.state.snapshot()
	d.pick(hero.pos)
	eq(d.screen.selection.unit, hero, "mouse selects")
	d.pick(Vector2i(6, 6))
	eq(d.screen.selection.pending.kind, "attack", "direct enemy tap produces forecast")
	eq(b.state.snapshot(), before, "preview does not commit")
	check(d.button("back"), "cancel")
	check(d.screen.selection.pending.is_empty(), "cancel direct attack")
	d.touch = true
	var dest: Vector2i = Vector2i(7, 8)
	d.pick(dest)
	eq(d.screen.selection.pending.kind, "wait", "touch preview")
	d.touch = false
	d.tap(d.cell(dest), true)
	eq(b.state.snapshot(), before, "emulated mouse cannot double commit")
	d.event_at(d.cell(dest), true)
	d.event_at(d.cell(dest + Vector2i.UP), false)
	eq(b.state.snapshot(), before, "drag off cancels")
	check(d.button("back"), "cancel move")
	eq(b.state.snapshot(), before, "cancel still pure")
	d.pick(dest)
	check(d.button("confirm"), "panel confirmation")
	eq(hero.pos, dest, "committed once")
	eq(b.history.size(), 1, "one command")
	check(d.button("rewind") and d.button("row/0"), "select rewind checkpoint")
	eq(b.rewinds, 3, "selecting history does not spend")
	check(d.button("accept"), "accept rewind")
	eq(b.rewinds, 2, "one charge")
	eq(b.state.snapshot(), before, "restored board")
	d.close()
	return true


func test_danger_inspection_and_unmoved_confirmation() -> bool:
	var d: Driver = Driver.new()
	await d.tree.process_frame
	d.touch = true
	var b: Battle = d.screen.game
	check(d.button("danger"), "touch danger")
	eq(d.screen.selection.danger, b.danger_zone(), "all threats shown")
	d.pick(b.state.units.e_a1_axe.pos)
	eq(d.screen.selection.overlays().squad.size(), 3, "inspect linked squad")
	check(d.button("clear") and d.button("danger"), "close and toggle off")
	check(d.screen.selection.danger.is_empty(), "no leftover danger")
	check(d.button("unit/ally_mage"), "select via roster")
	check(d.button("weapon"), "switch tome")
	eq(d.screen.selection.slot, 1, "wind")
	check(d.button("end"), "request end")
	eq(d.screen.hud.mode, "end", "confirm panel")
	eq(b.state.remaining(), 6, "unmoved count")
	d.pick(Vector2i(7, 7))
	check(d.screen.selection.pending.is_empty(), "modal blocks board")
	check(d.button("back"), "cancel end")
	eq(b.state.phase, "player", "still player")
	check(d.button("end") and d.button("accept"), "confirm end")
	eq(b.state.phase, "enemy", "enemy takeover")
	check(not d.button("end"), "cannot end twice")
	d.close()
	return true


func test_external_board_contract() -> bool:
	var d: Driver = Driver.new(true)
	await d.tree.process_frame
	var selections: Array[Vector2i] = []
	var positions: Array = []
	var overlays: Array = []
	var snapshots: Array = []
	d.screen.tile_selected.connect(func(x: int, y: int) -> void: selections.append(Vector2i(x, y)))
	d.screen.unit_moved.connect(func(id: String, x: int, y: int) -> void: positions.append([id, x, y]))
	d.screen.overlays_changed.connect(func(layers: Dictionary) -> void: overlays.append(layers))
	d.screen.battle_changed.connect(func(state: Dictionary, _events: Array) -> void: snapshots.append(state))
	check(not d.screen.board.visible, "standalone board can be omitted")
	d.screen.pick_tile(-1, 10)
	d.screen.pick_tile(7, 10)
	d.screen.pick_tile(7, 8)
	eq(selections, [Vector2i(7, 10), Vector2i(7, 8)], "valid coordinates only")
	eq(overlays[-1].path.back(), Vector2i(7, 8), "route in board coordinates")
	check(positions.is_empty(), "no move on preview")
	d.screen.pick_tile(7, 8)
	eq(positions, [["protag_sword", 7, 8]], "one commit signal")
	eq(snapshots[-1].units.protag_sword.pos, Vector2i(7, 8), "state signal")
	check(d.button("rewind") and d.button("row/0") and d.button("accept"), "external rewind")
	eq(snapshots[-1].units.protag_sword.pos, Vector2i(7, 10), "redraw after rewind")
	d.close()
	return true


func test_whole_chapter_by_mouse_and_touch() -> bool:
	for touch: bool in [false, true]:
		var d: Driver = Driver.new()
		await d.tree.process_frame
		d.touch = touch
		var b: Battle = d.screen.game
		for turn: Array in Route.TURNS:
			for step: Dictionary in turn:
				var before: Dictionary = b.state.snapshot()
				var ok: bool = d.preview(step)
				check(ok, "input preview %s %s" % [touch, step])
				if not ok:
					d.close()
					return false
				eq(b.state.snapshot(), before, "first tap preview never spends")
				d.pick(step.get("target", step.to))
				check(b.state.units[step.unit].acted, "confirmed " + str(step))
				check(d.screen.selection.unit == null, "input reset")
			if b.state.result == "":
				check(await d.finish_turn(), "enemy phase finishes")
			if b.state.turn == 5 and b.state.result == "":
				eq(d.screen.selection.overlays().warnings.size(), 3, "stance in HUD")
		eq(b.state.result, "victory", "full route using physical event type")
		eq(b.state.turn, 5, "five turns via UI")
		eq(b.state.living("player").size(), 6, "six survivors")
		check(d.button("retry") and d.button("accept"), "one map retry")
		eq(d.screen.game.state.turn, 1, "fresh map")
		eq(d.screen.game.history.size(), 0, "fresh history")
		d.close()
	return true


func test_defeat_rewind_previous_decision_and_replay() -> bool:
	var d: Driver = Driver.new()
	await d.tree.process_frame
	var s: State = d.screen.game.state
	for turn: int in 10:
		if s.result != "":
			break
		check(await d.finish_turn(), "skip player phase")
	eq(s.result, "defeat", "inaction loses the real chapter")
	if s.result != "defeat":
		d.close()
		return false
	var loss: Dictionary = s.snapshot()
	check(d.button("undo_defeat") and d.button("accept"), "immediate rewind")
	check(s.units[s.hero_id].alive() and d.screen.hud.paused, "pause before lethal action")
	eq(d.screen.game.rewinds, 2, "spent one use")
	check(d.button("resume"), "resume replay")
	await d.tree.process_frame
	await d.tree.process_frame
	eq(s.snapshot(), loss, "identical result without a different choice")
	check(d.button("rewind"), "rewind menu")
	var index: int = d.screen.game.history.size() - 1
	while index >= 0 and d.screen.game.history[index].kind != "end":
		index -= 1
	check(index >= 0, "previous player decision exists")
	for i: int in 10:
		if d.screen.hud.buttons.has("row/" + str(index)):
			break
		check(d.button("older"), "page through commands")
	check(d.button("row/" + str(index)) and d.button("accept"), "return to last player decision")
	check(s.phase == "player" and s.result == "" and s.units[s.hero_id].alive(), "player can change tactics")
	eq(d.screen.game.rewinds, 1, "remaining use")
	d.close()
	return true


func test_prototype_auto_suspend_resume_and_retry() -> bool:
	var path: String = OS.get_environment("TEMP").path_join("alveria_ui_%s_%s.bin" % [OS.get_process_id(), Time.get_ticks_usec()])
	var d: Driver = Driver.new(false, path)
	await d.tree.process_frame
	check(d.preview(Route.TURNS[0][0]), "select opening spell")
	check(not FileAccess.file_exists(path), "no write on preview")
	check(d.button("confirm"), "commit opening spell")
	check(FileAccess.file_exists(path), "autosave written")
	var saved: Dictionary = d.screen.game.state.snapshot()
	d.close()
	d = Driver.new(false, path)
	eq(d.screen.game.state.snapshot(), saved, "relaunch after action")
	check(d.button("rewind") and d.button("row/0") and d.button("accept"), "rewind on resume")
	check(d.button("end") and d.button("accept"), "save at phase boundary")
	d.close()
	d = Driver.new(false, path)
	eq(d.screen.game.rewinds, 2, "spent use persists from UI")
	check(d.screen.hud.paused and d.screen.game.state.phase == "enemy", "resume safely before AI")
	check(d.button("guide") and d.button("retry") and d.button("accept"), "retry from guide")
	d.close()
	d = Driver.new(false, path)
	eq(d.screen.game.state.snapshot(), Battle.new().state.snapshot(), "retry replaces slot")
	eq(d.screen.game.rewinds, 3, "new chapter resets budget")
	d.close()
	DirAccess.remove_absolute(path)
	return true


func test_every_tile_round_trips_for_mouse_and_touch() -> bool:
	var d: Driver = Driver.new()
	await d.tree.process_frame
	var cells: Array[Vector2i] = []
	d.screen.tile_selected.connect(func(x: int, y: int) -> void: cells.append(Vector2i(x, y)))
	var original: Dictionary = d.screen.game.state.snapshot()
	for touch: bool in [false, true]:
		d.touch = touch
		for pos: Vector2i in d.screen.game.state.grid.cells:
			var count: int = cells.size()
			d.screen.selection.reset()
			d.pick(pos)
			check(cells.size() == count + 1 and cells[-1] == pos, "one logical pick %s %s" % [touch, pos])
	eq(d.screen.game.state.snapshot(), original, "individual tile inspections cannot mutate the model")
	d.close()
	return true


func test_timeline_and_overlay_after_rewind() -> bool:
	var d: Driver = Driver.new()
	await d.tree.process_frame
	var game: Battle = d.screen.game
	var stage: Dictionary = {}
	for step: Dictionary in Route.TURNS[0]:
		if game.history.size() == 1:
			stage = game.state.snapshot()
		check(d.preview(step), "prepare legal command")
		d.pick(step.get("target", step.to))
	check(await d.finish_turn(), "complete first turn")
	check(d.button("danger") and d.button("rewind") and d.button("older"), "older actions reachable")
	check(d.button("row/1") and d.button("accept"), "select exact player action")
	eq(game.state.snapshot(), stage, "timeline checkpoint")
	eq(game.history.size(), 1, "discard future commands")
	eq(d.screen.selection.danger, game.danger_zone(), "danger recalculated after time reversal")
	eq(game.rewinds, 2, "one use regardless of selected turn")
	d.close()
	return true
