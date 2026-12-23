class_name BattleFace
extends Control

## The calm portrait (00_default) in a box, framed by its eyes, or the unit's own sprite when it has none.
## The box may be shorter than the picture: `rise` lets the head stand above it.

var view: BattleUnitView:
	set(v):
		if v != view:
			view = v
			texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if v != null and v.hero.has_portrait() else TEXTURE_FILTER_NEAREST
var rise: float = 62.0
var _seen: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_seen += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if view == null:
		return
	if view.hero.has_portrait():
		var h: BattleHero = view.hero
		var tall: float = size.y + rise
		var wide: float = h.eye_left.distance_to(h.eye_right) * 5.6
		var src: Rect2 = Rect2(h.eyes().x - wide * 0.5, 0.0, wide, wide * tall / size.x)
		draw_texture_rect_region(h.calm, Rect2(0, -rise, size.x, tall), src)
		return
	var c: Dictionary = view.clips["idle"]
	var frame: int = int(c["first"]) + int(_seen * float(c["fps"])) % int(c["count"])
	var px: float = 3.0 if size.x > 150.0 else 2.0
	var side: float = 64.0 * px
	var at: Rect2 = Rect2(size.x * 0.5 - side * 0.5, size.y - 60.0 * px - 18.0, side, side)
	draw_rect(Rect2(8, 12, size.x - 16, size.y - 24), Color(0.12, 0.15, 0.27))
	if view.team == "enemy":
		draw_set_transform(Vector2(at.get_center().x * 2.0, 0.0), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(c["tex"], at, Rect2(float(frame) * 64.0, 0, 64, 64))
	draw_set_transform(Vector2.ZERO)


## Square around the face for round icons, in texture coordinates 0..1.
static func icon_uv(h: BattleHero) -> Rect2:
	var side: float = h.eye_left.distance_to(h.eye_right) * 4.3
	var c: Vector2 = h.eyes() + Vector2(0.0, side * 0.02)
	return Rect2((c - Vector2(side, side) * 0.5) / h.calm.get_size(), Vector2(side, side) / h.calm.get_size())
