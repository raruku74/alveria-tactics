extends Control
## What lies at everybody's feet: a side-coloured ring, a short life bar with the weapon medal, shields, a broken
## guard. Numbers appear only for whoever is chosen, pointed at or fighting, so a crowd stays readable.

const Ink := preload("res://scenes/ui_showcase_claude/kit/ink.gd")
const Kit := preload("res://scenes/ch01_contest_claude/world/kit.gd")
const Actor := preload("res://scenes/ch01_contest_claude/play/actor.gd")

var scene: Node3D
var forecast: Dictionary = {}          ## unit id -> life after the exchange
var noted: Dictionary = {}             ## unit id -> true: show the number
var threats: Array = []                ## ids of the enemies that can reach `threat_tile`
var threat_tile: Vector2i = Vector2i(-1, -1)
var chosen: String = ""
var veil: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func foot_of(a: Actor) -> Vector2:
	return scene.marks.spot(a.position + a.shift)


func _draw() -> void:
	if scene == null or veil > 0.97:
		return
	var all: Array = scene.actors.values().filter(func(a: Actor) -> bool: return a.visible and a.alive)
	all.sort_custom(func(a: Actor, b: Actor) -> bool: return a.position.z < b.position.z)
	var focus: Dictionary = scene.marks.focus
	var u: float = float(scene.post.pixel_scale()) * size.y / maxf(1.0, float(get_window().size.y))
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
	draw_polyline(line, Color(Ink.NIGHT, 0.62 * alpha), 6.0, true)
	draw_polyline(line, Color(tone, 0.92 * alpha), 2.6, true)
	if a.id == chosen:
		var grow: float = 6.0 + 3.0 * sin(_clock * 4.0)
		var c: Vector2 = foot + Vector2(0.0, -4.0)
		for s: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
			var tip: Vector2 = c + Vector2(s.x * (rx + grow), s.y * (rx * 0.56 + grow + 3.0))
			var side: Vector2 = Vector2(-s.y, s.x) * 9.0
			var p: PackedVector2Array = PackedVector2Array([tip, tip + s * 15.0 + side, tip + s * 15.0 - side])
			draw_colored_polygon(p, Color(Ink.GOLD_HI, alpha))
			Ink.outline(self, p, Color(Ink.NIGHT, alpha), 2.0)


func _life(a: Actor, tile: float, u: float, alpha: float) -> void:
	var foot: Vector2 = foot_of(a)
	var own: bool = a.team == "player"
	var tone: Color = Color("4fb4ff") if own else Color("ff6b52")
	if a.shown_acted:
		tone = Color("8f9ab4")
	var w: float = clampf(tile * 0.50, 36.0, 112.0) * (1.35 if a.is_boss else 1.0)
	var h: float = 9.0
	var medal: float = 18.0 if tile > 96.0 else 0.0
	var at: Vector2 = foot + Vector2(-w * 0.5 + medal * 0.6, tile * 0.26)
	var after: float = float(forecast.get(a.id, -1))
	Ink.bar(self, Rect2(at, Vector2(w, h)), a.shown_hp, float(a.max_hp), after, tone, _clock, alpha)
	if medal > 0.0 and a.family != "":
		Ink.medal(self, at + Vector2(-medal + 1.0, h * 0.5), medal, Ink.family_icon(a.family), Ink.family_tone(a.family), alpha, tone)
	if noted.has(a.id) or after >= 0.0:
		var words: String = str(roundi(a.shown_hp))
		var tint: Color = Ink.PALE
		if after >= 0.0:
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
		var top: Vector2 = foot + Vector2(0.0, -64.0 * u * float(Kit.shared("card_scale")) - 8.0 * absf(sin(_clock * 5.0)))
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
