extends SceneTree
## Plays every key, button, finger and wheel through the real input path and compares the state before and after.
## godot --path godot_project --resolution 1920x1080 --script res://scenes/biome_02_valgant_hd2d_claude/tools/check.gd

var s: Node
var good: int = 0
var bad: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(what: String, yes: bool) -> void:
	good += int(yes)
	bad += int(not yes)
	print("[check] ", "OK  " if yes else "NG  ", what)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)
	await process_frame


func _touch(i: int, p: Vector2, down: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	root.push_input(e, true)


func _slide(i: int, p: Vector2) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = i
	e.position = p
	root.push_input(e, true)


func _mouse(b: MouseButton, p: Vector2, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = b
	e.position = p
	e.pressed = down
	root.push_input(e, true)


func _tap(id: String) -> void:
	var p: Vector2 = (s.panel.rect_of(id) as Rect2).get_center()
	_touch(0, p, true)
	_touch(0, p, false)
	await process_frame


func _run() -> void:
	s = load("res://scenes/biome_02_valgant_hd2d_claude/biome_02_valgant_hd2d_claude.tscn").instantiate()
	var guest: MeshInstance3D = MeshInstance3D.new()          # stands for a Tripo model dropped into a slot
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.2, 0.9, 1.0)
	box.material = StandardMaterial3D.new()
	guest.mesh = box
	guest.position.y = 0.45
	s.get_node("TripoSlots/tripo_slot_ballista_west").add_child(guest)
	root.add_child(s)
	await _wait(1.0)
	_ok("世界の描画サイズ = 窓の実解像度 %s" % s.picture.world.size, s.picture.world.size == root.size)
	_ok("画角 34〜38度", s.eye.camera.fov >= 34.0 and s.eye.camera.fov <= 38.0)
	_ok("スロット10個", s.stage.slots.size() == 10)
	_ok("スロットの子に置いたモデルが仮メッシュと入れ替わり、舞台の光を受ける", not s.stage.slots["tripo_slot_ballista_west"].get_node("placeholder").visible and guest.get_active_material(0) is ShaderMaterial and s.stage.slots["tripo_slot_ballista_east"].get_node("placeholder").visible)
	for k: Array in [[KEY_Z, "wide"], [KEY_C, "close"], [KEY_V, "up"], [KEY_X, "normal"]]:
		await _key(k[0])
		_ok("キー %s" % k[1], absf(s.eye.goal_ppm() - s.VIEWS[k[1]][1]) < 0.5)
	for k: Array in [[KEY_2, "dusk"], [KEY_3, "night"], [KEY_1, "day"]]:
		await _key(k[0])
		_ok("キー %s" % k[1], s.hour_id == k[1])
	await _wait(0.3)
	# figure height is the same number of metres in every view
	var heights: Array = []
	for v: String in ["wide", "normal", "close"]:
		s.view(v, true)
		heights.append(54.0 * s.units[0].TALL)
	_ok("キャラの背丈は全視点で %.2f m" % heights[0], heights[0] >= 0.95 and heights[0] <= 1.05 and heights[0] == heights[1] and heights[1] == heights[2])
	s.view("normal", true)
	# drawbridge
	var ally: Object = s.units[0]
	_ok("橋の上に味方", s.board.plain(ally.tile) == "D")
	await _key(KEY_G)
	await _wait(3.0)
	_ok("橋が上がる・通行不可・味方は手前の岸へ", s.bridge_phase == "up" and not s.board.passable(Vector2i(10, 19)) and ally.tile.y >= 21)
	await _tap("bridge")
	await _wait(2.8)
	_ok("橋が下りる・味方が戻る", s.bridge_phase == "down" and s.board.passable(Vector2i(10, 19)) and ally.tile == ally.home)
	# pour
	var on_runner: Object = s.units[4]
	_ok("湯道の上に敵", s.board.plain(on_runner.tile) == "m")
	await _key(KEY_M)
	_ok("鋳込みの予告", s.pour_phase == "warn")
	await _wait(3.4)
	_ok("流下・湯道は進入不可・敵が退く", s.pour_phase == "flow" and not s.board.passable(Vector2i(12, 13)) and s.board.plain(on_runner.tile) != "m")
	await _key(KEY_M)
	await _wait(9.0)
	_ok("鋳込みが止まり元へ戻る", s.pour_phase == "off" and s.board.passable(Vector2i(12, 13)))
	# tiles, cut, light
	await _tap("tiles")
	await _wait(0.2)                              # the gate answers on the next frame
	_ok("マス表示：青は移動、赤は攻撃", s.tiles_on and s.marks.kind_of(Vector2i(10, 20)) == 1 and 2 in s.marks._kind)
	_ok("マス表示中は門と炉が開く", s.stage.is_open("gate") and s.stage.is_open("furn"))
	await _key(KEY_T)
	await _wait(0.2)
	_ok("マス表示を消すと門が閉じる", not s.tiles_on and not s.stage.is_open("gate"))
	await _key(KEY_H)
	await _wait(0.2)
	_ok("断面：常に開く", s.stage.is_open("gate"))
	await _key(KEY_H)
	await _key(KEY_H)
	await _key(KEY_L)
	_ok("軽量モード", s.low and s.picture.world.msaa_3d == Viewport.MSAA_2X)
	await _key(KEY_L)
	# mouse and fingers
	var mid: Vector2 = s.panel.size * 0.5
	var a0: Vector3 = s.eye.goal_at()
	_mouse(MOUSE_BUTTON_LEFT, mid, true)
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = mid + Vector2(150, 0)
	root.push_input(mm, true)
	_mouse(MOUSE_BUTTON_LEFT, mid + Vector2(150, 0), false)
	_ok("マウスのドラッグで移動", s.eye.goal_at().distance_to(a0) > 0.5)
	var z0: float = s.eye.goal_ppm()
	_mouse(MOUSE_BUTTON_WHEEL_UP, mid, true)
	_ok("ホイールで拡大", s.eye.goal_ppm() > z0)
	a0 = s.eye.goal_at()
	_touch(1, mid, true)
	_slide(1, mid + Vector2(0, 120))
	_touch(1, mid + Vector2(0, 120), false)
	_ok("1本指で移動", s.eye.goal_at().distance_to(a0) > 0.4)
	z0 = s.eye.goal_ppm()
	_touch(1, mid - Vector2(100, 0), true)
	_touch(2, mid + Vector2(100, 0), true)
	_slide(1, mid - Vector2(60, 0))
	_slide(2, mid + Vector2(60, 0))
	_ok("2本指でつまむと縮小", s.eye.goal_ppm() < z0 * 0.8)
	_touch(1, mid, false)
	_touch(2, mid, false)
	_ok("指が残らない", s._fingers.is_empty())
	print("[check] %d OK / %d NG" % [good, bad])
	quit(1 if bad > 0 else 0)
