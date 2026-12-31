extends Control
## What lies at everybody's feet: a side-coloured ring, a short life bar with the weapon medal, shields, a broken
## guard. Numbers appear only for whoever is chosen, pointed at or fighting, so a crowd stays readable.

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Actor := preload("res://scenes/map_v8_hd2d/field/play/actor.gd")
const Wagon := preload("res://scenes/map_v8_hd2d/field/play/wagon.gd")

const PULSE: float = 1.0 / 30.0

var scene: Node3D
var forecast: Dictionary = {}          ## unit id -> life after the exchange
var noted: Dictionary = {}             ## unit id -> true: show the number
var threats: Array = []                ## ids of the enemies that can reach `threat_tile`
var threat_tile: Vector2i = Vector2i(-1, -1)
var chosen: String = ""
var veil: float = 0.0
var _clock: float = 0.0
var _drawn: float = -1.0               ## when the last drawing was made, and of what
var _seen: Array = []
var _from: Transform3D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	if scene == null or scene.director.busy() or scene.stage.eye.camera.global_transform != _from:      # all in motion: no need to ask
		if scene != null:
			_from = scene.stage.eye.camera.global_transform
		_seen = []
		queue_redraw()
		return
	var now: Array = _state()
	if now != _seen or _clock - _drawn >= PULSE:
		_seen = now
		_drawn = _clock
		queue_redraw()


## Everything the drawing depends on except the clock. While it stays the same only small pulses move, and they need no more than 30 pictures
## a second.
func _state() -> Array:
	if scene == null or veil > 0.97:
		return [veil]
	var eye: Node3D = scene.stage.eye
	var out: Array = [size, veil, chosen, threat_tile, threats.duplicate(), noted.duplicate(), forecast.duplicate(), scene.marks.focus.duplicate(), eye.camera.h_offset, eye.camera.v_offset, eye.ppm, eye.frame_offset, eye.shake, scene.game.state.phase]
	for a: Actor in scene.actors.values():
		if a.visible and a.alive:
			out.append_array([a.position, a.shift, a.shown_hp, a.shown_shields, a.masked, int(a.shown_acted) + int(a.shown_broken) * 2 + int(a.shown_charge) * 4, a.family])
			if a is Wagon:
				var w: Wagon = a
				out.append_array([w.heading, w.waiting, (scene.signs.plans.get(w.id, {}) as Dictionary).get("path", [])])
	return out


func foot_of(a: Actor) -> Vector2:
	return scene.marks.spot(a.position + a.shift)


func _draw() -> void:
	if scene == null or veil > 0.97:
		return
	var all: Array = scene.actors.values().filter(func(a: Actor) -> bool: return a.visible and a.alive)
	all.sort_custom(func(a: Actor, b: Actor) -> bool: return a.position.z < b.position.z)
	var focus: Dictionary = scene.marks.focus
	var u: float = size.y / 270.0
	var tile: float = scene.stage.eye.ppm * u
	for a: Actor in all:
		if focus.is_empty() or focus.has(a.id):
			_ring(a, tile, 1.0 - veil)
	if not threats.is_empty():
		_arcs(tile, 1.0 - veil)
	for a: Actor in all:
		if focus.is_empty() or focus.has(a.id):
			_life(a, tile, u, 1.0 - veil)


func _ring(a: Actor, tile: float, alpha: float) -> void:
	if a is Wagon:
		_hoop(a, tile, alpha)
		return
	var foot: Vector2 = foot_of(a)
	var own: bool = a.team == "player"
	var tone: Color = Ink.ALLY if own else Ink.FOE
	if a.shown_acted:
		tone = Color("8f9ab4")
	var rx: float = tile * (0.40 if not a.is_boss else 0.52)
	var from: float = -0.12
	var to: float = PI + 0.12
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in range(25):
		var t: float = lerpf(from, to, float(i) / 24.0)
		line.append(foot + Vector2(cos(t) * rx, sin(t) * rx * 0.56))
	var m: float = a.masked                                 # behind a house: a heavier line on a dark bed
	draw_polyline(line, Color(Ink.NIGHT, lerpf(0.62, 0.94, m) * alpha), lerpf(6.0, 11.0, m), true)
	draw_polyline(line, Color(tone.lightened(0.18 * m), lerpf(0.92, 1.0, m) * alpha), lerpf(2.6, 4.6, m), true)
	if a.id == chosen:
		var grow: float = 6.0 + 3.0 * sin(_clock * 4.0)
		var c: Vector2 = foot + Vector2(0.0, -4.0)
		for s: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
			var tip: Vector2 = c + Vector2(s.x * (rx + grow), s.y * (rx * 0.56 + grow + 3.0))
			var side: Vector2 = Vector2(-s.y, s.x) * 9.0
			var p: PackedVector2Array = PackedVector2Array([tip, tip + s * 15.0 + side, tip + s * 15.0 - side])
			draw_colored_polygon(p, Color(Ink.GOLD_HI, alpha))
			Ink.outline(self, p, Color(Ink.NIGHT, alpha), 2.0)


## A wagon stands in a whole ring. Its lit part is the life that is left; a wagon on its way has small arrows running round it in the
## direction it will drive, a waiting one is still and carries two bars.
func _hoop(w: Wagon, tile: float, alpha: float) -> void:
	var foot: Vector2 = foot_of(w)
	var rx: float = tile * 0.56
	var ry: float = rx * sin(deg_to_rad(scene.stage.eye.pitch))
	var life: float = clampf(w.shown_hp / float(maxi(1, w.max_hp)), 0.0, 1.0)
	var tone: Color = w.band if life > 0.34 else Ink.FOE
	var whole: PackedVector2Array = PackedVector2Array()
	var lit: PackedVector2Array = PackedVector2Array()
	for i: int in range(49):
		var t: float = PI * 0.5 + TAU * float(i) / 48.0
		var p: Vector2 = foot + Vector2(cos(t) * rx, sin(t) * ry)
		whole.append(p)
		if float(i) / 48.0 <= life:
			lit.append(p)
	draw_polyline(whole, Color(Ink.NIGHT, lerpf(0.66, 0.94, w.masked) * alpha), lerpf(9.0, 14.0, w.masked), true)
	draw_polyline(whole, Color(tone.darkened(0.55), 0.80 * alpha), 4.0, true)
	if lit.size() > 1:
		draw_polyline(lit, Color(tone.darkened(0.25) if w.waiting else tone, lerpf(0.96, 1.0, w.masked) * alpha), lerpf(4.5, 6.5, w.masked), true)
	var plan: Dictionary = scene.signs.plans.get(w.id, {})
	var barred: bool = not plan.is_empty() and not w.waiting and (plan["path"] as Array).size() < 2 and scene.game.state.phase == "player"
	var c: Vector2 = foot + Vector2(0.0, ry)
	var r: float = clampf(tile * 0.15, 12.0, 24.0)
	draw_circle(c, r + 3.0, Color(Ink.NIGHT, 0.92 * alpha), true, -1.0, true)
	draw_arc(c, r + 1.0, 0.0, TAU, 32, Color(tone, alpha), 2.5, true)
	if w.waiting or barred:
		var k: Color = Color(Ink.WARN if w.waiting else Ink.FOE, alpha)
		for s: float in [-1.0, 1.0]:
			if w.waiting:
				draw_rect(Rect2(c.x + s * r * 0.30 - r * 0.16, c.y - r * 0.52, r * 0.32, r * 1.04), k)
			else:
				draw_line(c + Vector2(-r, -r * s) * 0.46, c + Vector2(r, r * s) * 0.46, k, r * 0.28, true)
	else:
		var ahead: Vector2 = scene.marks.spot(w.position + Vector3(cos(w.heading), 0.0, -sin(w.heading))) - scene.marks.spot(w.position)
		ahead = ahead.normalized() if ahead.length() > 1.0 else Vector2.RIGHT
		var side: Vector2 = Vector2(-ahead.y, ahead.x)
		var run: float = 2.0 * sin(_clock * 5.0)
		draw_colored_polygon(PackedVector2Array([c + ahead * (r * 0.72 + run), c - ahead * (r * 0.42 - run) + side * r * 0.56, c - ahead * (r * 0.42 - run) - side * r * 0.56]), Color(Ink.GOOD, alpha))
	if w.id == chosen:
		draw_arc(c, r + 7.0 + 1.5 * sin(_clock * 4.0), 0.0, TAU, 32, Color(Ink.GOLD_HI, alpha), 2.5, true)


func _life(a: Actor, tile: float, u: float, alpha: float) -> void:
	var foot: Vector2 = foot_of(a)
	var own: bool = a.team == "player"
	var tone: Color = Color("4fb4ff") if own else Color("ff6b52")
	if a.shown_acted:
		tone = Color("8f9ab4")
	if a is Wagon:
		tone = (a as Wagon).band
	var w: float = clampf(tile * 0.50, 36.0, 112.0) * (1.35 if a.is_boss else 1.0)
	var h: float = 9.0
	var medal: float = 18.0 if tile > 96.0 else 0.0
	var at: Vector2 = foot + Vector2(-w * 0.5 + medal * 0.6, tile * 0.26)
	if a is Wagon:                                          # below the badge of its ring
		at = foot + Vector2(-w * 0.5, tile * 0.56 * sin(deg_to_rad(scene.stage.eye.pitch)) + clampf(tile * 0.15, 12.0, 24.0) + 8.0)
	var after: float = float(forecast.get(a.id, -1))
	if a.masked > 0.0:
		draw_rect(Rect2(at, Vector2(w, h)).grow(5.0), Color(Ink.NIGHT, 0.94 * a.masked * alpha))
	Ink.bar(self, Rect2(at, Vector2(w, h)), a.shown_hp, float(a.max_hp), after, tone, _clock, alpha)
	if medal > 0.0 and a.family != "":
		Ink.medal(self, at + Vector2(-medal + 1.0, h * 0.5), medal, Ink.family_icon(a.family), Ink.family_tone(a.family), alpha, tone)
	if noted.has(a.id) or after >= 0.0:
		var words: String = str(roundi(a.shown_hp))
		var tint: Color = Ink.PALE
		if after >= 0.0 and int(after) != roundi(a.shown_hp):
			words = "%d→%d" % [roundi(a.shown_hp), int(after)]
			tint = Ink.WARN if after < a.shown_hp else Ink.GOOD
		Ink.say(self, Ink.bold, Rect2(at.x + w * 0.5 - 90.0, at.y + 12.0, 180.0, 34.0), words, 30, Color(tint, alpha), 0.5, 8)
	if a.max_shields > 0:
		var y: float = at.y + (50.0 if noted.has(a.id) or after >= 0.0 else 16.0)
		for i: int in range(a.max_shields):
			var r: Rect2 = Rect2(at.x + w * 0.5 + (float(i) - float(a.max_shields) * 0.5) * 34.0, y, 32.0, 32.0)
			Ink.icon(self, "shield", r.grow(3.0), Color(Ink.NIGHT, alpha))
			Ink.icon(self, "shield" if i < a.shown_shields else "broken", r, Color(Ink.WARN if i < a.shown_shields else Color("7b8199"), alpha))
	if a.shown_broken or (a.max_shields > 0 and a.shown_shields == 0):
		Ink.medal(self, at + Vector2(w + 16.0, h * 0.5), 18.0, "broken", Color("ff9b80"), alpha, Ink.FOE)
	if a.shown_charge:
		var top: Vector2 = foot + Vector2(0.0, -tile * 1.08 - 8.0 * absf(sin(_clock * 5.0)))
		Ink.medal(self, top, 26.0, "danger", Color("ff8a5c"), alpha, Ink.WARN)


## Curved lines from every enemy that could strike the chosen square next.
func _arcs(tile: float, alpha: float) -> void:
	var to: Vector2 = scene.marks.spot(scene.ground.stand(threat_tile))
	for id: String in threats:
		var a: Actor = scene.actors[id]
		var from: Vector2 = foot_of(a)
		var mid: Vector2 = (from + to) * 0.5 - Vector2(0.0, clampf(from.distance_to(to) * 0.30, tile * 0.3, tile * 1.6))
		var line: PackedVector2Array = PackedVector2Array()
		for i: int in range(29):
			var t: float = float(i) / 28.0
			line.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
		draw_polyline(line, Color(0.25, 0.02, 0.10, 0.55 * alpha), 7.0, true)
		draw_polyline(line, Color(1.0, 0.45, 0.66, 0.92 * alpha), 3.0, true)
		var run: float = fmod(_clock * 0.8 + float(hash(id) % 100) * 0.01, 1.0)
		draw_circle(from.lerp(mid, run).lerp(mid.lerp(to, run), run), 6.0, Color(1.0, 0.86, 0.90, alpha), true, -1.0, true)
