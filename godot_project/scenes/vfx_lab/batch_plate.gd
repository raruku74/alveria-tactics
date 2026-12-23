extends Control
## Only crop and scale the actual display readbacks. All labels sit outside the game image.
const Art := preload("res://scripts/vfx/skill_banner.gd")
const BG: Color = Color("090d1b")
const PANEL: Color = Color("141a30")
const BRASS: Color = Color("756047")
const MUTE: Color = Color("afbad5")
const MARGIN: int = 40
const GAP: int = 20
const TOP: int = 162
const CAPTION: int = 60
const CLIP_SIZE: Vector2i = Vector2i(480, 310)
const FOOT: int = 40

var _serif: SystemFont = Art.typeface(true)
var _detail: SystemFont = Art.typeface(false)
var _section: String
var _title: String
var _note: String
var _columns: int
var _cell: Vector2i
var _frames: Array[Dictionary] = []
var _accent: Color


func setup(section: String, title: String, note: String, columns: int, rows: int) -> void:
	_section = section
	_title = title
	_note = note
	_columns = columns
	_cell = Vector2i(560, 350) if columns == 3 else Vector2i(850, 490)
	size = Vector2(1800, TOP + rows * (_cell.y + CAPTION + GAP) + 15)


func add_frame(shot: Image, crop: Rect2i, label: String, detail: String, accent: Color, frame: int) -> void:
	var picture: Image = shot.get_region(crop)
	picture.resize(_cell.x, _cell.y, Image.INTERPOLATE_LANCZOS)
	_frames.append({"picture": ImageTexture.create_from_image(picture), "label": label,
		"detail": detail, "accent": accent, "frame": frame})


func strip(host: Node, index: int, title: String, detail: String, accent: Color) -> Image:
	_title = title
	_note = detail
	_section = "%02d" % index
	_accent = accent
	size = Vector2(CLIP_SIZE.x, FOOT)
	return await _render(host)


func save(host: Node, path: String) -> Error:
	var frame: Image = await _render(host)
	return frame.save_png(path)


func _render(host: Node) -> Image:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(size)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	vp.add_child(self)
	queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = vp.get_texture().get_image()
	vp.queue_free()
	return image


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if _columns == 0:
		draw_rect(Rect2(0, 0, 6, FOOT), _accent)
		draw_string(_detail, Vector2(16, 27), _section, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, _accent)
		draw_string(_serif, Vector2(59, 28), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Art.PAPER)
		draw_string(_detail, Vector2(0, 26), _note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 15, 16, _accent)
		return
	var heading: String = "A L V E R I A    T A C T I C S      /      V F X     L A B      /      B A T C H     01"
	draw_string(_detail, Vector2(MARGIN, 45), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Art.GOLD)
	draw_string(_serif, Vector2(MARGIN - 1, 111), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 49, Art.PAPER)
	draw_string(_detail, Vector2(0, 50), _section, HORIZONTAL_ALIGNMENT_RIGHT, size.x - MARGIN, 28, Art.GOLD)
	draw_string(_detail, Vector2(0, 108), _note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - MARGIN, 25, MUTE)
	draw_line(Vector2(MARGIN, 137), Vector2(size.x-MARGIN,137), BRASS, 2.0)
	Art.diamond(self, Vector2(size.x * 0.5,137), Vector2(16,5), Art.GOLD)
	for i: int in _frames.size():
		var item: Dictionary = _frames[i]
		var x: int = MARGIN + (i % _columns) * (_cell.x + GAP)
		var y: int = TOP + (i / _columns) * (_cell.y + CAPTION + GAP)
		var box: Rect2 = Rect2(x, y, _cell.x, _cell.y + CAPTION)
		draw_rect(box, PANEL)
		draw_rect(Rect2(x, y, 5, CAPTION), item.accent)
		draw_string(_serif, Vector2(x + 21, y + 40), item.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Art.PAPER)
		var tag: String = "%s     /     F%02d" % [item.detail, item.frame]
		draw_string(_detail, Vector2(x, y + 39), tag, HORIZONTAL_ALIGNMENT_RIGHT, _cell.x - 17, 22, item.accent)
		draw_texture(item.picture, Vector2(x, y + CAPTION))
		draw_rect(box, BRASS, false, 1.0)
