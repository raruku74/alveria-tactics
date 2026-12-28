extends Node

## Galaxy S26 Ultra 3-in-1 Real-Device Benchmark & Inspection Launcher
## Cleanly mounts one heavy scene at a time (freeing previous VRAM before loading next)
## and provides a safe-area-aware floating HUD pill with live FPS / frame-time / GPU readout.

const SCENES: Array[Dictionary] = [
	{
		"id": "valgant",
		"title": "① ヴァルガント「鉄壁の西門」 1080p 原寸HD-2D",
		"sub": "20×26・4段巨大城塞 ／ 跳ね橋(G)・溶鉄鋳込み(M)・自動断面(H)・軽量(L)",
		"path": "res://scenes/biome_02_valgant_hd2d_claude/biome_02_valgant_hd2d_claude.tscn",
		"accent": Color(0.86, 0.48, 0.24),
	},
	{
		"id": "mizunagi",
		"title": "② 瑞凪自治領「潮待ちの鳥居道」 1080p 原寸HD-2D",
		"sub": "28×16・7.8m海の大鳥居 ／ 潮の満ち引き(G)・提灯の海面反射・軽量(L)",
		"path": "res://scenes/biome_10_mizunagi_hd2d_duet/biome_10_mizunagi_hd2d_duet.tscn",
		"accent": Color(0.24, 0.66, 0.80),
	},
	{
		"id": "ui",
		"title": "③ 共通UIスイート 4画面（戦闘・32人拠点・会話・古地図）",
		"sub": "FEエンゲージ式予測＆タイムライン・蒼炎風32人ロスター・バスト会話・古地図",
		"path": "res://scenes/ui_showcase_claude/ui_showcase_claude.tscn",
		"accent": Color(0.78, 0.65, 0.34),
	},
]

const QUALITY_PRESETS: Array[Dictionary] = [
	{"lines": 1080, "label": "高画質 1080p", "desc": "最高精細 (2340×1080)"},
	{"lines": 900, "label": "標準 900p（おすすめ）", "desc": "Retina 312PPI・発熱減 (1950×900)"},
	{"lines": 720, "label": "省電力 720p", "desc": "長時間プレイ向け・低温 (1560×720)"},
]

var _holder: Node = Node.new()
var _current: Node = null
var _current_id: String = ""
var _loading: bool = false
var _target_lines: int = 900
var _quality_btns: Dictionary = {}

var _layer: CanvasLayer = CanvasLayer.new()
var _menu_root: Control = Control.new()
var _loading_overlay: Control = Control.new()
var _loading_label: Label = Label.new()

var _pill: PanelContainer = PanelContainer.new()
var _pill_fps: Label = Label.new()
var _pill_btn: Button = Button.new()
var _sys_font: SystemFont = SystemFont.new()

var _frame_ms_avg: float = 16.6
var _frame_ms_max: float = 0.0
var _sample_accum: float = 0.0
var _sample_frames: int = 0
var _hud_timer: float = 0.0
var _info_label: Label = Label.new()


func _ready() -> void:
	_sys_font.font_names = PackedStringArray([
		"Noto Sans CJK JP",
		"Noto Sans JP",
		"BIZ UDPGothic",
		"Yu Gothic UI",
		"Meiryo",
		"Roboto",
		"sans-serif",
	])
	_sys_font.multichannel_signed_distance_field = false

	_holder.name = "ActiveSceneHolder"
	add_child(_holder)

	_layer.name = "LauncherOverlay"
	_layer.layer = 100
	add_child(_layer)

	_build_menu()
	_build_pill()
	_build_loading()

	if "--mobile-test" in OS.get_cmdline_user_args() or "--mobile-test" in OS.get_cmdline_args():
		Engine.set_meta("alveria_force_mobile", true)
	_set_quality(900)

	get_window().size_changed.connect(_layout_safe_area)
	_update_info_label(60)
	_layout_safe_area()
	_show_menu()


func _exit_tree() -> void:
	if Engine.has_meta("alveria_mobile_3d_lines"):
		Engine.remove_meta("alveria_mobile_3d_lines")
	if Engine.has_meta("alveria_force_mobile"):
		Engine.remove_meta("alveria_force_mobile")


func _set_quality(lines: int) -> void:
	_target_lines = lines
	Engine.set_meta("alveria_mobile_3d_lines", lines)
	for k: int in _quality_btns:
		var b: Button = _quality_btns[k]
		var on: bool = k == lines
		var border: Color = Color(0.95, 0.80, 0.42) if on else Color(0.36, 0.44, 0.58)
		var bg: Color = Color(0.24, 0.28, 0.42, 1.0) if on else Color(0.09, 0.12, 0.20, 0.92)
		b.add_theme_stylebox_override("normal", _style_box(bg, border, 3 if on else 2, 10, 16, 10))
		b.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.08), border.lightened(0.15), 3 if on else 2, 10, 16, 10))
		b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80) if on else Color(0.75, 0.80, 0.88))
	_update_info_label(60)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _current != null and not _loading:
			_return_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1 or (event.keycode == KEY_ESCAPE and _current != null and _current_id != "ui"):
			if not _loading:
				_return_to_menu()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var ms: float = delta * 1000.0
	_sample_accum += ms
	_sample_frames += 1
	_frame_ms_max = maxf(_frame_ms_max, ms)
	_hud_timer += delta
	if _hud_timer >= 0.4:
		if _sample_frames > 0:
			_frame_ms_avg = _sample_accum / float(_sample_frames)
		var fps: int = int(round(1000.0 / maxf(_frame_ms_avg, 0.1)))
		_pill_fps.text = "%d FPS  %.1fms (max %.0f)" % [fps, _frame_ms_avg, _frame_ms_max]
		_layout_safe_area()
		_update_info_label(fps)
		_sample_accum = 0.0
		_sample_frames = 0
		_frame_ms_max = 0.0
		_hud_timer = 0.0


func _update_info_label(fps: int) -> void:
	var ws: Vector2i = DisplayServer.window_get_size()
	var gpu: String = RenderingServer.get_video_adapter_name()
	if gpu.is_empty():
		gpu = OS.get_name()
	_info_label.text = "端末: %s  |  画面: %d×%d  |  3D設定: %dp (UIは常に原寸)  |  GPU: %s  |  %d FPS" % [
		OS.get_name(), ws.x, ws.y, _target_lines, gpu, fps
	]


func _style_box(bg: Color, border: Color, bw: int = 2, radius: int = 10, pad_x: int = 18, pad_y: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_menu() -> void:
	_menu_root.name = "MenuRoot"
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_menu_root)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.055, 0.075, 0.125, 1.0)
	_menu_root.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.add_child(center)

	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(1240, 0)
	frame.add_theme_stylebox_override("panel", _style_box(
		Color(0.085, 0.115, 0.185, 0.96),
		Color(0.76, 0.63, 0.36, 0.85),
		2, 16, 40, 32
	))
	center.add_child(frame)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	frame.add_child(vbox)

	var title: Label = Label.new()
	title.text = "ALVERIA TACTICS  —  Galaxy S26 Ultra 実機検証ランチャー v2"
	title.add_theme_font_override("font", _sys_font)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62))
	vbox.add_child(title)

	_info_label.add_theme_font_override("font", _sys_font)
	_info_label.add_theme_font_size_override("font_size", 20)
	_info_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.90))
	vbox.add_child(_info_label)

	var qrow: HBoxContainer = HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 14)
	vbox.add_child(qrow)
	var qlbl: Label = Label.new()
	qlbl.text = "3D解像度:"
	qlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qlbl.add_theme_font_override("font", _sys_font)
	qlbl.add_theme_font_size_override("font_size", 22)
	qlbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.66))
	qrow.add_child(qlbl)
	for q: Dictionary in QUALITY_PRESETS:
		var qb: Button = Button.new()
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 62)
		qb.add_theme_font_override("font", _sys_font)
		qb.add_theme_font_size_override("font_size", 21)
		qb.text = "%s\n%s" % [q["label"], q["desc"]]
		var lines_val: int = q["lines"]
		qb.pressed.connect(func() -> void: _set_quality(lines_val))
		qrow.add_child(qb)
		_quality_btns[lines_val] = qb

	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)

	for item: Dictionary in SCENES:
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(1140, 128)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var accent: Color = item["accent"]
		btn.add_theme_stylebox_override("normal", _style_box(Color(0.11, 0.15, 0.24, 0.95), accent, 3, 12, 28, 18))
		btn.add_theme_stylebox_override("hover", _style_box(Color(0.16, 0.21, 0.33, 0.98), accent.lightened(0.25), 3, 12, 28, 18))
		btn.add_theme_stylebox_override("pressed", _style_box(Color(0.22, 0.27, 0.40, 1.0), Color(0.98, 0.88, 0.60), 3, 12, 28, 18))
		btn.add_theme_font_override("font", _sys_font)
		btn.add_theme_font_size_override("font_size", 28)
		btn.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90))
		btn.text = "%s\n%s" % [item["title"], item["sub"]]
		var target_id: String = item["id"]
		var target_path: String = item["path"]
		btn.pressed.connect(func() -> void: _launch_scene(target_id, target_path))
		vbox.add_child(btn)

	var hint: Label = Label.new()
	hint.text = "※ シーン起動後は画面上部の [◀ メニュー] ボタン（またはAndroidの戻る操作）でいつでも切り替えられます。重い場合は各画面の [軽量モード] を試してください。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_override("font", _sys_font)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.66, 0.72, 0.82))
	vbox.add_child(hint)


func _build_pill() -> void:
	_pill.name = "FloatingPill"
	_pill.add_theme_stylebox_override("panel", _style_box(
		Color(0.06, 0.085, 0.145, 0.86),
		Color(0.76, 0.63, 0.36, 0.90),
		2, 10, 12, 8
	))
	_layer.add_child(_pill)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_pill.add_child(hbox)

	_pill_btn.text = "◀ メニュー"
	_pill_btn.custom_minimum_size = Vector2(150, 56)
	_pill_btn.add_theme_font_override("font", _sys_font)
	_pill_btn.add_theme_font_size_override("font_size", 22)
	_pill_btn.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_pill_btn.add_theme_stylebox_override("normal", _style_box(Color(0.16, 0.21, 0.34, 0.95), Color(0.84, 0.70, 0.40), 2, 8, 14, 8))
	_pill_btn.add_theme_stylebox_override("pressed", _style_box(Color(0.28, 0.32, 0.46, 1.0), Color(1.0, 0.92, 0.68), 2, 8, 14, 8))
	_pill_btn.pressed.connect(_return_to_menu)
	hbox.add_child(_pill_btn)

	_pill_fps.text = "60 FPS  16.6ms (max 17)"
	_pill_fps.custom_minimum_size = Vector2(280, 0)
	_pill_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill_fps.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pill_fps.add_theme_font_override("font", _sys_font)
	_pill_fps.add_theme_font_size_override("font_size", 22)
	_pill_fps.add_theme_color_override("font_color", Color(0.68, 0.95, 0.72))
	hbox.add_child(_pill_fps)


func _build_loading() -> void:
	_loading_overlay.name = "LoadingOverlay"
	_loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.visible = false
	_layer.add_child(_loading_overlay)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.055, 0.095, 0.94)
	_loading_overlay.add_child(bg)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(cc)

	_loading_label.text = "読み込み中..."
	_loading_label.add_theme_font_override("font", _sys_font)
	_loading_label.add_theme_font_size_override("font_size", 36)
	_loading_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62))
	cc.add_child(_loading_label)


func _layout_safe_area() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var win: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var right_inset: float = 20.0
	var top_inset: float = 16.0
	if win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx: float = vp.x / float(win.x)
		var sy: float = vp.y / float(win.y)
		right_inset = maxf(20.0, float(win.x - (safe.position.x + safe.size.x)) * sx + 14.0)
		top_inset = maxf(16.0, float(safe.position.y) * sy + 12.0)
	_pill.reset_size()
	var ps: Vector2 = _pill.get_combined_minimum_size()
	var y_pos: float = top_inset
	if _current_id == "ui" and _current != null and str(_current.get("current")) == "battle":
		y_pos = 126.0
	_pill.position = Vector2(vp.x - ps.x - right_inset, y_pos)


func _show_menu() -> void:
	_menu_root.visible = true
	_pill.visible = false
	_loading_overlay.visible = false


func _return_to_menu() -> void:
	if _loading:
		return
	_loading = true
	if _current != null:
		_current.queue_free()
		_current = null
	_current_id = ""
	await get_tree().process_frame
	await get_tree().process_frame
	_loading = false
	_show_menu()


func _launch_scene(id: String, path: String) -> void:
	if _loading:
		return
	_loading = true
	_loading_label.text = "読み込み中... (%s)" % id
	_loading_overlay.visible = true
	_menu_root.visible = false
	await get_tree().process_frame

	if _current != null:
		_current.queue_free()
		_current = null
		await get_tree().process_frame
		await get_tree().process_frame

	var packed: Resource = ResourceLoader.load(path)
	if packed is PackedScene:
		var inst: Node = (packed as PackedScene).instantiate()
		if inst == null or inst.get_script() == null:
			if inst != null:
				inst.queue_free()
			_loading_label.text = "スクリプト読み込み失敗: " + path
			await get_tree().create_timer(2.5).timeout
			_show_menu()
		else:
			_current = inst
			_current_id = id
			_holder.add_child(_current)
			_pill.visible = true
			_loading_overlay.visible = false
			_layout_safe_area()
	else:
		_loading_label.text = "読み込み失敗: " + path
		await get_tree().create_timer(2.0).timeout
		_show_menu()
	_loading = false
