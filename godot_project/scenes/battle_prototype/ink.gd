extends RefCounted
## Shared drawing primitives for the prototype's two independent surfaces.

const GOLD := Color("efca80")
const LIGHT := Color("f7edda")
const MUTED := Color("b9bfd0")
const BLUE := Color("83d8ff")
const RED := Color("ff9985")
const GREEN := Color("95e4b5")
const DARK := Color("111725")
const LINE := Color("46536a")


static func font(bold: bool = false) -> SystemFont:
	var result: SystemFont = SystemFont.new()
	result.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "Noto Sans CJK JP", "Noto Sans JP", "Noto Sans"])
	result.font_weight = 700 if bold else 500
	return result


static func diamond(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius
	]), color)


static func frame(canvas: CanvasItem, rect: Rect2, color: Color, length: float, width: float) -> void:
	for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector2 = rect.get_center() + d * rect.size * 0.5
		canvas.draw_polyline(PackedVector2Array([p - Vector2(d.x * length, 0), p,
				p - Vector2(0, d.y * length)]), color, width)
