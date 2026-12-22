extends SceneTree
## Optional windowed GL check. Supply an existing output directory after -- .
## The actual user save slot is never opened.

const Driver := preload("res://tests/prototype_driver.gd")
const Route := preload("res://tests/chapter_route.gd")
var output: String
var driver: Driver


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	output = args[0]
	driver = Driver.new()
	driver.touch = "--touch" in args
	await process_frame
	await _shot("chapter")
	driver.pick(driver.screen.game.state.units[driver.screen.game.state.boss_id].pos)
	await _shot("inspection")
	driver.button("clear")
	driver.button("danger")
	await _shot("danger")
	driver.button("danger")
	driver.button("end")
	await _shot("end_turn")
	driver.button("back")
	for turn: Array in Route.TURNS:
		for step: Dictionary in turn:
			if not driver.preview(step):
				printerr("Invalid preview ", step)
				quit(1)
				return
			if driver.screen.game.history.is_empty():
				await _shot("forecast")
			if driver.screen.selection.pending.get("shield_break", false):
				await _shot("shield_break")
			driver.pick(step.get("target", step.to))
		if driver.screen.game.state.result == "":
			if not await driver.finish_turn():
				quit(1)
				return
			if driver.screen.game.state.turn == 2:
				driver.button("rewind")
				await _shot("rewind")
				driver.button("back")
			if not driver.screen.game.state.units[driver.screen.game.state.boss_id].stance.is_empty():
				await _shot("telegraph")
	await _shot("victory")
	var won: bool = driver.screen.game.state.result == "victory"
	driver.close()
	quit(0 if won else 1)


func _shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var file: String = output.path_join("%s_%d.png" % [label, image.get_width()])
	var result: Error = image.save_png(file)
	print("Capture ", file, " ", error_string(result))
	if result != OK:
		quit(1)
