extends Node
## Camera crew: stills and frame-by-frame film of the running scene. Only created by command-line arguments.
##   --still=<dir> [--views=a,b]     board, selection, forecast, menus
##   --film=<dir> --takes=a,b        every frame of staged blows (run with --fixed-fps 30)

const Actor := preload("res://scenes/ch01_playable_hd2d/field/play/actor.gd")

var scene: Node3D
var out: String = ""
var args: Dictionary = {}
var _n: int = 0
var _rolling: String = ""
var _every: int = 1


static func wanted() -> Dictionary:
	var found: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			found[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	return found


## A title bar would steal a few lines from the picture: --size=1920x1080 gives exactly that many pixels.
static func frameless(with: Dictionary) -> void:
	if with.has("size"):
		var s: PackedStringArray = str(with["size"]).split("x")
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(int(s[0]), int(s[1])))
		DisplayServer.window_set_position(Vector2i.ZERO)


func _ready() -> void:
	args = wanted()
	frameless(args)
	if args.has("still"):
		out = args["still"]
		_stills.call_deferred()
	elif args.has("film"):
		out = args["film"]
		_film.call_deferred()


func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])


func _sit(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _stills() -> void:
	var all: Dictionary = {
		"over": {"at": Vector3(8.5, 0.8, 6.4), "ppm": 20.0, "yaw": -30.0, "pitch": 36.0},
		"play": {"at": Vector3(8.2, 0.8, 9.0), "ppm": 38.0, "yaw": -30.0, "pitch": 36.0},
		"altar": {"at": Vector3(8.5, 1.7, 2.8), "ppm": 40.0, "yaw": -30.0, "pitch": 36.0},
		"close": {"at": Vector3(8.2, 0.6, 12.2), "ppm": 62.0, "yaw": -30.0, "pitch": 36.0},
		"west": {"at": Vector3(4.0, 0.2, 10.0), "ppm": 44.0, "yaw": -30.0, "pitch": 36.0},
		"east": {"at": Vector3(12.0, 0.2, 8.6), "ppm": 44.0, "yaw": -30.0, "pitch": 36.0},
		"statue": {"at": Vector3(8.6, 5.2, 0.5), "ppm": 24.0, "yaw": -14.0, "pitch": 6.0},
	}
	scene.apply_options()
	var list: PackedStringArray = str(args.get("views", "over,play,altar,close")).split(",")
	if args.has("hour"):
		scene.stage.set_hour(float(args["hour"]))
	for v: String in list:
		if all.has(v):
			scene.hud.cinema = 0.0 if args.has("plates") else 1.0
			scene._tour = v == "statue" or args.has("bare")      # sightseeing: no life bars
			scene.stage.eye.frame(all[v], true)
			await _sit(0.6)
			await _snap(v)
			continue
		scene.hud.cinema = 0.0
		scene._tour = v == "title"
		scene.hud.open("")
		scene.selection.reset()
		scene.stage.eye.look(scene.HOME, scene.HOME_PPM, true)
		match v:
			"home":
				scene._refresh()
			"select":
				scene.pick_tile(Vector2i(7, 12))
			"danger":
				scene.handle_command("danger")
			"forecast", "art":
				_place("protag_sword", Vector2i(8, 9))
				scene.pick_tile(Vector2i(8, 9))
				await _sit(0.1)
				scene.pick_tile(Vector2i(7, 8))
				await _sit(0.1)
				if v == "art":
					scene.handle_command("art/heavy_slash")
			"enemy":
				scene.pick_tile(Vector2i(8, 5))
			"guide", "end", "rewind":
				scene.hud.open(v)
			"phase":
				scene.hud.phase_card(false, 2)
				await _sit(0.5)
			"title":
				scene.hud.cinema = 1.0
				scene.stage.eye.frame({"at": Vector3(8.6, 5.4, 0.4), "ppm": 25.0, "yaw": -16.0, "pitch": 5.0}, true)
				scene.hud.title_card()
				await _sit(2.0)
			"victory", "defeat":
				scene.game.state.result = v
				if v == "victory":
					scene.stage.eye.frame(scene.director.ALTAR, true)
					for a: Node3D in scene.actors.values():
						if a.team == "enemy":
							a.visible = false
							a.alive = false
					_place("protag_sword", Vector2i(8, 2))
					_place("ally_lance", Vector2i(6, 3))
					_place("ally_cleric", Vector2i(10, 2))
				await _sit(1.2)
		await _sit(0.9 if not v in ["phase", "title"] else 0.05)
		await _snap(v)
		if v == "danger":
			scene.handle_command("danger")
	print("[STILLS] fps %d, draws %d" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## Moves a unit in the model, for pictures only.
func _place(id: String, t: Vector2i) -> void:
	scene.game.state.units[id].pos = t
	(scene.actors[id] as Actor).sync(scene.game.state.units[id].snapshot(), scene.ground, str(scene.game.state.units[id].weapon().get("family", "")))


func _process(_delta: float) -> void:
	if _rolling == "":
		return
	_n += 1
	if _n % _every == 0:
		var img: Image = get_viewport().get_texture().get_image()
		if not args.has("full"):
			img.resize(960, roundi(960.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/%s_%04d.jpg" % [out, _rolling, _n], 0.92)


func _film() -> void:
	_every = int(args.get("every", "2"))
	for take: String in str(args.get("takes", "slash")).split(","):
		scene._start(false)
		scene.stage.eye.look(scene.HOME, scene.HOME_PPM, true)
		if args.has("hour"):
			scene.stage.set_hour(float(args["hour"]))
		await _sit(0.2)
		var events: Array = _take(take)
		if take == "opening":
			_rolling = take
			_n = 0
			scene._opening()
			await scene.opening_done
			await _sit(1.2)
		elif not events.is_empty():
			await _sit(0.2)
			_rolling = take
			_n = 0
			scene.director.push(scene.game.state.snapshot(), events)
			await scene.director.idle
			await _sit(0.3)
		_rolling = ""
		print("[FILM] %s %d frames" % [take, _n])
	get_tree().quit()


func _blow(a: String, b: String, item: String, more: Dictionary = {}) -> Dictionary:
	var hp: int = scene.game.state.units[b].hp
	var e: Dictionary = {"kind": "strike", "unit": a, "target": b, "item": item, "art": "", "follow": false, "hit": true, "critical": false, "amount": 11, "break": "", "shields": scene.game.state.units[b].shields, "hp": hp - 11, "rn": 0}
	e.merge(more, true)
	return e


func _take(take: String) -> Array:
	match take:
		"walk":
			return [{"kind": "move", "unit": "protag_sword", "to": Vector2i(8, 9)}]
		"slash":
			_place("protag_sword", Vector2i(7, 9))
			return [_blow("protag_sword", "e_a1_axe", "iron_sword", {"break": "break"}), {"kind": "lost", "unit": "e_a1_axe"}]
		"art":
			_place("protag_sword", Vector2i(8, 8))
			return [_blow("protag_sword", "e_a1_axe", "iron_sword", {"art": "heavy_slash", "amount": 19})]
		"crit":
			_place("ally_lance", Vector2i(8, 8))
			return [_blow("ally_lance", "e_a1_axe", "iron_lance", {"critical": true, "amount": 27})]
		"critsword":
			_place("protag_sword", Vector2i(8, 8))
			return [_blow("protag_sword", "e_a1_axe", "iron_sword", {"critical": true, "amount": 27})]
		"axe":
			_place("ally_armor_axe", Vector2i(10, 8))
			return [_blow("ally_armor_axe", "e_a2_sword", "iron_axe"), _blow("e_a2_sword", "ally_armor_axe", "iron_sword", {"hit": false, "amount": 0, "hp": 35})]
		"bow":
			_place("ally_archer", Vector2i(9, 9))
			return [_blow("ally_archer", "e_a1_axe", "iron_bow", {"art": "aim"})]
		"fire":
			_place("ally_mage", Vector2i(8, 9))
			return [_blow("ally_mage", "e_a1_axe", "fire_tome", {"amount": 14})]
		"wind":
			_place("ally_mage", Vector2i(8, 9))
			return [_blow("ally_mage", "e_a1_axe", "wind_tome", {"amount": 14})]
		"thunder":
			_place("ally_mage", Vector2i(9, 10))
			return [_blow("ally_mage", "e_a2_sword", "thunder_tome", {"amount": 14})]
		"heal":
			return [{"kind": "heal", "unit": "ally_cleric", "target": "protag_sword", "amount": 12}]
		"foe":
			_place("e_a3_lance", Vector2i(8, 11))
			return [_blow("e_a3_lance", "protag_sword", "iron_lance", {"amount": 9}), _blow("protag_sword", "e_a3_lance", "iron_sword", {"amount": 12})]
		"telegraph":
			return [{"kind": "telegraph", "unit": "ch01_boss", "area": [Vector2i(7, 2), Vector2i(8, 2), Vector2i(9, 2)], "due": 2}]
		"ultimate":
			_place("protag_sword", Vector2i(8, 2))
			_place("ally_lance", Vector2i(7, 2))
			return [{"kind": "ultimate", "unit": "ch01_boss", "area": [Vector2i(7, 2), Vector2i(8, 2), Vector2i(9, 2)]}, _blow("ch01_boss", "protag_sword", "steel_axe", {"amount": 21, "hp": 9}), _blow("ch01_boss", "ally_lance", "steel_axe", {"amount": 19, "hp": 10})]
		"finale":
			_place("protag_sword", Vector2i(8, 2))
			scene.game.state.result = "victory"
			return [_blow("protag_sword", "ch01_boss", "iron_sword", {"critical": true, "amount": 30, "hp": 0, "break": "shield_break", "shields": 0}), {"kind": "lost", "unit": "ch01_boss"}]
	return []
