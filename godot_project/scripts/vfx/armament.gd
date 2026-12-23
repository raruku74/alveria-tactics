extends RefCounted
## Faceted weapon silhouettes. x points down the haft, y runs across the blade.
const Ink := preload("res://scripts/vfx/stroke_mesh.gd")
const SILVER: Color = Color("e0f6ff")
const STEEL: Color = Color("7986ae")
const SHADE: Color = Color("373659")
const SCARLET: Color = Color("fb4241")
const CORD: Color = Color("a12538")


static func arrow(ink: Ink, p: Vector3, x: Vector3, y: Vector3, tint: Color) -> void:
	var end: Vector3 = p - x * 0.64
	ink.line(end, p, 0.064, Ink.INK)
	ink.line(end, p, 0.030, Ink.GOLD)
	for side: float in [-1.0, 1.0]:
		var plume: Vector3 = y * side
		ink.quad(end, end - 0.048 * x + plume * 0.066, end + x * 0.096 + plume * 0.066,
			end + x * 0.166, tint if side > 0 else Ink.PAPER)
		ink.tri(p + x * 0.022, p - x * 0.221 + plume * 0.103, p - x * 0.145, Ink.INK)
		ink.tri(p, p - x * 0.186 + plume * 0.078, p - x * 0.112, SILVER if side > 0 else tint)
	ink.kite(p - x * 0.165, x * 0.046, y * 0.034, Ink.PAPER)


static func javelin(ink: Ink, p: Vector3, x: Vector3, y: Vector3, tint: Color, t: float) -> void:
	var end: Vector3 = p - x * 1.07
	var collar: Vector3 = p - x * 0.32
	ink.line(end, collar, 0.081, Ink.INK)
	ink.line(end, collar, 0.054, Color("c58049"))
	ink.line(end + y * 0.013, collar + y * 0.013, 0.020, Ink.PAPER)
	ink.kite(end, x * 0.112, y * 0.040, SILVER)
	ink.line(end + x * 0.19, end + x * 0.42, 0.057, SHADE)
	for i: int in 4:
		var a: Vector3 = end + x * (0.20 + 0.061 * i)
		ink.line(a + y * 0.030, a + x * 0.026 - y * 0.027, 0.018, Ink.GOLD)
	# A forked red pennant and binding separate a hand spear from the bow's fletching.
	for s: float in [-1.0, 1.0]:
		var a: Vector3 = collar - x * 0.15 + y * (0.088 * s + sin(t * 9.0) * 0.035)
		ink.quad(collar, a + y * 0.043, a - x * 0.205 + y * 0.035 * s, a - y * 0.036,
			SCARLET if s > 0 else CORD)
		ink.line(collar, a + y * 0.039, 0.016, Color("ffad5a"))
	ink.kite(p - x * 0.173, x * 0.195, y * 0.105, Ink.INK)
	for s: float in [-1.0, 1.0]:
		ink.tri(p, collar, collar + x * 0.069 + y * 0.088 * s, SILVER if s > 0 else STEEL)
	ink.kite(p - x * 0.152, x * 0.16, y * 0.023, tint)
	ink.kite(collar, x * 0.041, y * 0.075, Ink.GOLD)


static func shuriken(ink: Ink, p: Vector3, x: Vector3, y: Vector3, tint: Color) -> void:
	for i: int in 4:
		var a: float = i * PI * 0.50
		var along: Vector3 = x * cos(a) + y * sin(a)
		var side: Vector3 = y * cos(a) - x * sin(a)
		var tip: Vector3 = p + along * 0.244 + side * 0.044
		var back: Vector3 = p + along * 0.042 - side * 0.095
		var ridge: Vector3 = p + along * 0.13 - side * 0.01
		ink.tri(p + side * 0.092, tip + along * 0.03, back, Ink.INK)
		ink.tri(p, back, tip, STEEL)
		ink.tri(p, p + side * 0.082, tip, SILVER)
		ink.tri(p, ridge, tip, tint)
		ink.line(back, tip, 0.017, tint)
	ink.kite(p, x * 0.094, y * 0.094, Ink.INK)
	ink.kite(p, x * 0.071, y * 0.071, Ink.GOLD)
	ink.kite(p, x * 0.046, y * 0.046, Ink.INK)


## p is the handle's pivot. The head rides above it on y and bites towards +x.
static func axe(ink: Ink, p: Vector3, x: Vector3, y: Vector3, tint: Color, grip: Vector3 = Vector3.INF) -> void:
	var base: Vector3 = grip if grip.is_finite() else p - y * 0.38
	var cap: Vector3 = p + y * 0.27
	var k: float = y.length()
	ink.line(base, cap, 0.093 * k, Ink.INK)
	ink.line(base, cap, 0.057 * k, Color("b35a38"))
	ink.line(base + x * 0.019, cap + x * 0.019, 0.019 * k, Ink.GOLD)
	ink.kite(base, x * 0.059, y * 0.086, Ink.GOLD)
	ink.kite(cap - x * 0.11, x * 0.158, y * 0.119, SHADE)
	ink.tri(cap, cap - x * 0.29 + y * 0.093, cap - x * 0.12 - y * 0.053, STEEL)
	var top: Vector3 = cap - x * 0.035 + y * 0.079
	var bottom: Vector3 = cap - x * 0.035 - y * 0.069
	for i: int in 9:
		var a: float = lerpf(-1.17, 1.04, i / 9.0)
		var b: float = a + 2.21 / 9.0
		var l: Vector3 = cap + x * (0.032 + cos(a) * 0.290) + y * (sin(a) * 0.247)
		var r: Vector3 = cap + x * (0.032 + cos(b) * 0.290) + y * (sin(b) * 0.247)
		var root: Vector3 = bottom if i < 4 else top
		ink.tri(root, l, r, SHADE if i < 4 else STEEL)
		ink.quad(l.lerp(cap, 0.25), l, r, r.lerp(cap, 0.25), tint)
		ink.quad(l.lerp(cap, 0.11), l, r, r.lerp(cap, 0.11), SILVER)
		if i == 4:
			ink.tri(bottom, top, l, SHADE)
	ink.kite(cap, x * 0.089, y * 0.126, Ink.GOLD)
	ink.kite(cap, x * 0.051, y * 0.072, CORD)
