extends SceneTree
## Turns the buffers of tools/bake.py into resources, so the stage needs no import step and exports as it is.
## godot --headless --path <project> --script res://scenes/biome_08_altan_hd2d_duet/tools/pack.gd -- <bake_dir> [--skip-maps] [--units=<folder with the project's sprites>]

const HOME: String = "res://scenes/biome_08_altan_hd2d_duet/"
var dir: String


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	dir = args[0].trim_suffix("/") + "/"
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "index.json"))
	var out: Array = []
	var beasts: Dictionary = {}                                 # horses and sheep, one mesh each
	for rec: Dictionary in index["meshes"]:
		if rec["group"] == "beast":
			beasts[str(rec["name"]).trim_prefix("beast_")] = _read(rec)["mesh"]
		else:
			out.append(_read(rec))
	var pen: Resource = Resource.new()
	pen.set_meta("beasts", beasts)
	_save(pen, "beasts")
	var grass: Resource = Resource.new()
	grass.set_meta("plumes", FileAccess.get_file_as_bytes(dir + "plumes.f32").to_float32_array())
	_save(grass, "plumes")
	var pack: Resource = Resource.new()
	pack.set_meta("meshes", out)
	pack.set_meta("bodies", _bodies("body_", index["bodies"]))
	_save(pack, "town")
	if not args.has("--skip-maps"):
		_maps()
	if FileAccess.file_exists(dir + "parts.json"):            # single pieces for other maps, see parts.py and stage/kit.gd
		var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "parts.json"))
		for id: String in parts:
			parts[id]["meshes"] = (parts[id]["meshes"] as Array).map(_read)
			parts[id]["bodies"] = _bodies("part_%s_body_" % id, parts[id]["bodies"])
		var shelf: Resource = Resource.new()
		shelf.set_meta("parts", parts)
		_save(shelf, "parts")
	for id: String in ["floorlight", "probe_all", "probe_side"]:
		var size: Array = index["probe" if id.begins_with("probe") else id]
		_box(id, [_raw(id + ".rgba8", int(size[0]), int(size[1]), 0)], false, false)
	_box("flow", [_raw("flow.rgba8", int(index["flow"][0]), int(index["flow"][1]), 0)], false, false)
	var river: Resource = Resource.new()
	var words: PackedByteArray = FileAccess.get_file_as_bytes(dir + "river.rgba16")
	var half: PackedByteArray = PackedByteArray()
	half.resize(words.size())
	for i: int in range(words.size() / 2):
		half.encode_half(i * 2, float(words.decode_u16(i * 2)) / 65535.0)
	river.set_meta("image", Image.create_from_data(int(index["river"][0]), int(index["river"][1]), false, Image.FORMAT_RGBAH, half))
	_save(river, "river")
	var glass: Array[Image] = []                               # what the water throws back, one picture for each hour
	for i: int in range(int(index["glass"][2])):
		glass.append(_raw("glass.rgba8", int(index["glass"][0]), int(index["glass"][1]), i))
	_box("glass", glass, false, true)
	var meta: Resource = Resource.new()
	meta.set_meta("stage", JSON.parse_string(FileAccess.get_file_as_string(dir + "stage.json")))
	meta.set_meta("map", JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_altan_white_horse_camp.json")))
	_save(meta, "stage")
	for a: String in args:
		if a.begins_with("--units="):
			_units(a.trim_prefix("--units=").trim_suffix("/") + "/")
	for id: String in ["font_text", "font_title"]:
		if not FileAccess.file_exists(dir + id + ".ttf"):          # the font files themselves do not travel with the stage
			print("[pack] ", id, " kept (run fonts.py to cut it anew) OK")
			continue
		var font: FontFile = FontFile.new()
		font.data = FileAccess.get_file_as_bytes(dir + id + ".ttf")
		font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		font.allow_system_fallback = true
		_save(font, id)
	quit(0)


func _read(rec: Dictionary) -> Dictionary:
	var f: FileAccess = FileAccess.open(dir + str(rec["name"]) + ".bin", FileAccess.READ)
	var n: int = int(rec["verts"])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var flags: int = 0
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
	if rec["draw"] == 1:                     # bodies that only throw shadows need nothing but positions
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var tint: PackedByteArray = f.get_buffer(n * 4)
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
		var col: PackedColorArray = PackedColorArray()
		col.resize(n)
		for i: int in range(n):
			col[i] = Color8(tint[i * 4], tint[i * 4 + 1], tint[i * 4 + 2], tint[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = col
		flags = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	a[Mesh.ARRAY_INDEX] = f.get_buffer(int(rec["tris"]) * 12).to_int32_array()
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return {"name": rec["name"], "mesh": m, "group": rec["group"], "material": rec["material"], "cut": rec["cut"], "loose": rec.get("loose", ""), "cast": int(rec["cast"]), "spare": int(rec["spare"])}


## Plain triangles of everything that can hide somebody, by name: stage/cuts.gd asks them.
func _bodies(prefix: String, names: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: String in names:
		out[id] = FileAccess.get_file_as_bytes(dir + prefix + id + ".f32").to_vector3_array()
	return out


func _raw(file: String, w: int, h: int, layer: int) -> Image:
	var f: FileAccess = FileAccess.open(dir + file, FileAccess.READ)
	f.seek(layer * w * h * 4)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, f.get_buffer(w * h * 4))


## Textures that do not depend on the light: skins, reliefs, leaves, turf, the painting on the ground, the noise sheet.
func _maps() -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "maps.json"))
	for id: String in ["skin", "relief"]:
		var list: Array[Image] = []
		for i: int in range(int(maps[id][1])):
			list.append(_raw(id + ".rgba8", int(maps[id][0]), int(maps[id][0]), i))
		_box(id, list, true, true)
	for id: String in ["noise", "clouds", "turf", "floor", "floor_relief"]:
		_box(id, [_raw(id + ".rgba8", int(maps[id][0]), int(maps[id][1]), 0)], true, false)
	var leaf: PackedByteArray = PackedByteArray()          # its smaller copies keep the share of leaf and air, see trees.py
	for i: int in range((maps["leaf"] as Array).size()):
		leaf.append_array(FileAccess.get_file_as_bytes(dir + "leaf_%d.rgba8" % i))
	var box: Resource = Resource.new()
	box.set_meta("image", Image.create_from_data(int(maps["leaf"][0]), int(maps["leaf"][0]), true, Image.FORMAT_RGBA8, leaf))
	_save(box, "leaf")


## Lossless WebP keeps the folder small. Alpha here is data and not transparency, so the colours below alpha 0 must survive: checked.
func _box(id: String, list: Array[Image], mips: bool, array: bool) -> void:
	var raw: Array = []
	for img: Image in list:
		var bytes: PackedByteArray = img.save_webp_to_buffer(false)
		var back: Image = Image.new()
		back.load_webp_from_buffer(bytes)
		back.convert(Image.FORMAT_RGBA8)
		if back.get_data() != img.get_data():
			var a: PackedByteArray = back.get_data()
			var b: PackedByteArray = img.get_data()
			var worst: int = 0
			for i: int in range(a.size()):
				worst = maxi(worst, absi(a[i] - b[i]))
			push_error("[pack] %s changed on its way through WebP, worst %d" % [id, worst])
		raw.append(bytes)
	var box: Resource = Resource.new()
	box.set_meta("webp", raw)
	box.set_meta("mips", mips)
	box.set_meta("array", array)
	_save(box, id)


## The figures: sheets of the project as they are, and allies made from the soldier and the knight by turning their red into the sky blue of the steppe, its bright edges into white and their steel into warm silver with a touch of gold.
func _units(from: String) -> void:
	var sheets: Dictionary = {}
	for u: Array in [["elias", "elias/elias", "8f", false], ["enemy_soldier", "enemies/enemy_soldier/enemy_soldier", "14f", false], ["enemy_armor", "enemies/enemy_armor/enemy_armor", "14f", false], ["enemy_boss", "enemies/enemy_boss/enemy_boss", "14f", false], ["guard_altan", "enemies/enemy_soldier/enemy_soldier", "14f", true], ["knight_altan", "enemies/enemy_armor/enemy_armor", "14f", true]]:
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + u[1] + "_sprite_meta.json"))["sheets"]
		sheets[u[0]] = {}
		for clip: String in ["idle", "walk"]:
			var s: Dictionary = meta["%s_%s" % [clip, u[2]]]
			var img: Image = Image.load_from_file(from + String(u[1]).get_base_dir() + "/" + str(s["file"]))
			img.convert(Image.FORMAT_RGBA8)
			if u[3]:
				_blue(img)
			sheets[u[0]][clip] = {"tex": ImageTexture.create_from_image(img), "cells": int(s["hframes"]), "fps": float(s["fps"]), "w": img.get_width() / int(s["hframes"])}
	var box: Resource = Resource.new()
	box.set_meta("sheets", sheets)
	_save(box, "units")


static func _blue(img: Image) -> void:
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.01 and (c.h > 0.93 or c.h < 0.030) and c.s > 0.42:
				if c.v > 0.66:                                              # the bright folds and hems turn white
					img.set_pixel(x, y, Color.from_hsv(0.11, c.s * 0.12, minf(c.v * 1.10, 1.0), c.a))
				else:
					img.set_pixel(x, y, Color.from_hsv(0.570, minf(0.52 + 0.20 * c.s, 1.0), minf(c.v * 1.22 + 0.03, 1.0), c.a))
			elif c.a > 0.01 and c.s < 0.24 and c.v > 0.30:                # steel turns to silver
				img.set_pixel(x, y, Color.from_hsv(0.11, minf(c.s * 0.5 + 0.05, 1.0), minf(c.v * 1.12, 1.0), c.a))


func _save(r: Resource, id: String) -> void:
	# meshes travel plain: a ZIP packs them a good deal tighter than Godot's small blocks do, and they open faster
	print("[pack] ", id, " ", error_string(ResourceSaver.save(r, HOME + "res/" + id + ".res", 0 if id in ["town", "parts", "leaf", "beasts"] else ResourceSaver.FLAG_COMPRESS)))
