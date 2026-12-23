class_name BattleRosterFaces
extends Control

## Lays the party's portraits over the round class marks in the panel's roster. Child of the prototype's HUD,
## so it shares its scale; it reads the HUD's button list and never takes input.

const Ink := preload("res://scenes/battle_prototype/ink.gd")
const R: float = 35.0

var battle: Control
var views: Dictionary[String, BattleUnitView] = {}
var _bold: Font = Ink.font(true)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	for key: String in battle.hud.buttons:
		if not key.begins_with("unit/"):
			continue
		var v: BattleUnitView = views.get(key.get_slice("/", 1))
		if v == null or not v.hero.has_portrait():
			continue
		var acted: bool = battle.game.state.units[v.id].acted
		var r: Rect2 = battle.hud.buttons[key]["rect"]
		var c: Vector2 = r.position + Vector2(40, 43)
		draw_circle(c, R + 2.0, Ink.DARK, true, -1.0, true)
		draw_circle(c, R, v.hero.theme.lightened(0.16) if not acted else Color("3c475a"), true, -1.0, true)
		var uv: Rect2 = BattleFace.icon_uv(v.hero)
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for i: int in range(48):
			var d: Vector2 = Vector2.from_angle(TAU * float(i) / 48.0)
			pts.append(c + d * R)
			uvs.append(uv.position + (d * 0.5 + Vector2(0.5, 0.5)) * uv.size)
		draw_colored_polygon(pts, Color(0.52, 0.55, 0.64) if acted else Color.WHITE, uvs, v.hero.calm)
		draw_arc(c, R, 0.0, TAU, 48, Ink.MUTED if acted else Ink.BLUE, 2.5, true)
		var tag: Vector2 = c + Vector2(26, 25)
		draw_circle(tag, 13.0, Color("16324d"), true, -1.0, true)
		draw_arc(tag, 13.0, 0.0, TAU, 24, Ink.MUTED if acted else Ink.BLUE, 1.5, true)
		var symbol: String = battle.game.state.units[v.id].job.symbol
		draw_string(_bold, tag + Vector2(-13, 6.5), symbol, HORIZONTAL_ALIGNMENT_CENTER, 26, 17, Ink.LIGHT)
