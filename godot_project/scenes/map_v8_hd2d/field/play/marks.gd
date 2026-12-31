extends Control
## The numbers and words that burst out of a hit, in the official lettering at the resolution of the screen, and the
## one place that knows where a point of the world lies on the canvas.

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Actor := preload("res://scenes/map_v8_hd2d/field/play/actor.gd")
const WORDS: Dictionary = {"critical": "CRITICAL", "break": "BREAK", "shield_break": "SHIELD BREAK", "miss": "MISS"}
const TONES: Dictionary = {        ## light top, deep bottom
	"white": [Color("ffffff"), Color("c9dcf5")], "gold": [Color("fff6c8"), Color("ffb52e")], "red": [Color("ffd9c4"), Color("ff5a3c")],
	"green": [Color("ecffe2"), Color("63dd84")], "blue": [Color("f0f8ff"), Color("86b9f2")],
	"venom": [Color("e9ffc0"), Color("a04be0")], "seal": [Color("f3e6ff"), Color("8f7bff")],
}

var stage: Node3D
var actors: Dictionary = {}
var veil: float = 0.0              ## 1 hides the life bars (cut-ins, cinematic views); drawn by screens/battle_feet.gd
var focus: Dictionary = {}         ## unit id -> true: the fighters keep their bars while the others step back
var forecast: Dictionary = {}      ## unit id -> predicted life
var _pops: Array[Dictionary] = []


func _ready() -> void:
	Ink.open()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func spot(world: Vector3) -> Vector2:
	return stage.post.world_viewport_to_screen(stage.eye.camera.unproject_position(world))


## kind: a number string ("12", "+8") or one of critical, break, shield_break, miss.
func pop(actor: Actor, what: String, tone: String, delay: float = 0.0, row: int = 0, big: float = 1.0) -> void:
	_pops.append({"at": actor.position + Vector3(0.0, 1.05 if stage.eye.ppm < 80.0 else 1.24, 0.0), "what": what, "tone": tone, "t": -delay, "row": row, "big": big})


func clear_pops() -> void:
	_pops.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _pops.is_empty():
		return
	for p: Dictionary in _pops:
		p["t"] += minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p["t"] < 1.25)
	queue_redraw()


func _draw() -> void:
	for p: Dictionary in _pops:
		if p["t"] >= 0.0:
			_number(p)


## Numbers leap up, hang for a moment and fade; every digit arrives a breath after the one before it.
func _number(p: Dictionary) -> void:
	var t: float = p["t"]
	var at: Vector2 = spot(p["at"])
	var fade: float = 1.0 - smoothstep(0.95, 1.22, t)
	at.y -= float(p["row"]) * 78.0
	var what: String = p["what"]
	var tone: Array = TONES.get(p["tone"], TONES["white"])
	if WORDS.has(what):
		var k: float = clampf(t / 0.12, 0.0, 1.0)
		var px: float = 58.0 if what != "miss" else 50.0
		var z: float = 1.0 + 0.9 * pow(1.0 - k, 2.0)
		var w: float = Ink.wide(Ink.roman, WORDS[what], int(px))
		at.x = clampf(at.x, w * 0.5 + 24.0, size.x - w * 0.5 - 24.0)
		draw_set_transform(at - Vector2(0.0, 24.0 * k + 16.0 * maxf(0.0, t - 0.9)), 0.0, Vector2(z, z))
		_letters(WORDS[what], Vector2(-w * 0.5, px * 0.36), int(px), tone, fade * k)
		draw_set_transform(Vector2.ZERO)
		return
	var px: int = int(74.0 * float(p["big"]))
	var x: float = at.x - Ink.wide(Ink.roman, what, px) * 0.5
	for i: int in range(what.length()):
		var q: float = t - float(i) * 0.035
		if q > 0.0:
			var jump: float = 68.0 * sin(minf(q / 0.24, 1.0) * PI) if q < 0.24 else 16.0 * sin(clampf((q - 0.24) / 0.12, 0.0, 1.0) * PI)
			_letters(what[i], Vector2(x, at.y - jump + 24.0), px, tone, fade)
		x += Ink.wide(Ink.roman, what[i], px)


func _letters(text: String, at: Vector2, px: int, tone: Array, a: float) -> void:
	draw_string_outline(Ink.roman, at + Vector2(0.0, float(px) * 0.05), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(px * 0.24), Color(0.02, 0.02, 0.06, 0.92 * a))
	draw_string_outline(Ink.roman, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(px * 0.10), Color((tone[1] as Color).darkened(0.45), a))
	draw_string(Ink.roman, at + Vector2(0.0, float(px) * 0.025), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tone[1], a))
	draw_string(Ink.roman, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tone[0], a))
