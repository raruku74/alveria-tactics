extends Control
## Pixel-sharp markers over the board: life under every figure, shields, broken guards, the announced blow, and
## the numbers that burst out of a hit. Drawn on the same grid as the 270-line world.

const Actor := preload("res://scenes/ch01_contest_claude/play/actor.gd")
const Kit := preload("res://scenes/ch01_contest_claude/world/kit.gd")
const PACK: String = "res://scenes/ch01_contest_claude/tex/units.res"
const DIGIT: Vector2 = Vector2(11.0, 16.0)

var stage: Node3D
var actors: Dictionary = {}
var veil: float = 0.0              ## 1 hides the life bars (cut-ins, cinematic views)
var focus: Dictionary = {}         ## unit id -> true: the fighters keep their bars while the others step back
var forecast: Dictionary = {}      ## unit id -> predicted life
var _tex: Dictionary
var _pops: Array[Dictionary] = []
var _unit: float = 4.0
var _feet: Dictionary = {}         ## actor -> its feet in world pixels, this frame
var _open: PackedByteArray = PackedByteArray()      ## columns of the present bar that nobody stands in front of


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex = (load(PACK) as Resource).get_meta("tex")


func spot(world: Vector3) -> Vector2:
	return stage.post.world_viewport_to_screen(stage.eye.camera.unproject_position(world))


## kind: a number string ("12", "+8") or one of critical, break, shield_break, miss.
func pop(actor: Actor, what: String, tone: String, delay: float = 0.0, row: int = 0, big: float = 1.0) -> void:
	_pops.append({"at": actor.position + Vector3(0.0, 1.05 if stage.eye.ppm < 80.0 else 1.24, 0.0), "what": what, "tone": tone, "t": -delay, "row": row, "big": big, "side": 1.0 if actor.facing_left else -1.0})


func clear_pops() -> void:
	_pops.clear()


func _process(delta: float) -> void:
	for p: Dictionary in _pops:
		p["t"] += minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p["t"] < 1.25)
	queue_redraw()


func _draw() -> void:
	var win: Vector2 = Vector2(get_window().size)
	_unit = float(stage.post.pixel_scale()) * size.y / maxf(1.0, win.y)
	if veil < 0.98:
		var order: Array = actors.values().filter(func(a: Actor) -> bool: return a.visible and a.alive)
		order.sort_custom(func(a: Actor, b: Actor) -> bool: return a.position.z < b.position.z)
		_feet.clear()
		for a: Actor in order:
			_feet[a] = stage.eye.camera.unproject_position(a.position + a.shift)
		for a: Actor in order:
			var alpha: float = 1.0 - veil
			if not focus.is_empty() and not focus.has(a.id):
				alpha *= 0.0
			if alpha > 0.02:
				_life(a, alpha)
	for p: Dictionary in _pops:
		if p["t"] >= 0.0:
			_number(p)


func _px(at: Vector2, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(w, h) * _unit), color)


func _life(a: Actor, alpha: float) -> void:
	var u: float = _unit
	var foot: Vector2 = spot(a.position + Vector3(0.0, a.lift * 0.0, 0.0))
	var w: float = 22.0 if not a.is_boss else 34.0
	var o: Vector2 = ((foot + Vector2(-w * 0.5, 4.0) * u) / u).round() * u
	var full: Color = Color(0.36, 0.80, 1.0) if a.team == "player" else Color(1.0, 0.42, 0.30)
	if a.shown_acted:
		full = Color(0.55, 0.62, 0.72)
	if not _look_through(a, o, int(w)):  # somebody stands right in front: wear it above the head instead
		o.y -= roundf(62.0 * _scale()) * u
	_run(o, -1, int(w) + 2, -1.0, 4.0, Color(0.04, 0.05, 0.10, 0.90 * alpha))
	_run(o, 0, int(w), 0.0, 2.0, Color(0.20, 0.20, 0.27, alpha))
	var k: float = clampf(a.shown_hp / float(a.max_hp), 0.0, 1.0)
	var n: float = maxf(1.0 if k > 0.0 else 0.0, roundf(w * k))
	_run(o, 0, int(n), 0.0, 2.0, Color(full, alpha))
	_run(o, 0, int(n), 0.0, 1.0, Color(full.lightened(0.45), alpha))
	if forecast.has(a.id):
		var f: float = roundf(w * clampf(float(forecast[a.id]) / float(a.max_hp), 0.0, 1.0))
		var blink: float = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.009)
		if f < n:
			_run(o, int(f), int(n - f), 0.0, 2.0, Color(1.0, 0.96, 0.70, blink * alpha))
		else:
			_run(o, int(n), int(f - n), 0.0, 2.0, Color(0.62, 1.0, 0.66, blink * alpha))
	if a.max_shields > 0:
		for i: int in range(a.max_shields):
			var c: Vector2 = o + Vector2(w * 0.5 + (float(i) - float(a.max_shields - 1) * 0.5) * 9.0, 9.0) * u
			var on: bool = i < a.shown_shields
			for y: int in range(-4, 4):
				var half: float = 3.0 if y < 0 else 3.0 - float(y) * 0.9
				_px((c + Vector2(-half - 1.0, float(y)) * u).snapped(Vector2(u, u)), half * 2.0 + 2.0, 1.0, Color(0.05, 0.04, 0.08, 0.95 * alpha))
				if y > -4 and y < 3:
					_px((c + Vector2(-half, float(y)) * u).snapped(Vector2(u, u)), half * 2.0, 1.0, Color(Color(1.0, 0.86, 0.46) if y < -1 else Color(0.92, 0.62, 0.24), alpha) if on else Color(0.24, 0.22, 0.30, alpha))
	if a.shown_broken:
		_badge(o + Vector2(w + 3.0, -2.0) * u, "ui_icon_shield", Color(1.0, 0.45, 0.35, alpha))
	if a.shown_charge:
		var beat: float = absf(sin(float(Time.get_ticks_msec()) * 0.006))
		var top: Vector2 = (spot(a.position + Vector3(0.0, 1.0, 0.0)) / u).round() * u - Vector2(0.0, 24.0 + roundf(beat * 3.0)) * u
		_px(top + Vector2(-3, -1) * u, 6.0, 14.0, Color(0.2, 0.0, 0.03, 0.95 * alpha))
		_px(top + Vector2(-2, 0) * u, 4.0, 7.0, Color(1.0, 0.34, 0.20, alpha))
		_px(top + Vector2(-2, 9) * u, 4.0, 3.0, Color(1.0, 0.34, 0.20, alpha))


func _scale() -> float:
	var n: Variant = Kit.shared("card_scale")
	return 1.0 if n == null else float(n)


## A bar lies on the floor: whoever stands in front of it covers it, pixel by pixel. False if too little would be left,
## because life must stay readable.
func _look_through(a: Actor, o: Vector2, w: int) -> bool:
	_open.resize(w + 2)
	_open.fill(1)
	if forecast.has(a.id):
		return true
	var eye: Node3D = stage.eye
	var back: Vector2 = Vector2(sin(deg_to_rad(eye.yaw)), cos(deg_to_rad(eye.yaw)))
	var from: Vector2 = stage.post.screen_to_world_viewport(o + Vector2(-0.5, 1.0) * _unit)
	var times: float = _scale()
	var hidden: int = 0
	for b: Actor in _feet:
		if b == a or Vector2(b.position.x - a.position.x, b.position.z - a.position.z).dot(back) < 0.2:
			continue
		var f: Vector2 = _feet[b]
		if absf(f.x - from.x - float(w) * 0.5) > float(w) * 0.5 + 34.0 * times or from.y > f.y + 2.0 or from.y < f.y - 62.0 * times:
			continue
		for i: int in range(w + 2):
			if _open[i] == 1 and b.covers(from + Vector2(float(i), 0.0), eye.camera, times):
				_open[i] = 0
				hidden += 1
	if hidden <= int(float(w) * 0.6):
		return true
	_open.fill(1)
	return false


## The open stretches of `count` columns from column `first` (-1 = the frame), `h` pixels high.
func _run(o: Vector2, first: int, count: int, row: float, h: float, color: Color) -> void:
	var i: int = first
	while i < first + count:
		var j: int = i
		while j < first + count and _open[j + 1] == 1:
			j += 1
		if j > i:
			_px(o + Vector2(float(i), row) * _unit, float(j - i), h, color)
		i = j + 1


func _badge(at: Vector2, key: String, tint: Color) -> void:
	var t: Texture2D = _tex[key]
	draw_texture_rect(t, Rect2(at, t.get_size() * _unit * 0.5), false, tint)


## Numbers leap up, hang for a moment and fade; every digit arrives a breath after the one before it.
func _number(p: Dictionary) -> void:
	var t: float = p["t"]
	var at: Vector2 = spot(p["at"])
	var fade: float = 1.0 - smoothstep(0.95, 1.22, t)
	var s: float = _unit * float(p["big"])
	at.y -= float(p["row"]) * 19.0 * _unit
	if _tex.has("ui_" + str(p["what"])):
		var w: Texture2D = _tex["ui_" + str(p["what"])]
		var k: float = clampf(t / 0.12, 0.0, 1.0)
		var z: float = s * (1.0 + 0.9 * pow(1.0 - k, 2.0))
		var sz: Vector2 = w.get_size() * z
		draw_texture_rect(w, Rect2(((at - sz * 0.5 - Vector2(0.0, 6.0 * k + 4.0 * maxf(0.0, t - 0.9)) * _unit) / _unit).round() * _unit if k >= 1.0 else at - sz * 0.5, sz), false, Color(1, 1, 1, fade * k))
		return
	var text: String = p["what"]
	var tex: Texture2D = _tex["ui_num_" + str(p["tone"])]
	var step: float = 9.0 * s
	var x: float = at.x - step * float(text.length()) * 0.5 - s
	for i: int in range(text.length()):
		var q: float = t - float(i) * 0.035
		if q <= 0.0:
			continue
		var jump: float = 17.0 * sin(minf(q / 0.24, 1.0) * PI) if q < 0.24 else 4.0 * sin(clampf((q - 0.24) / 0.12, 0.0, 1.0) * PI)
		var pos: Vector2 = Vector2(x + float(i) * step, at.y - (8.0 + jump) * _unit)
		pos = (pos / _unit).round() * _unit
		var idx: int = 10 if text[i] == "+" else int(text[i])
		draw_texture_rect_region(tex, Rect2(pos, DIGIT * s), Rect2(float(idx) * DIGIT.x, 0.0, DIGIT.x, DIGIT.y), Color(1, 1, 1, fade))
