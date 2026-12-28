extends Control
const Strike := preload("mount_strike.gd")
const HUD := preload("hud.gd")
var demo := Strike.new()
var hud := HUD.new()
var world := SubViewport.new()
var mobile := OS.has_feature("mobile") or "--mobile-test" in OS.get_cmdline_user_args()
var manual := false


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var args := OS.get_cmdline_user_args()
	if "--verify" in args or "--bench" in args or "--capture" in args:
		# Windows may clamp the initial window to the work area, even borderless.
		get_window().size = Vector2i(1872, 864) if mobile else Vector2i(1920, 1080)
	if OS.has_feature("mobile"):
		Engine.max_fps = 60
		Input.emulate_mouse_from_touch = false
	world.own_world_3d = true
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(world)
	_quality()
	var screen := TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.texture = world.get_texture()
	var finish := ShaderMaterial.new()
	finish.shader = preload("finish.gdshader")
	screen.material = finish
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)
	_fit()
	world.add_child(demo)
	demo.build()
	add_child(hud)
	hud.build(demo, mobile)
	hud.command.connect(_command)
	if "--verify" in args or "--bench" in args or "--capture" in args:
		manual = true
		var runner: Node = load("res://scenes/mount_lab_codex/verify.gd").new()
		add_child(runner)
		runner.call_deferred("run", self, args)


func _fit() -> void:
	var limit := 900.0 if mobile else 1080.0
	world.size = Vector2i((size * minf(1.0, limit / maxf(1.0, size.y))).round()).max(Vector2i.ONE)


func _quality() -> void:
	world.msaa_3d = Viewport.MSAA_DISABLED if mobile or demo.low else Viewport.MSAA_2X
	world.positional_shadow_atlas_size = 1024 if demo.low else 2048
	RenderingServer.directional_shadow_atlas_set_size(world.positional_shadow_atlas_size, true)


func _command(key: Key) -> void:
	match key:
		KEY_SPACE: demo.begin(Strike.Mode.STRIKE)
		KEY_M: demo.begin(Strike.Mode.MOVE)
		KEY_R:
			demo.left = not demo.left
			demo.begin(Strike.Mode.IDLE)
		KEY_H:
			demo.elevation = 1 if demo.elevation == 0 else (-1 if demo.elevation == 1 else 0)
			demo.begin(Strike.Mode.IDLE)
		KEY_S: demo.slow = not demo.slow
		KEY_W:
			if demo.unit.flies:
				demo.assist = not demo.assist
				demo.advance(0.0)
		KEY_L:
			demo.low = not demo.low
			_quality()
			demo.set_light(demo.stage.dusk)
		KEY_D: demo.set_light(not demo.stage.dusk)
		KEY_C:
			if demo.unit.index == 0:
				demo.select(0, demo.unit.hero != "elias")
		_:
			if key >= KEY_1 and key <= KEY_6:
				demo.select(key - KEY_1)
	hud.queue_redraw()


func _process(delta: float) -> void:
	if not manual:
		demo.advance(delta)
		hud.refresh()
