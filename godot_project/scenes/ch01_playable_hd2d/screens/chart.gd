extends Control
## Screen 4, the opening of a chapter: the old map develops, the title stands on it, then the camera follows the march
## while the situation is told. Everything is driven by data/chapter_screens.json; the official map is only read.

signal go(where: String)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const MAP: Texture2D = preload("res://scenes/ch01_playable_hd2d/art/map.res")
const ANTIQUE: Shader = preload("res://scenes/ch01_playable_hd2d/shaders/antique.gdshader")
const NOISE: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
const TITLE: float = 4.6                 ## seconds the title has to itself
const SPEED: float = 26.0

var plan: Dictionary = {}
var step: int = -1                       ## -1 title, then one per narration, steps.size() = finished
var t: float = 0.0                       ## seconds inside the step
var skip_key: Tap
var again: Tap
var march: Tap
var resume_key: Tap
var can_resume: bool = false             ## a suspended battle waits
var link: RefCounted                     ## the campaign: a new record chooses here how its people grow
var modes: Dictionary = {}               ## "random" / "fixed" -> Tap
var from_camp: bool = false              ## opened from the camp as a map, not as the opening of the chapter
var _map: TextureRect = TextureRect.new()
var _ink: Control = Control.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _eye: Vector2 = Vector2(0.5, 0.5)
var _zoom: float = 1.0
var _paths: Array[PackedVector2Array] = []
var _grow: Array[float] = []
var _clock: float = 0.0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	name = "Chart"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_mat.shader = ANTIQUE
	_mat.set_shader_parameter("noise_tex", NOISE)
	_map.texture = MAP
	_map.material = _mat
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	for c: Control in [_map, _ink]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_ink.name = "Ink"
	_ink.draw.connect(_paint)
	for r: Dictionary in plan["routes"]:
		_paths.append(_smooth(r["path"]))
		_grow.append(0.0)
	skip_key = Tap.make(Tap.Look.PLAIN, "スキップ", "skip", 28)
	skip_key.pressed.connect(finish)
	again = Tap.make(Tap.Look.PLAIN, "もう一度", "restart", 34)
	again.pressed.connect(start)
	march = Tap.make(Tap.Look.GOLD, "物語を進める", "next", 38)
	march.pressed.connect(_onward)
	resume_key = Tap.make(Tap.Look.BLUE, "戦いのつづきへ", "battle", 36)
	resume_key.pressed.connect(func() -> void: go.emit("resume"))
	for b: Tap in [skip_key, again, march, resume_key]:
		add_child(b)
	for m: Array in [["random", "ランダム"], ["fixed", "固定"]]:
		var b: Tap = Tap.make(Tap.Look.TAB, m[1], "", 32)
		b.name = "Growth_" + m[0]
		b.visible = false
		b.pressed.connect(func() -> void: link.set_mode(m[0]))
		add_child(b)
		modes[m[0]] = b
	resized.connect(_seat)
	_seat()


static func _smooth(points: Array) -> PackedVector2Array:
	var p: Array[Vector2] = []
	for a: Array in points:
		p.append(Vector2(a[0], a[1]))
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(p.size() - 1):
		var before: Vector2 = p[maxi(0, i - 1)]
		var after: Vector2 = p[mini(p.size() - 1, i + 2)]
		for k: int in range(16):
			out.append(p[i].cubic_interpolate(p[i + 1], before, after, float(k) / 16.0))
	out.append(p[-1])
	return out


func _seat() -> void:
	var s: Rect2 = Safe.rect(self)
	skip_key.place(Rect2(s.end.x - 144.0 - Safe.GEAR, s.position.y, 136.0, 118.0))
	march.place(Rect2(s.end.x - 400.0, s.end.y - 150.0, 370.0, 124.0))
	again.place(Rect2(s.end.x - 400.0, s.end.y - 284.0, 370.0, 120.0))
	resume_key.place(Rect2(s.end.x - 400.0, s.end.y - 418.0, 370.0, 120.0))
	modes["random"].place(Rect2(s.end.x - 400.0, s.end.y - 470.0, 186.0, 114.0))
	modes["fixed"].place(Rect2(s.end.x - 214.0, s.end.y - 470.0, 184.0, 114.0))
	_fold()


func open() -> void:
	visible = true
	set_process(true)
	start()


func close() -> void:
	visible = false
	set_process(false)


func _onward() -> void:
	go.emit("base" if from_camp else "talk")


func start() -> void:
	march.set_words("拠点へ戻る" if from_camp else "物語を進める")
	march.symbol = "back" if from_camp else "next"
	step = -1
	t = 0.0
	_grow.fill(0.0)
	_eye = Vector2(0.5, 0.5)
	_zoom = 1.06
	_mat.set_shader_parameter("reveal", 0.0)


func finish() -> void:
	step = (plan["steps"] as Array).size()
	t = 99.0
	_fold()
	_grow.fill(1.0)
	_mat.set_shader_parameter("reveal", 1.0)


func done() -> bool:
	return step >= (plan["steps"] as Array).size()


## How people grow is settled when a record begins, and never again.
func choosing() -> bool:
	return done() and not from_camp and not can_resume and link.untouched()


func words() -> String:
	var steps: Array = plan["steps"]
	return steps[clampi(step, 0, steps.size() - 1)]["text"]


func _fold() -> void:
	_lines = Ink.fold(Ink.serif, words(), 42, text_box().size.x)


## A tap completes what is moving, or turns to the next passage.
func advance() -> void:
	if done():
		return
	Sound.se("ui_cursor_move")
	if step == -1:
		if t < TITLE - 0.6:
			t = TITLE - 0.6
		return
	if t < _length() - 0.05:
		t = _length()
		for i: int in range(_paths.size()):
			if int(plan["routes"][i]["leg"]) <= step:
				_grow[i] = 1.0
	else:
		_next()


func _next() -> void:
	step += 1
	t = 0.0
	if done():
		t = 99.0
	_fold()


func _length() -> float:
	return maxf(2.4, float(words().length()) / SPEED + 0.3)


func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ENTER, KEY_SPACE:
			if done():
				_onward()
			else:
				advance()
		KEY_S:
			finish()
		KEY_R:
			start()
		KEY_ESCAPE, KEY_BACKSPACE:
			if from_camp:
				go.emit("base")
			else:
				finish()
		_:
			return false
	return true


func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed and e.index == 0):
		advance()
		accept_event()


func _process(delta: float) -> void:
	_clock += delta
	t += delta
	if step == -1:
		_mat.set_shader_parameter("reveal", minf(1.0, t / 1.7))
		if t >= TITLE:
			_next()
	elif not done() and t > _length() + 2.6:
		_next()
	for i: int in range(_paths.size()):
		if int(plan["routes"][i]["leg"]) <= step:
			_grow[i] = move_toward(_grow[i], 1.0, delta / 2.2)
	var goal: Vector2 = Vector2(0.5, 0.5)
	var zoom: float = 1.06
	if step >= 0:
		goal = Vector2(plan["focus"][0], plan["focus"][1])
		zoom = _near()
	var k: float = 1.0 - exp(-1.5 * delta)
	_eye = _eye.lerp(goal, k)
	_zoom = lerpf(_zoom, zoom, k)
	skip_key.visible = not done()
	again.visible = done()
	march.visible = done()
	resume_key.visible = can_resume and not from_camp
	for m: String in modes:
		modes[m].visible = choosing()
		modes[m].set_lit(link.camp.growth.mode == m)
	var v: Rect2 = view()
	_mat.set_shader_parameter("view", Vector4(v.position.x, v.position.y, v.size.x, v.size.y))
	_mat.set_shader_parameter("screen", size)
	_ink.queue_redraw()


## Wide screens step back, so that as much land shows from north to south as at 16:9.
func _near() -> float:
	return float(plan["zoom"]) * minf(1.0, (16.0 / 9.0) / (size.x / maxf(size.y, 1.0)))


## The part of the map on screen, in 0..1 of the map. It always fills the screen.
func view() -> Rect2:
	var scale_: float = maxf(size.x / float(MAP.get_width()), size.y / float(MAP.get_height())) * _zoom
	var span: Vector2 = size / (MAP.get_size() * scale_)
	var at: Vector2 = _eye - span * 0.5
	at = at.clamp(Vector2.ZERO, Vector2.ONE - span)
	return Rect2(at, span)


func spot(uv: Vector2) -> Vector2:
	var v: Rect2 = view()
	return (uv - v.position) / v.size * size


func text_box() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	return Rect2(s.position.x + 90.0, s.end.y - 196.0, s.size.x - 540.0, 160.0)


# --- Drawing ------------------------------------------------------------------------------------------------

func _paint() -> void:
	var c: Control = _ink
	var on: float = clampf((_zoom - 1.06) / maxf(0.01, _near() - 1.06) * 1.6 - 0.2, 0.0, 1.0)
	for i: int in range(_paths.size()):
		if _grow[i] > 0.0:
			_route(_paths[i], _grow[i], plan["routes"][i]["team"] == "ally", on, not (i == 0 and _grow[i] >= 1.0))
	for i: int in range((plan["places"] as Array).size()):
		_place(plan["places"][i], i, on)
	_frame()
	if step == -1 or (step == 0 and t < 0.5):
		_title()
	if step >= 0:
		_tell(on)
	if choosing():
		_paint_growth()


func _paint_growth() -> void:
	var s: Rect2 = Safe.rect(self)
	var r: Rect2 = Rect2(s.end.x - 414.0, s.end.y - 530.0, 398.0, 226.0)
	Ink.plate(_ink, r, 1.0, 14.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.94)
	Ink.say(_ink, Ink.serif, Rect2(r.position.x + 20.0, r.position.y + 8.0, r.size.x - 40.0, 48.0), "成長方式", 34, Ink.GOLD_HI, 0.5)
	Ink.say(_ink, Ink.bold, Rect2(r.position.x + 14.0, r.end.y - 50.0, r.size.x - 28.0, 42.0), {"random": "成長率の確率で伸びる", "fixed": "成長率どおり着実に伸びる"}[link.camp.growth.mode], 28, Ink.MUTED, 0.5)


func _route(path: PackedVector2Array, k: float, ally: bool, a: float, pointed: bool) -> void:
	var c: Control = _ink
	var p: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in path:
		p.append(spot(v))
	var whole: float = 0.0
	for i: int in range(1, p.size()):
		whole += p[i].distance_to(p[i - 1])
	var end: float = whole * smoothstep(0.0, 1.0, k)
	var tone: Color = Color("1f5fc0") if ally else Color("b3202a")
	var halo: Color = Color("fbeecb")
	var dash: float = 34.0
	var gap: float = 20.0
	for pass_: int in range(2):
		var q: float = -(dash + gap) + fmod(_clock * 26.0, dash + gap)
		while q < end - 24.0:
			var a0: float = maxf(q, 0.0)
			var a1: float = minf(q + dash, end - 24.0)
			if a1 > a0 + 1.0:
				var seg: PackedVector2Array = PackedVector2Array([_along(p, a0), _along(p, (a0 + a1) * 0.5), _along(p, a1)])
				c.draw_polyline(seg, Color(halo if pass_ == 0 else tone, (0.85 if pass_ == 0 else 1.0) * a), 17.0 if pass_ == 0 else 10.0, true)
			q += dash + gap
	var tip: Vector2 = _along(p, end)
	var d: Vector2 = (tip - _along(p, maxf(0.0, end - 26.0))).normalized()
	if d == Vector2.ZERO or not pointed:
		return
	var n: Vector2 = Vector2(-d.y, d.x)
	var head: PackedVector2Array = PackedVector2Array([tip + d * 20.0, tip - d * 26.0 + n * 27.0, tip - d * 12.0, tip - d * 26.0 - n * 27.0])
	Ink.outline(c, head, Color(halo, 0.9 * a), 9.0)
	c.draw_colored_polygon(head, Color(tone, a))


static func _along(p: PackedVector2Array, at: float) -> Vector2:
	var left: float = at
	for i: int in range(1, p.size()):
		var d: float = p[i].distance_to(p[i - 1])
		if left <= d:
			return p[i - 1].lerp(p[i], left / maxf(d, 0.001))
		left -= d
	return p[-1]


func _place(where: Dictionary, i: int, a: float) -> void:
	var c: Control = _ink
	var come: float = 0.0
	if done():
		come = 1.0
	elif step >= 0:
		come = 1.0 if i == 0 else clampf((_grow[i - 1] - 0.82) / 0.18, 0.0, 1.0)
	if come <= 0.0 or a <= 0.0:
		return
	a *= come
	var p: Vector2 = spot(Vector2(where["at"][0], where["at"][1]))
	var goal: bool = where["kind"] == "goal"
	var tone: Color = Color("a3242a") if goal else Color("21508f")
	var r: float = 20.0 if goal else 15.0
	if goal:
		for q: int in range(2):
			var w: float = fmod(_clock * 0.55 + 0.5 * float(q), 1.0)
			c.draw_arc(p, 20.0 + 52.0 * w, 0.0, TAU, 64, Color(tone, (1.0 - w) * 0.8 * a), 4.0, true)
	Ink.gem(c, p, (r + 8.0) * (1.0 + 0.5 * (1.0 - come)), Color(Color("fbeecb"), a), Color("3a2412", a), 2.0)
	Ink.gem(c, p, r * (1.0 + 0.5 * (1.0 - come)), Color(tone, a), Color(Ink.GOLD_HI, a), 2.0)
	var text: String = where["name"]
	var px: int = 40 if goal else 34
	var wide: float = Ink.wide(Ink.serif, text, px) + 48.0
	var box: Rect2 = Rect2(p.x + (r + 26.0 if int(where["side"]) > 0 else -r - 26.0 - wide), p.y - 32.0, wide, 64.0)
	var tag: PackedVector2Array = Ink.cut(box, 12.0)
	Ink.blend(c, tag, Color("f3e3ba", 0.94 * a), Color("d8bf88", 0.94 * a))
	Ink.outline(c, tag, Color("4a2f18", a), 2.5)
	Ink.say(c, Ink.serif, box.grow_individual(-20.0, 0.0, -20.0, 0.0), text, px, Color("2a1a0e", a), 0.5)


## The mount: a dark wooden rim with gold, scrollwork in the corners.
func _frame() -> void:
	var c: Control = _ink
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	c.draw_rect(r.grow(-9.0), Color("1b1210"), false, 20.0)
	c.draw_rect(r.grow(-20.0), Ink.GOLD_LO, false, 6.0)
	c.draw_rect(r.grow(-20.0), Ink.GOLD_HI, false, 2.0)
	c.draw_rect(r.grow(-30.0), Color(Ink.GOLD, 0.55), false, 1.5)
	for i: int in range(4):
		var k: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][i]
		var o: Vector2 = Vector2(30.0 if i in [0, 3] else -30.0, 30.0 if i < 2 else -30.0)
		Ink.scroll(c, k + o + Vector2(2, 3), 150.0, i, Color("150c08", 0.7))
		Ink.scroll(c, k + o, 150.0, i, Ink.GOLD)


func _title() -> void:
	var c: Control = _ink
	var out: float = 1.0 - smoothstep(TITLE - 0.6, TITLE, t) if step == -1 else 0.0
	var a: float = smoothstep(0.9, 1.7, t) * out
	if a <= 0.0:
		return
	var y: float = size.y * 0.5
	Ink.band(c, Rect2(0.0, y - 170.0, size.x, 330.0), [[0.0, Color(Ink.NIGHT, 0.0)], [0.25, Color(Ink.NIGHT, 0.80 * a)], [0.75, Color(Ink.NIGHT, 0.80 * a)], [1.0, Color(Ink.NIGHT, 0.0)]])
	var w: float = 1160.0 * smoothstep(1.0, 2.2, t)
	Ink.rule(c, Vector2(size.x * 0.5 - w * 0.5, y - 160.0), w, Color(Ink.GOLD, a))
	Ink.rule(c, Vector2(size.x * 0.5 - w * 0.5, y + 150.0), w, Color(Ink.GOLD, a))
	Ink.say(c, Ink.serif, Rect2(size.x * 0.5 - 400.0, y - 132.0, 800.0, 60.0), " ".join(str(plan["number"]).split("")), 42, Color(Ink.GOLD_HI, a), 0.5, 8)
	var text: String = plan["title"]
	var px: int = 124
	var gap: float = 14.0 + 5.0 * t
	var x: float = size.x * 0.5 - (float(text.length()) * float(px) + gap * float(text.length() - 1)) * 0.5
	for i: int in range(text.length()):
		var k: float = smoothstep(1.2 + 0.11 * float(i), 1.9 + 0.11 * float(i), t) * out
		Ink.say(c, Ink.serif, Rect2(x + float(i) * (float(px) + gap), y - 64.0 + 14.0 * (1.0 - k), float(px) + 2.0, 170.0), text[i], px, Color(Ink.PALE, k), 0.5, 14)


func _tell(a: float) -> void:
	var c: Control = _ink
	var y: float = size.y - 300.0
	Ink.blend(c, PackedVector2Array([Vector2(24, y), Vector2(size.x - 24.0, y), size - Vector2(24, 24), Vector2(24, size.y - 24.0)]), Color(Ink.NIGHT, 0.0), Color(Ink.NIGHT, 0.95 * a))
	var b: Rect2 = text_box()
	Ink.gem(c, Vector2(b.position.x - 38.0, b.position.y + 34.0), 13.0, Color(Ink.GOLD, a), Color(Ink.GOLD_HI, a), 1.5)
	var n: float = t * SPEED
	for i: int in range(_lines.size()):
		var x: float = b.position.x
		var row: String = _lines[i]
		var part: String = row.substr(0, clampi(floori(n), 0, row.length()))
		Ink.say(c, Ink.serif, Rect2(x, b.position.y + 72.0 * float(i), b.size.x, 68.0), part, 42, Color(Ink.PALE, a), 0.0, 10)
		n -= float(row.length())
		if n <= 0.0:
			break
	if not done():
		var steps: int = (plan["steps"] as Array).size()
		for i: int in range(steps):
			Ink.gem(c, Vector2(size.x - Safe.rect(self).position.x - 210.0 + 44.0 * float(i), b.position.y + 110.0), 10.0, Color(Ink.GOLD_HI if i <= step else Color("2b3558"), a), Color(Ink.GOLD, a), 1.5)
