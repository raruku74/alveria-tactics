class_name CutinSlit
extends CutinPattern

## A 一閃 — one line of light, only the eyes, then the slit tears open and the attacker leans out of it.
## The slit shuts into the very line that cuts the target.

const HITSU: Texture2D = preload("res://scenes/ch01_battle/cutin/mincho_hitsu.png")
const SATSU: Texture2D = preload("res://scenes/ch01_battle/cutin/mincho_satsu.png")
const TILT: float = -0.21          ## rises to the right, 12 degrees
const TEAR: float = 0.32


func _init() -> void:
	super(preload("res://scenes/ch01_battle/cutin/slit.gdshader"))
	put({"noise_tex": preload("res://assets/terrain/noise_fbm_256.png"), "along": Vector2.from_angle(TILT)})


func contact() -> float:
	return 0.86


func tail() -> float:
	return 0.22


func pose(t: float) -> void:
	super(t)
	var w: float = size.x
	var u: float = unit
	var slit: float = out3(ramp(t, 0.05, 0.14))
	var tear: float = back(ramp(t, TEAR, TEAR + 0.12), 1.4)
	var shut: float = in3(ramp(t, 0.72, contact() - 0.02))
	var half: float = lerpf(2.0 + 102.0 * slit + 10.0 * ramp(t, 0.14, TEAR), 292.0 + 14.0 * ramp(t, 0.44, 0.72), tear) * u
	half = lerpf(half, 0.0, shut)
	var centre: Vector2 = Vector2(w * 0.5, size.y * 0.485)
	centre += Vector2.from_angle(TILT).orthogonal() * (mark - centre).dot(Vector2.from_angle(TILT).orthogonal()) * smoothstep(0.70, contact() - 0.02, t)  # shuts across the target
	var along: Vector2 = Vector2.from_angle(TILT)
	# eyes: dead centre in the slit, then on the side the attacker looks away from
	var x_eyes: float = lerpf(0.02 * hero.look * w * (0.5 - ramp(t, 0.0, TEAR)), -hero.look * (w * 0.5 - 690.0 * u + 24.0 * u * ramp(t, TEAR, 0.86)), tear)
	var lift: float = lerpf(4.0, -78.0, tear) * u
	var head: float = lerpf(318.0 + 18.0 * ramp(t, 0.05, TEAR), 196.0 + 8.0 * ramp(t, TEAR, 0.80), tear) * u
	var level: float = clampf(TILT - eye_tilt() * (-1.0 if hero.flip else 1.0), -0.26, 0.26)
	place_face(centre + along * x_eyes + along.orthogonal() * -lift, head, lerpf(level, level * 0.45, tear))
	put({
		"centre": centre, "half_h": half, "sweep": ramp(t, 0.0, 0.07), "dark": out3(ramp(t, 0.0, 0.07)) * (1.0 - ramp(t, 0.80, contact())),
		"pop": ramp(t, TEAR + 0.02, TEAR + 0.05) * (1.0 - ramp(t, 0.72, 0.79)), "run": -hero.look * t * (1.0 + 1.1 * float(t > TEAR)),
		"heat": 1.0 + 0.9 * exp(-maxf(t - TEAR, 0.0) * 16.0) * float(t > TEAR) + 1.2 * shut,
		"flash": 0.55 * exp(-maxf(t - TEAR, 0.0) * 30.0) * float(t > TEAR),
	})
	_rect.visible = true


func strike(age: float) -> void:
	super(age)
	_rect.visible = false


func lettering(on: Control) -> void:
	if _age >= 0.0:
		_cut_line(on)
		return
	var u: float = unit
	var leave: float = in3(ramp(_t, 0.68, 0.79))
	if _t < TEAR + 0.05 or leave >= 1.0:
		return
	var along: Vector2 = Vector2.from_angle(TILT)
	var middle: Vector2 = Vector2(size.x * 0.5, size.y * 0.485) + along * hero.look * (size.x * 0.5 - 600.0 * u)
	on.draw_set_transform(middle + along * leave * hero.look * 900.0 * u, TILT)
	var fade: float = 1.0 - leave
	var big: float = 268.0 * u
	for i: int in 2:
		var k: float = ramp(_t, TEAR + 0.05 + 0.045 * i, TEAR + 0.13 + 0.045 * i)
		if k <= 0.0:
			continue
		var s: float = big * lerpf(1.75, 1.0, out3(k))
		var c: Vector2 = Vector2((float(i) - 0.5) * 262.0 * u, -34.0 * u)
		var r: Rect2 = Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s))
		var tex: Texture2D = HITSU if i == 0 else SATSU
		for o: Vector2 in [Vector2(7, 9), Vector2(-3, 0), Vector2(3, 0), Vector2(0, 3), Vector2(0, -3)]:
			on.draw_texture_rect(tex, Rect2(r.position + o * u, r.size), false, Color(hero.theme.darkened(0.72), 0.88 * minf(1.0, k * 4.0) * fade))
		on.draw_texture_rect(tex, r, false, Color(PAPER, minf(1.0, k * 4.0) * fade))
	var line: float = out3(ramp(_t, TEAR + 0.12, TEAR + 0.30)) * fade
	if line > 0.0:
		var half: float = 268.0 * u
		var y: float = 116.0 * u
		on.draw_line(Vector2(-half * hero.look, y), Vector2(half * hero.look * (2.0 * line - 1.0), y), Color(PAPER, 0.9), 2.5 * u, true)
		var px: int = roundi(35.0 * u)
		var gap: float = 5.0 * u
		var wide: float = text_width(_bold, hero.full_name, px, gap)
		if wide > half * 2.0:
			px = floori(float(px) * half * 2.0 / wide)
			wide = text_width(_bold, hero.full_name, px, gap)
		tracked(on, _bold, Vector2(-wide * 0.5 + 2.0 * u, y + 47.0 * u), hero.full_name, px, gap, Color(hero.theme.darkened(0.7), 0.9 * line * line))
		tracked(on, _bold, Vector2(-wide * 0.5, y + 45.0 * u), hero.full_name, px, gap, Color(PAPER, line))
	on.draw_set_transform(Vector2.ZERO)


## The slit has become the wound: one line through the target, burning out from its ends.
func _cut_line(on: Control) -> void:
	var k: float = ramp(_age, 0.05, tail())
	var along: Vector2 = Vector2.from_angle(TILT)
	var n: Vector2 = along.orthogonal()
	var reach: float = size.x * lerpf(0.95, 0.30, in3(k))
	for layer: int in 3:
		var thick: float = [74.0, 30.0, 13.0][layer] * unit * pow(1.0 - k, 1.6)
		var tone: Color = [Color(glow, 0.38), Color(glow.lightened(0.35), 0.85), Color(1, 1, 1, 1)][layer]
		sliver(on, PackedVector2Array([mark - along * reach, mark + n * thick, mark + along * reach, mark - n * thick]), thick, tone)
