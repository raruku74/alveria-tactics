extends Node
## Frame zero is play(). Every photo and clip samples the full, composited window
## after the draw, with no debug graphics, control dock or manual posing.
const Plate := preload("res://scenes/vfx_lab/batch_plate.gd")
const Reel := preload("res://scenes/vfx_lab/reel.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const Mount := preload("res://scripts/vfx/mount_profile.gd")
const Dock := preload("res://scenes/vfx_lab/controls.gd")
const MOVIE: Rect2i = Rect2i(160, 54, 1600, 900)
const CUTS: Dictionary = {
	&"sword_slash": [2, 0, "SWORD"],
	&"lance_thrust": [2, 0, "LANCE"],
	&"axe_cleave": [2, 0, "AXE"],
	&"bow_shot": [3, -5, "BOW"],
	&"shuriken_throw": [2, -4, "SHURIKEN"],
	&"brawl_combo": [1, 10, "COMBO  II"],
	&"lance_throw": [2, -4, "JAVELIN"],
	&"axe_throw": [2, -6, "HATCHET"],
	&"weapon_break": [2, 11, "BREAK"],
}

var _folder: String
var _lab: Node
var _player: Player
var _ok: bool = true
var _shots: Dictionary[int, Image] = {}
var _contact: int
var _animate: bool


func run(lab: Node, folder: String, animate: bool) -> void:
	_folder = folder
	_lab = lab
	_player = lab.player
	_animate = animate
	if DirAccess.make_dir_recursive_absolute(folder) != OK or DisplayServer.get_name() == "headless":
		push_error("Batch capture requires a graphics device and a writable capture directory")
		get_tree().quit(1)
		return
	_player.set_process(false)
	for i: int in 12:
		await RenderingServer.frame_post_draw
	var room: Image = get_viewport().get_texture().get_image()
	print("CAPTURE ", room.get_size(), " grid=", lab.room.get_viewport().size, " ", RenderingServer.get_video_adapter_name())
	if room.get_size() != Vector2i(1920, 1080) or lab.room.get_viewport().size != Vector2i(480, 270):
		push_error("Capture requires a 1920x1080 output and a 480x270 world")
		get_tree().quit(1)
		return
	_saved(room.save_png(folder.path_join("batch1_lab.png")), "batch1_lab")
	lab.dock.hide()
	await _weapons()
	await _mounts()
	await _quality()
	await _terrain()
	print("BATCH CAPTURE ", "PASS " if _ok else "FAIL ", folder)
	get_tree().quit(0 if _ok else 1)


func _saved(error: Error, item: String) -> void:
	if error != OK:
		_ok = false
		push_error("Could not write %s: %s" % [item, error_string(error)])
	else:
		print("  wrote ", item)


func _shoot(id: StringName, mount: StringName, tiles: int, rise: float, low: bool,
		marks: Array[int], reel: Reel = null, strip: Image = null) -> void:
	_shots.clear()
	_lab.configure(mount, tiles, rise)
	_player.low_spec = low
	_lab.fire(id)
	_contact = ceili(_player.contact * 60.0 - 0.00001)
	var count: int = ceili((_player.duration() + 0.17) * 60.0) if reel else _contact + int(marks.max()) + 1
	for i: int in count:
		await RenderingServer.frame_post_draw
		var movie: bool = reel != null and i % 2 == 0
		var offset: int = i - _contact
		if offset in marks or movie:
			var shot: Image = get_viewport().get_texture().get_image()
			if offset in marks:
				_shots[offset] = shot
			if movie:
				var pic: Image = shot.get_region(MOVIE)
				pic.resize(Plate.CLIP_SIZE.x, Plate.CLIP_SIZE.y - Plate.FOOT, Image.INTERPOLATE_LANCZOS)
				var video: Image = Image.create_empty(Plate.CLIP_SIZE.x, Plate.CLIP_SIZE.y, false, shot.get_format())
				video.blit_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), Vector2i.ZERO)
				strip.convert(shot.get_format())
				video.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, pic.get_height()))
				if not reel.push(video):
					push_error("Could not encode " + id)
					_ok = false
		if i == _contact and (_lab.attack_frame != 2 or not is_equal_approx(_player.local_time, _player.contact)):
			push_error("Contact drift in capture " + id)
			_ok = false
		_player.advance(1.0 / 60.0)
	_player.cancel()


func _weapons() -> void:
	var sheet: Plate = Plate.new()
	sheet.setup("01    /    WEAPONS", "通常攻撃・投擲・ブレイク", "270p  PixelGrid     /     60 fps     /     歩兵", 3, 3)
	var reel: Reel = Reel.new(Plate.CLIP_SIZE, 30.0, 0.68) if _animate else null
	var i: int = 0
	for id: StringName in _lab.BATCH:
		i += 1
		var cue: Resource = Player.CATALOG.effects[id]
		var tiles: int = CUTS[id][0]
		var offset: int = CUTS[id][1]
		var tag: String = CUTS[id][2]
		var strip: Image
		if reel:
			strip = await Plate.new().strip(self, i, cue.title, tag, cue.accent)
		await _shoot(id, &"infantry", tiles, 0.0, false, [offset], reel, strip)
		var crop: Rect2i = Rect2i(328, 105, 1264, 790)
		if tiles == 1:
			crop = Rect2i(488, 284, 944, 590)
		if tiles == 3:
			crop = Rect2i(224, 92, 1472, 920)
		if id == &"weapon_break":
			crop = Rect2i(352, 4, 1472, 920)
		sheet.add_frame(_shots[offset], crop, cue.title, tag, cue.accent, _contact + offset)
	_saved(await sheet.save(self, _folder.path_join("batch1_weapons.png")), "batch1_weapons.png")
	if reel:
		_saved(reel.save(_folder.path_join("batch1_weapons.webp")), "batch1_weapons.webp")


func _mounts() -> void:
	var sheet: Plate = Plate.new()
	sheet.setup("02    /    MOUNTS", "兵種別の踏み込みと軌道", "槍の予備動作   /   槍の命中   /   斧の命中      ・      距離 2", 3, 4)
	var reel: Reel = Reel.new(Plate.CLIP_SIZE, 30.0, 0.68) if _animate else null
	var accents: Array[Color] = [Color("efd99a"), Color("fbb67b"), Color("a2f7ff"), Color("ff926a")]
	for i: int in Mount.TYPES.size():
		var profile: StringName = Mount.TYPES[i]
		var name_jp: String = Dock.MOUNTS[i]
		var strip: Image
		if reel:
			strip = await Plate.new().strip(self, i + 1, name_jp + "   /   槍突", profile.to_upper(), accents[i])
		var crop: Rect2i = Rect2i(228, 16, 1472, 920)
		await _shoot(&"lance_thrust", profile, 2, 0.0, false, [-7, 0], reel, strip)
		sheet.add_frame(_shots[-7], crop, name_jp, "APPROACH", accents[i], _contact - 7)
		sheet.add_frame(_shots[0], crop, name_jp, "LANCE", accents[i], _contact)
		await _shoot(&"axe_cleave", profile, 2, 0.0, false, [0])
		sheet.add_frame(_shots[0], crop, name_jp, "AXE", accents[i], _contact)
	_saved(await sheet.save(self, _folder.path_join("batch1_mounts.png")), "batch1_mounts.png")
	if reel:
		_saved(reel.save(_folder.path_join("batch1_mounts.webp")), "batch1_mounts.webp")


func _quality() -> void:
	var sheet: Plate = Plate.new()
	var gpu: String = RenderingServer.get_video_adapter_name().trim_prefix("NVIDIA ")
	sheet.setup("03    /    QUALITY", "通常画質 と Low-Spec", gpu + "    /    1920 × 1080    /    480 × 270", 2, 4)
	for row: Array in [[&"shuriken_throw", 1, -4], [&"lance_thrust", 2, 0], [&"axe_cleave", 3, 7], [&"weapon_break", 0, 11]]:
		var id: StringName = row[0]
		var idx: int = row[1]
		var frame: int = row[2]
		var cue: Resource = Player.CATALOG.effects[id]
		var detail: String = cue.title + ("  ・  " + Dock.MOUNTS[idx] if id != &"weapon_break" else "")
		var crop: Rect2i = Rect2i(195, 37, 1530, 882)
		for low: bool in [false, true]:
			await _shoot(id, Mount.TYPES[idx], 2, 0.0, low, [frame])
			sheet.add_frame(_shots[frame], crop, "Low-Spec" if low else "通常", detail, cue.accent, _contact + frame)
	_saved(await sheet.save(self, _folder.path_join("batch1_quality.png")), "batch1_quality.png")


func _terrain() -> void:
	var sheet: Plate = Plate.new()
	sheet.setup("04    /    ELEVATION", "高低差と飛翔", "左  上り     /     右  下り        ・        1 マス  =  1 m", 2, 3)
	for row: Array in [[&"lance_throw", 0, 1, -4], [&"axe_throw", 1, 2, -6], [&"bow_shot", 3, 4, -5]]:
		var id: StringName = row[0]
		var cue: Resource = Player.CATALOG.effects[id]
		var idx: int = row[1]
		var tiles: int = row[2]
		var frame: int = row[3]
		var crop: Rect2i = Rect2i(195, 46, 1530, 882)
		if tiles == 4:
			crop = Rect2i(25, 1, 1870, 1078)
		for rise: float in [1.0, -1.0]:
			await _shoot(id, Mount.TYPES[idx], tiles, rise, false, [frame])
			var label: String = "%s    %s" % [cue.title, Dock.MOUNTS[idx]]
			var detail: String = "距離  %d    /    %+.1f m" % [tiles, rise]
			sheet.add_frame(_shots[frame], crop, label, detail, cue.accent, _contact + frame)
	_saved(await sheet.save(self, _folder.path_join("batch1_elevation.png")), "batch1_elevation.png")
