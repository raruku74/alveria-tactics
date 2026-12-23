extends CanvasLayer
## Four touch targets in one quiet strip. Same actions as the keys 1, 2, L, S.
signal action(index: int)
const Title := preload("res://scripts/vfx_claude/title.gd")
const HEIGHT: float = 92.0
const GAP: float = 14.0
const ITEMS: Array[Array] = [
	["1", "ブリザード", "アルマ・遠距離", 372.0, Color("7accff")], ["2", "銀閃穿", "セリア・隣接", 320.0, Color("c3d2f5")],
	["L", "軽量", "Low-Spec", 208.0, Color("e9c98a")], ["S", "スロー", "× 0.35", 208.0, Color("e9c98a")],
]
var buttons: Array[Tile] = []


class Tile extends BaseButton:
	var item: Array
	var lit: bool
	var serif: SystemFont = Title.face(true)
	var sans: SystemFont = Title.face(false)

	func _draw() -> void:
		var tone: Color = item[4]
		var hot: bool = lit or is_pressed() or is_hovered()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.052, 0.125, 0.90) if not hot else Color(tone.darkened(0.72), 0.94))
		draw_rect(Rect2(0, 0, 4 if hot else 2, size.y), tone)
		draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Color(tone, 0.35), 1.0)
		draw_string(sans, Vector2(20, 58), item[0], HORIZONTAL_ALIGNMENT_CENTER, 30, 30, tone)
		draw_line(Vector2(64, 24), Vector2(64, size.y - 24), Color(tone, 0.35), 1.0)
		draw_string(serif, Vector2(82, 46), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Title.PAPER)
		draw_string(sans, Vector2(83, 74), item[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Title.PAPER, 0.62))


func _ready() -> void:
	layer = 24
	for i: int in ITEMS.size():
		var key: Tile = Tile.new()
		key.item = ITEMS[i]
		key.size = Vector2(ITEMS[i][3], HEIGHT)
		key.focus_mode = Control.FOCUS_NONE
		key.pressed.connect(action.emit.bind(i))
		add_child(key)
		buttons.append(key)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var x: float = -GAP
	for key: Tile in buttons:
		x += key.size.x + GAP
	x = (screen.x - x) * 0.5
	for key: Tile in buttons:
		key.position = Vector2(x, screen.y - HEIGHT - 38.0)
		x += key.size.x + GAP


func light(index: int, on: bool) -> void:
	buttons[index].lit = on
	buttons[index].queue_redraw()
