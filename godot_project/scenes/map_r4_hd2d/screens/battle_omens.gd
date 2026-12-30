extends Control
## The words to the marks on the board: the names of the two places, which way the water will change and when, who comes and when.
## Written from the same list as the panes (field/play/omens.gd), so a picture and its word can never disagree.

const Ink := preload("res://scenes/map_r4_hd2d/kit/ink.gd")
const Omens := preload("res://scenes/map_r4_hd2d/field/play/omens.gd")

var scene: Node3D
var veil: float = 0.0
var said: Dictionary = {}              ## what is written now: tile -> words (checks)
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	said = {}
	if scene == null or veil > 0.97 or not (scene.marks.focus as Dictionary).is_empty():
		return
	var a: float = 1.0 - veil
	var ppm: float = scene.stage.eye.ppm
	var tile: float = ppm * size.y / 270.0
	var small: bool = tile < 100.0
	var names: Dictionary = {}
	for p: Dictionary in scene.game.data.map.objectives.victory.points:
		names[p["id"]] = str(p["name"])
	var done: Dictionary = {}
	for m: Dictionary in scene.omens.marks():
		var t: Vector2i = m["tile"]
		var left: int = maxi(0, int(m["due"]) - int(scene.omens.turn))
		var when: String = "あと%dターン" % left if left > 0 else "まもなく"
		if m["kind"] == Omens.WAVE:
			_plate(scene.marks.spot(scene.ground.center(t) + Vector3(0.0, 0.62, 0.0)), "敵 T%d" % int(m["due"]) if small else "増援 " + when, "danger", Color("ff6a72"), Color("4a0818"), a, small)
			said[t] = "増援 " + when
			_foe(t, tile, a)
			continue
		var word: String = "冠水" if m["kind"] == Omens.FLOOD else "排水"
		said[t] = word + " " + when
		var twin: Vector2i = t + Vector2i.LEFT
		if done.has(twin):                                    # two neighbours share one plate
			continue
		done[t] = true
		var at: Vector3 = scene.ground.center(t) + Vector3(0.5, 0.0, 0.0)
		var spot: Vector2 = scene.marks.spot(at + Vector3(0.0, 0.70, 0.0))
		var tone: Color = Color("5cc4ff") if m["kind"] == Omens.FLOOD else Color("ffc266")
		_plate(spot, ("予定 " if m["faint"] else "") + word + (" " + when if not m["faint"] else ""), "up" if m["kind"] == Omens.FLOOD else "down", tone, Color("06274a") if m["kind"] == Omens.FLOOD else Color("4a2a08"), a * (0.92 if m["faint"] else 1.0), small)
	for id: String in scene.omens.bases:
		var t: Vector2i = scene.omens.bases[id]
		var alarm: bool = scene.omens.threatened.has(id) or scene.omens.captured == id
		var up: float = 1.42 if scene.game.state.unit_at(t) != null else 0.75
		var spot: Vector2 = scene.marks.spot(scene.ground.center(t) + Vector3(0.0, up, 0.0))
		spot.y -= 5.0 * absf(sin(_clock * (5.0 if alarm else 2.0)))
		_plate(spot, str(names.get(id, id)), "shield", Color("ff8a6a") if alarm else Ink.GOLD_HI, Color("54100c") if alarm else Color("2c2208"), a, small, true)
		said[t] = str(names.get(id, id))


## A crossed blade over the tile where somebody will step in, readable from straight above.
func _foe(t: Vector2i, tile: float, a: float) -> void:
	var c: Vector2 = scene.marks.spot(scene.ground.center(t))
	var r: float = clampf(tile * 0.20, 13.0, 40.0)
	Ink.icon(self, "battle", Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color(1.0, 0.80, 0.76, a))


func _plate(tip: Vector2, words: String, sign_: String, tone: Color, dark: Color, a: float, small: bool, pin: bool = false) -> void:
	var px: int = 28
	var h: float = 40.0 if small else 46.0
	var w: float = Ink.wide(Ink.bold, words, px) + h + 26.0
	var r: Rect2 = Rect2(tip.x - w * 0.5, tip.y - h - 12.0, w, h)
	if not Rect2(Vector2.ZERO, size).grow(80.0).intersects(r):
		return
	var p: PackedVector2Array = Ink.cut(r, 9.0)
	draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 9.0, r.end.y - 1.0), Vector2(tip.x + 9.0, r.end.y - 1.0), Vector2(tip.x, r.end.y + 12.0)]), Color(tone, a))
	Ink.blend(self, p, Color(dark.lightened(0.10), 0.94 * a), Color(dark.darkened(0.35), 0.94 * a))
	Ink.outline(self, p, Color(tone, a), 3.0 if pin else 2.0)
	var c: Vector2 = Vector2(r.position.x + h * 0.5 + 5.0, r.get_center().y)
	if sign_ in ["up", "down"]:
		_drop(c, h * 0.40, sign_ == "up", Color(tone, a))
	else:
		Ink.icon(self, sign_, Rect2(c - Vector2(h, h) * 0.40, Vector2(h, h) * 0.80), Color(tone, a))
	Ink.say(self, Ink.bold, Rect2(r.position.x + h + 8.0, r.position.y, w - h - 14.0, h), words, px, Color(Ink.PALE, a), 0.0, 4)


## An arrow over a wave line: up = the water rises, down = it sinks.
func _drop(c: Vector2, r: float, rises: bool, tone: Color) -> void:
	_drop_on(self, c, r, rises, tone)


func _drop_on(on: CanvasItem, c: Vector2, r: float, rises: bool, tone: Color) -> void:
	var s: float = -1.0 if rises else 1.0
	var run: float = 2.5 * sin(_clock * 4.0) * s
	on.draw_line(c + Vector2(0.0, -s * r * 0.75 + run - r * 0.15), c + Vector2(0.0, s * r * 0.15 + run - r * 0.15), tone, 5.0, true)
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, s * r * 0.05 + run - r * 0.15), c + Vector2(r * 0.62, s * r * 0.05 + run - r * 0.15), c + Vector2(0.0, s * r * 0.80 + run - r * 0.15)]), tone)
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var x: float = lerpf(-r, r, float(i) / 12.0)
		line.append(c + Vector2(x, r * 0.92 + sin(x * 0.5) * 1.8))
	on.draw_polyline(line, tone, 2.5, true)
