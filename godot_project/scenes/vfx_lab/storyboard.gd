extends Control
## Typeset contact sheets from actual frame_post_draw readbacks. No repainting of the world.
const Art := preload("res://scripts/vfx/skill_banner.gd")
const DARK: Color = Color("0a0e1d")
const PALE: Color = Color("d2d8e8")
const TRIM: Color = Color("675333")
const MARGIN: int = 36
const WIDTH: int = 1632
const SMALL: int = 800
var _serif: SystemFont = Art.typeface(true)
var _body: SystemFont = Art.typeface(false)
var _title: String
var _accent: Color
var _inscription: String
var _shots: Array[Dictionary] = []


func setup(heading: String, note: String, tone: Color, height: int) -> void:
	size = Vector2(WIDTH + 2 * MARGIN, height)
	_title = heading
	_accent = tone
	_inscription = note


func photo(frame: Image, x: int, y: int, label: String, when: int, wide: bool = false) -> void:
	var box: Rect2 = Rect2(x + MARGIN, y + 49, WIDTH if wide else SMALL, 918 if wide else 450)
	var picture: Image = frame.duplicate() as Image
	picture.resize(int(box.size.x), int(box.size.y), Image.INTERPOLATE_LANCZOS)
	_shots.append({"tex": ImageTexture.create_from_image(picture), "box": box, "label": label, "when": when})


func output(host: Node, file: String) -> Error:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(size)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	vp.add_child(self)
	queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Error = vp.get_texture().get_image().save_png(file)
	vp.queue_free()
	return result


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)
	draw_rect(Rect2(MARGIN, 32, 5, 60), _accent)
	draw_string(_serif, Vector2(63, 78), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 47, Art.PAPER)
	draw_string(_body, Vector2(0, 74), _inscription, HORIZONTAL_ALIGNMENT_RIGHT, size.x - MARGIN, 24, _accent)
	draw_line(Vector2(MARGIN, 118), Vector2(size.x - MARGIN, 118), TRIM, 2.0)
	for shot: Dictionary in _shots:
		var box: Rect2 = shot.box
		var tag: String = "F%03d    %4d ms" % [shot.when, roundi(int(shot.when) * 1000.0 / 60.0)]
		draw_string(_serif, box.position - Vector2(0, 14), shot.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PALE)
		draw_string(_body, box.position - Vector2(0, 16), tag, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, 22, _accent)
		draw_texture_rect(shot.tex, box, false)
		draw_rect(box.grow(1.0), TRIM, false, 2.0)
