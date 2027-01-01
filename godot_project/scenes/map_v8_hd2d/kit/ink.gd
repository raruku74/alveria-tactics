extends RefCounted
## The look of the suite in one place: dusk navy and old gold, the official typefaces, plates, scrollwork, icons.
## Every word goes through say(), which keeps it inside its box and can report what did not fit (see dev/crew.gd).
##
## Sizes are canvas units: the canvas is always 1080 high. On a Galaxy S26 Ultra held sideways 1 unit is about
## 0.068 mm, so FINE (28) is roughly 12 sp and TOUCH (112) roughly 48 dp.

const PACK: String = "res://scenes/map_v8_hd2d/art/kit.res"
const FINE: int = 28
const TOUCH: float = 112.0

const NIGHT: Color = Color("070c1c")
const NAVY: Color = Color("0e1731")
const NAVY2: Color = Color("1a2850")
const GOLD: Color = Color("d9b46c")
const GOLD_HI: Color = Color("f6dfa4")
const GOLD_LO: Color = Color("7c5f34")
const PALE: Color = Color("faf2e0")
const MUTED: Color = Color("b9c1d8")
const ALLY: Color = Color("7ccbff")
const ALLY_FILL: Color = Color("2059a8")
const ALLY_DEEP: Color = Color("0f2c66")
const FOE: Color = Color("ff8f78")
const FOE_FILL: Color = Color("a92a2c")
const FOE_DEEP: Color = Color("571019")
const GOOD: Color = Color("93ecb0")
const WARN: Color = Color("ffd36b")

const FAMILY_ICON: Dictionary = {
	"sword": "sword", "lance": "lance", "axe": "axe", "bow": "bow", "crossbow": "bow", "gauntlet": "fist", "hidden": "hidden",
	"staff": "staff", "fire": "fire", "wind": "wind", "thunder": "thunder", "ice": "ice", "light": "light", "dark": "dark",
}
const FAMILY_TONE: Dictionary = {
	"sword": Color("b5dcff"), "lance": Color("8eeede"), "axe": Color("ffbf86"), "bow": Color("cdf09a"), "crossbow": Color("cdf09a"),
	"gauntlet": Color("ffd0a8"), "hidden": Color("d3c4ff"), "staff": Color("a8f2bb"), "fire": Color("ff9a68"), "wind": Color("93f2c4"),
	"thunder": Color("ffe27a"), "ice": Color("a6e6ff"), "light": Color("fff0b0"), "dark": Color("c9a6ff"),
}
const TOOLS: Dictionary = {        ## tools of the battle and what makes somebody stronger for good
	"vulnerary": ["flask", Color("a8f2bb")], "concoction": ["flask", Color("ff9fb0")], "elixir": ["flask", Color("ffe27a")],
	"antitoxin": ["flask", Color("d3b4ff")], "pure_water": ["flask", Color("a6e6ff")],
	"seraph_robe": ["up", Color("ffd27a")], "energy_drop": ["up", Color("ffd27a")], "spirit_dust": ["up", Color("ffd27a")], "secret_book": ["up", Color("ffd27a")],
	"speedwing": ["up", Color("ffd27a")], "goddess_icon": ["up", Color("ffd27a")], "dracoshield": ["up", Color("ffd27a")], "talisman": ["up", Color("ffd27a")], "boots": ["boot", Color("ffd27a")],
}

static var serif: Font
static var bold: Font
static var plain: Font
static var roman: Font                      ## Latin titles and the numbers of a blow
static var auditing: bool = false
static var words: Array[Dictionary] = []      ## filled while auditing: {text, rect, px, over}
static var _tex: Dictionary = {}
static var _cells: Dictionary = {}
static var _cell: float = 128.0


static func open() -> void:
	if serif != null:
		return
	plain = _face("bizudpgothic/BIZUDPGothic-Regular.ttf", null)
	bold = _face("bizudpgothic/BIZUDPGothic-Bold.ttf", plain)
	serif = _face("shipporimincho/ShipporiMincho-Bold.ttf", bold)
	var cut_: FontVariation = FontVariation.new()
	cut_.base_font = _face("cinzel/Cinzel-Variable.ttf", serif)
	cut_.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	roman = cut_
	var pack: Resource = load(PACK)
	_tex = pack.get_meta("tex")
	var index: Dictionary = pack.get_meta("icons")
	_cell = float(index["cell"])
	for i: int in range((index["names"] as Array).size()):
		_cells[index["names"][i]] = Vector2(i % int(index["cols"]), floorf(float(i) / float(index["cols"]))) * _cell


## A typeface of assets/fonts, imported or straight from the file.
static func _face(file: String, next: Font) -> Font:
	var path: String = "res://assets/fonts/" + file
	var f: FontFile = FontFile.new()
	if ResourceLoader.exists(path):
		f = (load(path) as FontFile).duplicate()
	elif f.load_dynamic_font(path) != OK:
		push_error("公式フォントを読めません: " + path)
	if next != null:
		f.fallbacks = [next]
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


static func tex(name_: String) -> Texture2D:
	return _tex[name_]


# --- Words --------------------------------------------------------------------------------------------------

static func wide(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## One line, centred on the box's middle line. h: 0 left, 0.5 middle, 1 right. A line that is too long is set smaller,
## never below FINE; if it still does not fit it is reported.
static func say(c: CanvasItem, font: Font, box: Rect2, text: String, px: int, color: Color, h: float = 0.0, outline: int = 0) -> float:
	if text == "" or color.a <= 0.003:
		return 0.0
	var w: float = wide(font, text, px)
	while w > box.size.x and px > FINE:
		px -= 1
		w = wide(font, text, px)
	var x: float = box.position.x + (box.size.x - w) * h
	var y: float = box.position.y + box.size.y * 0.5 + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	if auditing:
		var t: Transform2D = c.get_global_transform()
		var at: Rect2 = Rect2(x, box.position.y + box.size.y * 0.5 - float(px) * 0.5, w, float(px))
		words.append({"text": text, "rect": t * at, "px": px, "over": w > box.size.x + 0.5 or float(px) > box.size.y + 0.5, "who": str(c.name)})
	if outline > 0:
		c.draw_string_outline(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(0.015, 0.025, 0.06, color.a * 0.92))
	c.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return w


## Splits Japanese text into lines no wider than `width`; small marks never start a line.
static func fold(font: Font, text: String, px: int, width: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for part: String in text.split("\n"):
		var line: String = ""
		for i: int in range(part.length()):
			var ch: String = part[i]
			if line != "" and wide(font, line + ch, px) > width:
				if ch in "、。」』！？ー…）":
					line += ch
					continue
				out.append(line)
				line = ch
			else:
				line += ch
		out.append(line)
	return out


## 12345 -> 12,345
static func money(n: int) -> String:
	var s: String = str(n)
	for i: int in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s


# --- Shapes -------------------------------------------------------------------------------------------------

static func cut(r: Rect2, k: float) -> PackedVector2Array:
	var a: Vector2 = r.position
	var b: Vector2 = r.end
	return PackedVector2Array([Vector2(a.x + k, a.y), Vector2(b.x - k, a.y), Vector2(b.x, a.y + k), Vector2(b.x, b.y - k), Vector2(b.x - k, b.y), Vector2(a.x + k, b.y), Vector2(a.x, b.y - k), Vector2(a.x, a.y + k)])


## Fills a shape with a vertical blend.
static func blend(c: CanvasItem, p: PackedVector2Array, top: Color, bottom: Color) -> void:
	var lo: float = INF
	var hi: float = -INF
	for v: Vector2 in p:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var cols: PackedColorArray = PackedColorArray()
	for v: Vector2 in p:
		cols.append(top.lerp(bottom, (v.y - lo) / maxf(1.0, hi - lo)))
	c.draw_polygon(p, cols)


## A horizontal blend through any number of stops: [[x 0..1, colour], ...]
static func band(c: CanvasItem, r: Rect2, stops: Array) -> void:
	for i: int in range(stops.size() - 1):
		var x0: float = r.position.x + r.size.x * float(stops[i][0])
		var x1: float = r.position.x + r.size.x * float(stops[i + 1][0])
		if x1 - x0 < 0.5:
			continue
		var a: Color = stops[i][1]
		var b: Color = stops[i + 1][1]
		c.draw_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]), PackedColorArray([a, b, b, a]))


static func outline(c: CanvasItem, p: PackedVector2Array, color: Color, w: float) -> void:
	var q: PackedVector2Array = p.duplicate()
	q.append(q[0])
	c.draw_polyline(q, color, w, true)


## The standard plate: navy cloth in a double gold line.
static func plate(c: CanvasItem, r: Rect2, a: float = 1.0, k: float = 16.0, top: Color = NAVY2, bottom: Color = NIGHT, line: Color = GOLD, solid: float = 0.93) -> void:
	var p: PackedVector2Array = cut(r, k)
	blend(c, p, Color(top, solid * a), Color(bottom, minf(1.0, solid + 0.03) * a))
	cloth(c, r.grow(-4.0), 0.030 * a)
	outline(c, p, Color(GOLD_LO.lerp(line, 0.25), 0.95 * a), 5.0)
	outline(c, p, Color(line, a), 2.0)
	outline(c, cut(r.grow(-8.0), maxf(3.0, k - 5.0)), Color(line, 0.28 * a), 1.5)


static func cloth(c: CanvasItem, r: Rect2, a: float, tint: Color = PALE) -> void:
	if r.has_area():
		c.draw_texture_rect(_tex["cloth"], r, true, Color(tint, a))


## Scrollwork in a corner. corner: 0 top left, 1 top right, 2 bottom right, 3 bottom left.
static func scroll(c: CanvasItem, at: Vector2, side: float, corner: int, color: Color) -> void:
	var sx: float = -1.0 if corner in [1, 2] else 1.0
	var sy: float = -1.0 if corner in [2, 3] else 1.0
	c.draw_set_transform(at, 0.0, Vector2(sx, sy))
	c.draw_texture_rect(_tex["scroll"], Rect2(0.0, 0.0, side, side), false, color)
	c.draw_set_transform(Vector2.ZERO)


static func gem(c: CanvasItem, at: Vector2, r: float, fill: Color, line: Color = GOLD, w: float = 2.0) -> void:
	var p: PackedVector2Array = PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	blend(c, p, fill.lightened(0.18), fill.darkened(0.25))
	outline(c, p, line, w)


## A thin rule with a gem in the middle, fading at both ends.
static func rule(c: CanvasItem, from: Vector2, length: float, color: Color, jewel: bool = true) -> void:
	band(c, Rect2(from.x, from.y - 1.0, length, 2.0), [[0.0, Color(color, 0.0)], [0.18, color], [0.82, color], [1.0, Color(color, 0.0)]])
	if jewel:
		gem(c, from + Vector2(length * 0.5, 0.0), 7.0, Color(color, color.a), color, 1.0)


static func close() -> void:
	_tex.clear()
	serif = null
	bold = null
	plain = null
	roman = null


static func icon(c: CanvasItem, name_: String, box: Rect2, color: Color = PALE) -> void:
	if name_ == "flask":
		_flask(c, box, color)
	elif name_ == "swap":
		_swap(c, box, color)
	elif name_ == "window":
		_window(c, box, color)
	elif name_ == "eye":
		_eye(c, box, color)
	elif name_ == "lever":
		_lever(c, box, color)
	elif name_ == "wagon":
		_wagon(c, box, color)
	if not _cells.has(name_):
		return
	var s: float = minf(box.size.x, box.size.y)
	c.draw_texture_rect_region(_tex["icons"], Rect2(box.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(_cells[name_], Vector2(_cell, _cell)), color)


## A covered wagon from the side.
static func _wagon(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var at: Vector2 = box.get_center() - Vector2(s, s) * 0.5
	var top: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var t: float = lerpf(PI, TAU, float(i) / 12.0)
		top.append(at + (Vector2(0.46, 0.50) + Vector2(cos(t) * 0.36, sin(t) * 0.34)) * s)
	c.draw_colored_polygon(top, Color(color, 0.30 * color.a))
	outline(c, top, color, maxf(1.5, s * 0.055))
	c.draw_line(at + Vector2(0.46, 0.17) * s, at + Vector2(0.46, 0.50) * s, color, maxf(1.5, s * 0.05), true)
	c.draw_rect(Rect2(at + Vector2(0.08, 0.53) * s, Vector2(0.78, 0.13) * s), color)
	c.draw_line(at + Vector2(0.86, 0.62) * s, at + Vector2(0.98, 0.74) * s, color, maxf(1.5, s * 0.05), true)
	for x: float in [0.25, 0.68]:
		c.draw_arc(at + Vector2(x, 0.76) * s, s * 0.13, 0.0, TAU, 24, color, maxf(2.0, s * 0.06), true)
		c.draw_circle(at + Vector2(x, 0.76) * s, s * 0.035, color, true, -1.0, true)


## A lever in its slot over two lines of water.
static func _lever(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var at: Vector2 = box.get_center() - Vector2(s, s) * 0.5
	c.draw_line(at + Vector2(0.44, 0.62) * s, at + Vector2(0.72, 0.18) * s, color, maxf(2.0, s * 0.09), true)
	c.draw_circle(at + Vector2(0.74, 0.16) * s, s * 0.10, color, true, -1.0, true)
	c.draw_line(at + Vector2(0.22, 0.62) * s, at + Vector2(0.68, 0.62) * s, color, maxf(2.0, s * 0.09), true)
	for k: int in range(2):
		var line: PackedVector2Array = PackedVector2Array()
		for i: int in range(17):
			var x: float = float(i) / 16.0
			line.append(at + Vector2(0.10 + 0.80 * x, 0.78 + 0.13 * float(k) + 0.028 * sin(x * TAU * 2.0)) * s)
		c.draw_polyline(line, color, maxf(1.5, s * 0.055), true)


## A small bottle, drawn: cork, neck, round belly, and the line of what is left in it.
static func _flask(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var at: Vector2 = box.get_center() - Vector2(s, s) * 0.5
	var glass: PackedVector2Array = PackedVector2Array([at + Vector2(0.41, 0.22) * s, at + Vector2(0.59, 0.22) * s, at + Vector2(0.59, 0.40) * s])
	for i: int in range(17):
		var t: float = lerpf(-1.13, PI + 1.13, float(i) / 16.0)
		glass.append(at + (Vector2(0.5, 0.65) + Vector2(cos(t), sin(t)) * 0.28) * s)
	glass.append(at + Vector2(0.41, 0.40) * s)
	c.draw_colored_polygon(glass, Color(color, 0.22 * color.a))
	outline(c, glass, color, maxf(1.5, s * 0.055))
	c.draw_rect(Rect2(at + Vector2(0.37, 0.08) * s, Vector2(0.26, 0.10) * s), color)
	var full: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var t: float = PI * float(i) / 12.0
		full.append(at + (Vector2(0.5, 0.67) + Vector2(cos(t), sin(t)) * 0.20) * s)
	c.draw_colored_polygon(full, color)


## Two arrows passing each other, drawn: something changes hands.
static func _swap(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var at: Vector2 = box.get_center() - Vector2(s, s) * 0.5
	for way: float in [1.0, -1.0]:
		var p: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in [Vector2(-0.42, -0.07), Vector2(0.14, -0.07), Vector2(0.14, -0.20), Vector2(0.44, 0.0), Vector2(0.14, 0.20), Vector2(0.14, 0.07), Vector2(-0.42, 0.07)]:
			p.append(at + (Vector2(0.5, 0.5 - 0.21 * way) + v * way) * s)
		c.draw_colored_polygon(p, color)


## Courses of stone with a round hole in them.
static func _window(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var mid: Vector2 = box.get_center()
	var w: float = maxf(1.5, s * 0.055)
	for i: int in range(5):
		var y: float = (float(i) - 2.0) * 0.20 * s
		var hole: float = sqrt(maxf(0.0, 0.0784 * s * s - y * y))
		for side: float in [-1.0, 1.0]:
			c.draw_line(mid + Vector2(side * hole, y), mid + Vector2(side * 0.46 * s, y), color, w)
			if i < 4:
				c.draw_line(mid + Vector2(side * (0.30 if i % 2 == 0 else 0.40) * s, y), mid + Vector2(side * (0.30 if i % 2 == 0 else 0.40) * s, y + 0.20 * s), color, w)
	c.draw_arc(mid, s * 0.28, 0.0, TAU, 28, color, w * 1.4, true)


static func _eye(c: CanvasItem, box: Rect2, color: Color) -> void:
	var s: float = minf(box.size.x, box.size.y)
	var mid: Vector2 = box.get_center()
	var line: PackedVector2Array = PackedVector2Array()
	for way: float in [-1.0, 1.0]:
		for i: int in range(13):
			var t: float = float(i) / 12.0
			line.append(mid + Vector2(way * (t * 2.0 - 1.0) * 0.44, way * 0.25 * sin(PI * t)) * s)
	line.append(line[0])
	c.draw_polyline(line, color, maxf(1.5, s * 0.065), true)
	c.draw_circle(mid, s * 0.12, color, true, -1.0, true)


static func tool_icon(id: String) -> String:
	return TOOLS[id][0] if TOOLS.has(id) else "bag"


static func tool_tone(id: String) -> Color:
	return TOOLS[id][1] if TOOLS.has(id) else Color("ffe0a0")


## A round medal with an icon: weapons, skills.
static func medal(c: CanvasItem, at: Vector2, r: float, name_: String, tone: Color, a: float = 1.0, line: Color = GOLD) -> void:
	c.draw_circle(at, r, Color(GOLD_LO, a), true, -1.0, true)
	c.draw_circle(at, r - 2.0, Color(NIGHT, a), true, -1.0, true)
	c.draw_circle(at, r - 4.0, Color(tone.darkened(0.72), a), true, -1.0, true)
	c.draw_arc(at, r - 1.0, 0.0, TAU, 48, Color(line, a), 2.0, true)
	icon(c, name_, Rect2(at - Vector2(r, r) * 0.68, Vector2(r, r) * 1.36), Color(tone.lightened(0.15), a))


static func family_icon(family: String) -> String:
	return FAMILY_ICON.get(family, tool_icon(family)) if family != "" else ""      # empty hands: a medal without a picture


static func family_tone(family: String) -> Color:
	return FAMILY_TONE.get(family, tool_tone(family)) if family != "" else MUTED


## A life bar. after < 0: no prediction. The part about to go blinks; the part about to come back glows green.
static func bar(c: CanvasItem, r: Rect2, now: float, whole: float, after: float, tone: Color, clock: float, a: float = 1.0) -> void:
	c.draw_rect(r.grow(3.0), Color(GOLD_LO, a))
	c.draw_rect(r.grow(1.5), Color(NIGHT, a))
	c.draw_rect(r, Color("2a3047", a))
	var k: float = clampf(now / maxf(1.0, whole), 0.0, 1.0)
	var keep: float = k if after < 0.0 else clampf(minf(now, after) / maxf(1.0, whole), 0.0, 1.0)
	_fill(c, Rect2(r.position, Vector2(r.size.x * keep, r.size.y)), tone, a)
	if after >= 0.0 and not is_equal_approx(after, now):
		var e: float = clampf(maxf(now, after) / maxf(1.0, whole), 0.0, 1.0)
		var pulse: float = 0.62 + 0.38 * sin(clock * 5.0)
		var lost: Rect2 = Rect2(r.position.x + r.size.x * keep, r.position.y, r.size.x * (e - keep), r.size.y)
		c.draw_rect(lost, Color(WARN if after < now else GOOD, pulse * a))


static func _fill(c: CanvasItem, r: Rect2, tone: Color, a: float) -> void:
	if r.size.x < 0.5:
		return
	var hi: Color = Color(tone.lightened(0.35), a)
	var lo: Color = Color(tone.darkened(0.12), a)
	c.draw_primitive(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([hi, hi, lo, lo]), PackedVector2Array())


## A small worded badge. Returns its width.
static func badge(c: CanvasItem, at: Vector2, text: String, name_: String, fill: Color, line: Color, a: float = 1.0, h: float = 46.0) -> float:
	var w: float = badge_width(text, name_, h)
	var r: Rect2 = Rect2(at, Vector2(w, h))
	var p: PackedVector2Array = cut(r, 10.0)
	blend(c, p, Color(fill.lightened(0.12), 0.97 * a), Color(fill.darkened(0.30), 0.97 * a))
	outline(c, p, Color(line, a), 2.0)
	var x: float = 14.0
	if name_ != "":
		icon(c, name_, Rect2(at + Vector2(10.0, 7.0), Vector2(h - 14.0, h - 14.0)), Color(PALE, a))
		x = h + 2.0
	say(c, bold, Rect2(at.x + x, at.y, w - x - 12.0, h), text, FINE, Color(PALE, a))
	return w


static func badge_width(text: String, name_: String, h: float = 46.0) -> float:
	return ceilf(wide(bold, text, FINE)) + (h + 2.0 if name_ != "" else 14.0) + 14.0


static func ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)
