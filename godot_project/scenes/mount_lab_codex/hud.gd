extends Control
## Hit testing and painting use the same native-pixel rectangles.
signal command(key: Key)
const Strike := preload("mount_strike.gd")
const Actor := preload("mount_actor.gd")
const MINCHO := preload("res://assets/fonts/shipporimincho/ShipporiMincho-Bold.ttf")
const GOTHIC := preload("res://assets/fonts/bizudpgothic/BIZUDPGothic-Bold.ttf")
const GOLD := Color("efd399")
const WHITE := Color("fff7df")
const INK := Color("0c1628")
const AQUA := Color("94e7ec")
const KEYS := [KEY_SPACE, KEY_M, KEY_H, KEY_R, KEY_S, KEY_W, KEY_L, KEY_D]
const CAPS := ["SPACE", "M", "H", "R", "S", "W", "L", "D"]
var rects: Dictionary[int, Rect2] = {}
var portraits: Array[Texture2D] = []
var showpiece: Strike
var dp := 1.0
var k := 1.0
var hover := 0
var _state := ""
var _inset := Vector2.ZERO


func build(demo: Strike, mobile: bool) -> void:
	showpiece = demo
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("mobile"):
		dp = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
		var safe := DisplayServer.get_display_safe_area()
		_inset = Vector2(safe.position).max(Vector2(DisplayServer.screen_get_size() - safe.end))
	elif mobile:
		dp = 2.4
	var meta := Actor.read_meta()
	for id: String in Actor.IDS:
		var motions: Dictionary = meta.mounts[id].motions
		var strip: Dictionary = motions.get(Actor.FLIGHT, motions.idle)
		portraits.append(Actor.sheet(Actor.MOUNTS + strip.file))
	resized.connect(layout)
	layout()


func layout() -> void:
	k = minf(size.x / 1920.0, size.y / 1000.0)
	var pad := _inset.x + 28 * k
	var top := _inset.y + 21 * k
	var gap := 9 * k
	var h := ceilf(maxf(105 * k, 48 * dp))
	var w := maxf(143 * k, h)
	for i: int in 6:
		rects[KEY_1+i] = Rect2(size.x-pad-w-(w+gap)*(5-i), top, w, h)
	rects[KEY_C] = Rect2(pad, top, minf(660*k, rects[KEY_1].position.x-pad-gap), h)
	var cell := (size.x - 2 * pad - 7 * gap) / 8.55
	var x := pad
	for i: int in KEYS.size():
		var width := cell * (1.55 if i == 0 else 1.0)
		rects[KEYS[i]] = Rect2(x, size.y-top-h, width, h)
		x += width + gap
	queue_redraw()


func at(point: Vector2) -> int:
	for key: int in rects:
		if rects[key].has_point(point):
			return key
	return 0


func _input(event: InputEvent) -> void:
	if not visible or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var key := 0
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		key = at(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		key = at(event.position)
	elif event is InputEventMouseMotion:
		var next := at(event.position)
		if next != hover:
			hover = next
			queue_redraw()
	if rects.has(key):
		command.emit(key)
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var label := showpiece.phase
	if label != _state:
		_state = label
		queue_redraw()


func _label(s: String, box: Rect2, font: Font, points: float, color: Color) -> void:
	var pixels := roundi(k * points)
	var pos := box.position + Vector2(0, (box.size.y + font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5)
	draw_string(font, pos.round(), s, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, pixels, color)


func _plate(key: int, on: bool, primary: bool = false) -> Rect2:
	var box := rects[key]
	var color := Color("27506a") if on else Color("101e31ed")
	var line := GOLD if on else Color("ac9568")
	if primary:
		color = Color("883336")
		line = GOLD
	if hover == key:
		color = color.lightened(0.11)
	draw_rect(box.grow(2*k), Color("0d1121bd"))
	draw_rect(box, color)
	draw_rect(box, line, false, maxf(1.2*k, 1.0))
	draw_rect(box.grow(-5*k), Color(line, 0.27), false, k)
	if on or primary:
		draw_line(box.position, box.position+Vector2(box.size.x,0), GOLD, 3.0*k)
	return box


func _draw() -> void:
	if not showpiece or rects.is_empty():
		return
	var demo := showpiece
	var actor := demo.unit
	var card := _plate(KEY_C, false)
	var title := Actor.LABELS[actor.index] as String
	var rider := "%s  /  %s" % [Actor.NAMES[actor.hero], {"bern":"斧", "celia":"槍", "elias":"剣"}[actor.hero]]
	var width := card.size.x
	var height := card.size.y
	var badge := Rect2(card.position, Vector2(width*0.20, height))
	_label("%02d" % (actor.index+1), badge, MINCHO, 49, GOLD)
	draw_line(badge.end - Vector2(0,height*0.78), badge.end-Vector2(0,height*0.22), Color(GOLD,0.62), k)
	var row := Rect2(card.position + Vector2(width*0.20, height*0.045), Vector2(width*0.54,height*0.53))
	_label(title, row, MINCHO, 36, WHITE)
	row.position.y += height*0.45
	row.size.y = height*0.40
	_label(rider + ("   [C] 交代" if actor.index == 0 else ""), row, GOTHIC, 21, GOLD)
	_label(demo.phase, Rect2(card.position+Vector2(width*0.71,0), Vector2(width*0.28,height)), MINCHO, 26, AQUA)
	for i: int in 6:
		var box := _plate(KEY_1+i, actor.index == i)
		var side := minf(box.size.y * 0.83, box.size.x - 49*k)
		var icon := Rect2(box.end.x-side-8*k, box.position.y+0.085*box.size.y, side, side)
		var crop := Rect2(68, 0, 57, 57)
		if portraits[i].get_height() == 112:
			crop = Rect2(144 + (70 if i == 2 else 58), 28 if i == 5 else 10, 64, 64)
		draw_texture_rect_region(portraits[i], icon, crop)
		_label(str(i+1), Rect2(box.position, Vector2(50*k,box.size.y)), GOTHIC, 26, GOLD)
	var labels := ["攻撃", "移動", ["平地", "高地 +1", "低地 −1"][demo.elevation],
		"左向き" if demo.left else "右向き", "0.35 倍" if demo.slow else "等速",
		("急角度" if demo.steep else "通常角度") if actor.flies else "地上",
		"軽量" if demo.low else "標準", "夕暮れ" if demo.stage.dusk else "昼"]
	var toggles := [demo.mode == Strike.Mode.STRIKE, demo.mode == Strike.Mode.MOVE,
		demo.elevation != 0, demo.left, demo.slow, demo.steep and actor.flies, demo.low, not demo.stage.dusk]
	for i: int in KEYS.size():
		var box := _plate(KEYS[i], toggles[i], i == 0)
		var baseline := Rect2(box.position + Vector2(0, box.size.y*0.06), Vector2(box.size.x,box.size.y*0.38))
		_label(CAPS[i], baseline, GOTHIC, 20, GOLD)
		baseline.position.y += box.size.y * 0.29
		baseline.size.y = box.size.y*0.56
		_label(labels[i], baseline, MINCHO, 36 if i < 2 else 29, WHITE if i != 5 or actor.flies else Color("a6adba"))
