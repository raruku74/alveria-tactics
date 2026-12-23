class_name CutinSeverance
extends CutinPattern

## C 斬鉄 — impact frames in ink, paper and one colour. Eyes, negative, a brush writes 必殺 across the whole
## screen; then the picture itself is cut in two and the blow lands in the gap.

const CUT: float = -0.44           ## 25 degrees, lower left to upper right
const BLADE: float = 0.45
const PART: float = 0.505


func _init() -> void:
	super(preload("res://scenes/ch01_battle/cutin/severance.gdshader"))
	put({
		"hitsu_tex": preload("res://scenes/ch01_battle/cutin/brush_hitsu.png"), "satsu_tex": preload("res://scenes/ch01_battle/cutin/brush_satsu.png"),
		"ink": INK, "paper": PAPER, "cut_dir": Vector2.from_angle(CUT),
	})


func contact() -> float:
	return 0.68


func tail() -> float:
	return 0.20


func _parted() -> Vector2:
	var k: float = ramp(_t, PART, contact())
	return Vector2(26.0 * ramp(_t, PART, PART + 0.03) + 2100.0 * in3(k), 40.0 * ramp(_t, PART, PART + 0.03) + 420.0 * in3(k)) * unit


func pose(t: float) -> void:
	super(t)
	var u: float = unit
	var close_up: bool = t < 0.10
	var drawing: float = floorf(t * 24.0)  # held drawings: the picture moves in steps, not smoothly
	var jolt: Vector2 = Vector2(sin(drawing * 12.9), cos(drawing * 7.7)) * 16.0 * u * exp(-maxf(t - 0.13, 0.0) * 14.0) * float(not close_up)
	var head: float = 226.0 + 10.0 * ramp(t, 0.13, BLADE)
	var hair: float = (hero.hair_mid - hero.eyes().x) * (-1.0 if hero.flip else 1.0) * head / hero.head()
	var mid: Vector2 = Vector2(size.x * 0.5 - hair * 0.85 * u, size.y * 0.43)  # the hair sits in the middle, between the characters
	if close_up:
		place_face(Vector2(size.x * 0.5, size.y * 0.47), (530.0 + 40.0 * floorf(t * 30.0)) * u, -eye_tilt() * 0.6 * (-1.0 if hero.flip else 1.0))
	else:
		place_face(mid + jolt, head * u, -hero.look * 0.035)
	var word: float = minf(size.x * 0.435, 1000.0 * u)  # both characters stay readable beside the head
	var wide: float = size.x * 0.5 - word * 0.455
	var punch: float = 1.0 + 0.10 * exp(-maxf(t - 0.14, 0.0) * 22.0)
	var gone: Vector2 = _parted()
	put({
		"close_up": close_up, "negative": t >= 0.10 and t < 0.135, "grain": drawing if t < 0.20 else 5.0 + floorf(t * 12.0),
		"hitsu_box": Vector3(size.x * 0.5 - wide, size.y * 0.47, word * punch) + Vector3(jolt.x, jolt.y, 0) * 0.5,
		"satsu_box": Vector3(size.x * 0.5 + wide, size.y * 0.47, word * punch) + Vector3(jolt.x, jolt.y, 0) * 0.5,
		"written": ramp(t, 0.10, 0.18) + ramp(t, 0.17, 0.27),
		"cut_at": Vector2(size.x * 0.5, size.y * 0.60), "line": ramp(t, BLADE, BLADE + 0.035), "part": gone.x, "slide": gone.y,
	})
	_rect.visible = true


func strike(age: float) -> void:
	super(age)
	_rect.visible = false


func veil(t: float) -> float:
	return 1.0 - ramp(t, contact() + 0.10, contact() + tail())


func lettering(on: Control) -> void:
	if _age >= 0.0:
		_focus_lines(on)
		return
	var k: float = out3(ramp(_t, 0.24, 0.32))
	if k <= 0.0:
		return
	# the name lies wholly in the lower half and leaves with it
	var u: float = unit
	var n: Vector2 = Vector2(-sin(CUT), cos(CUT))
	var gone: Vector2 = _parted()
	var off: Vector2 = n * gone.x * 0.5 + Vector2.from_angle(CUT) * gone.y
	var px: int = roundi(46.0 * u)
	var gap: float = 12.0 * u
	var wide: float = text_width(_bold, hero.full_name, px, gap)
	var box: Rect2 = Rect2(size.x * 0.5 - wide * 0.5 - 44.0 * u, size.y - 118.0 * u, wide + 88.0 * u, 74.0 * u)
	box.position += off
	var lean: float = 16.0 * u
	var half: float = box.size.x * 0.5 * k
	var c: Vector2 = box.get_center()
	var h: float = box.size.y * 0.5
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(-half + lean, -h), c + Vector2(half + lean, -h), c + Vector2(half - lean, h), c + Vector2(-half - lean, h)]), PAPER)
	if k > 0.8:
		tracked(on, _bold, Vector2(c.x - wide * 0.5, c.y + 17.0 * u), hero.full_name, px, gap, INK)


## 集中線: paper wedges from the edge of the screen to the point of impact, two drawings, then gone.
func _focus_lines(on: Control) -> void:
	var k: float = ramp(_age, 0.0, tail())
	var far: float = size.length()
	var step: int = 0 if _age < 0.07 else 1
	for i: int in range(72):
		var h1: float = float(hash(i * 7919 + step * 131) % 1000) / 1000.0
		var h2: float = float(hash(i * 104729 + step * 17) % 1000) / 1000.0
		var dir: Vector2 = Vector2.from_angle((float(i) + h1 * 0.8) / 72.0 * TAU)
		var near: float = (170.0 + 300.0 * h2 + 900.0 * in3(k)) * unit
		var w: float = (9.0 + 26.0 * h1) * unit * (1.0 - k)
		if near < far:
			sliver(on, PackedVector2Array([mark + dir * near, mark + dir * far + dir.orthogonal() * w, mark + dir * far - dir.orthogonal() * w]), w,
				Color(PAPER if i % 3 > 0 else glow, 0.95))
