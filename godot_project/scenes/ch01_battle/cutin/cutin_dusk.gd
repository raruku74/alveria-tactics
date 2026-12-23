class_name CutinDusk
extends CutinPattern

## B 黄昏の一幕 — the board itself is the stage: time slows, the lights go down to one spot on the duel, the
## attacker stands back-lit beside it and the word hangs in vertical Mincho. Then everything rushes to the blade.

const HITSU: Texture2D = preload("res://scenes/ch01_battle/cutin/mincho_hitsu.png")
const SATSU: Texture2D = preload("res://scenes/ch01_battle/cutin/mincho_satsu.png")
const RELEASE: float = 0.74

var _serif: SystemFont = SystemFont.new()


func _init() -> void:
	super(preload("res://scenes/ch01_battle/cutin/dusk.gdshader"))
	put({"noise_tex": preload("res://assets/terrain/noise_fbm_256.png")})
	_serif.font_names = PackedStringArray(["Yu Mincho", "Noto Serif CJK JP", "Noto Serif JP", "serif"])
	_serif.font_weight = 600


func contact() -> float:
	return 0.95


func tail() -> float:
	return 0.30


## The portrait stands on the side it looks away from; the duel takes the other third.
func board_x(t: float) -> float:
	return 0.5 + 0.23 * hero.look if t < contact() - 0.12 else -1.0


func world_speed(t: float) -> float:
	return lerpf(1.0, 0.22, ramp(t, 0.0, 0.10)) if t < RELEASE - 0.05 else 1.0


func pose(t: float) -> void:
	super(t)
	var u: float = unit
	var down: float = out3(ramp(t, 0.0, 0.16))
	var up: float = in3(ramp(t, RELEASE + 0.06, contact()))
	var show: float = ramp(t, 0.10, 0.26)
	var drift: float = (64.0 * (1.0 - out3(ramp(t, 0.08, 0.40))) - 18.0 * ramp(t, 0.40, RELEASE)) * u
	var eyes: Vector2 = Vector2(size.x * 0.5 - hero.look * (minf(size.x * 0.255, 560.0 * u) + drift), size.y * 0.375)
	place_face(eyes, 204.0 * u * (1.0 + 0.02 * ramp(t, 0.1, RELEASE)), 0.0)
	var duel: Vector2 = (actor + mark) * 0.5
	put({
		"dim": down * (1.0 - up), "spot": duel + Vector2(0, -14.0 * u), "spot_r": lerpf(420.0, 215.0, down) * u * (1.0 + 1.2 * up),
		"beam": smoothstep(0.06, 0.22, t) * (1.0 - up), "shown": show * show * (3.0 - 2.0 * show), "scatter": ramp(t, RELEASE, contact() - 0.02),
		"toward": (mark - eyes).normalized(), "bars": 92.0 * u * down * (1.0 - up), "clock": t, "look": hero.look,
	})
	_rect.visible = true


func strike(age: float) -> void:
	super(age)
	_rect.visible = false


func lettering(on: Control) -> void:
	if _age >= 0.0:
		_flare(on)
		return
	var u: float = unit
	var away: float = ramp(_t, RELEASE, RELEASE + 0.12)
	if _t < 0.20 or away >= 1.0:
		return
	var x: float = size.x * 0.5 + hero.look * 0.0 * u
	var big: float = 236.0 * u
	for i: int in 2:
		var k: float = ramp(_t, 0.22 + 0.10 * i, 0.38 + 0.10 * i)
		if k <= 0.0:
			continue
		var tex: Texture2D = HITSU if i == 0 else SATSU
		var ink_in: float = out3(k)
		var c: Vector2 = Vector2(x, size.y * 0.5 + (-124.0 + 236.0 * float(i)) * u - 16.0 * (1.0 - ink_in) * u)
		var a: float = ink_in * (1.0 - away)
		for ring: int in 3:  # a glow that tightens into the letter
			var s: float = big * (1.0 + (0.16 + 0.10 * float(ring)) * (1.0 - ink_in) + 0.018 * float(ring) + 0.5 * away)
			on.draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(glow, 0.16 * a))
		on.draw_texture_rect(tex, Rect2(c - Vector2(big, big) * 0.5 + Vector2(3, 5) * u, Vector2(big, big)), false, Color(0.02, 0.02, 0.06, 0.8 * a))
		on.draw_texture_rect(tex, Rect2(c - Vector2(big, big) * 0.5, Vector2(big, big)), false, Color(PAPER, a))
	var line: float = out3(ramp(_t, 0.24, 0.56)) * (1.0 - away)
	var lx: float = x + hero.look * 142.0 * u
	on.draw_line(Vector2(lx, size.y * 0.5 - 246.0 * u), Vector2(lx, size.y * 0.5 + (-246.0 + 484.0 * line) * u), Color(Ink.GOLD, 0.85 * line), 2.0 * u, true)
	_vertical(on, Vector2(lx + hero.look * 30.0 * u, size.y * 0.5 - 226.0 * u), hero.full_name, 30.0 * u, line)


## Vertical setting: long vowel marks turn, small kana move up and to the right.
func _vertical(on: Control, at: Vector2, words: String, px: float, shown: float) -> void:
	var step: float = minf(px * 1.16, 470.0 * unit / float(maxi(1, words.length())))
	for i: int in words.length():
		var a: float = clampf(shown * float(words.length()) * 1.3 - float(i), 0.0, 1.0)
		var ch: String = words[i]
		var c: Vector2 = at + Vector2(0, (float(i) + 0.5) * step)
		if ch in "ァィゥェォャュョッ":
			c += Vector2(px, -px) * 0.11
		on.draw_set_transform(c, PI * 0.5 if ch == "ー" else 0.0)
		var w: float = _serif.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x
		on.draw_string_outline(_serif, Vector2(-w * 0.5, px * 0.37), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), roundi(px * 0.28), Color(0.02, 0.02, 0.06, 0.75 * a))
		on.draw_string(_serif, Vector2(-w * 0.5, px * 0.37), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), Color(PAPER, a))
	on.draw_set_transform(Vector2.ZERO)


## The held light is released: a thin ring and four rays on the target.
func _flare(on: Control) -> void:
	var k: float = ramp(_age, 0.0, tail())
	var fade: float = pow(1.0 - k, 1.8)
	on.draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.86, 0.62, 0.30 * pow(1.0 - minf(1.0, k * 2.2), 2.0)))
	var r: float = (70.0 + 520.0 * out3(k)) * unit
	on.draw_arc(mark, r, 0.0, TAU, 96, Color(glow.lightened(0.4), fade), 22.0 * unit * fade, true)
	on.draw_arc(mark, r * 0.80, 0.0, TAU, 96, Color(1.0, 0.9, 0.7, 0.7 * fade), 5.0 * unit, true)
	for i: int in 4:
		var d: Vector2 = Vector2.from_angle(-0.5 + PI * 0.5 * float(i))
		var reach: float = (620.0 if i % 2 == 0 else 250.0) * unit * (0.55 + 0.45 * out3(k))
		var w: Vector2 = d.orthogonal() * 24.0 * unit * fade
		sliver(on, PackedVector2Array([mark + w, mark + d * reach, mark - w]), w.length(), Color(1.0, 0.95, 0.84, 0.95 * fade))
