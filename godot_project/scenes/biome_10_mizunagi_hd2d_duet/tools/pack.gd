extends SceneTree
## Turns the buffers of tools/bake.py into compressed resources, so the stage needs no import step and exports as it is.
## godot --headless --path godot_project --script res://scenes/biome_10_mizunagi_hd2d_duet/tools/pack.gd -- <bake_dir> [--skip-maps]

const HOME: String = "res://scenes/biome_10_mizunagi_hd2d_duet/"
var dir: String


func _init() -> void:
	dir = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "index.json"))
	var groups: Dictionary = {}
	for rec: Dictionary in index["meshes"]:
		var f: FileAccess = FileAccess.open(dir + str(rec["name"]) + ".bin", FileAccess.READ)
		var n: int = int(rec["verts"])
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var tint: PackedByteArray = f.get_buffer(n * 4)
		var light: PackedByteArray = f.get_buffer(n * 4)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(rec["tris"]) * 12).to_int32_array()
		var flags: int = 0
		if rec["draw"] == 0:                     # bodies that only throw shadows: positions are enough
			for i: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
				a[i] = null
		else:
			var col: PackedColorArray = PackedColorArray()
			col.resize(n)
			for i: int in range(n):
				col[i] = Color8(tint[i * 4], tint[i * 4 + 1], tint[i * 4 + 2], tint[i * 4 + 3])
			a[Mesh.ARRAY_COLOR] = col
			a[Mesh.ARRAY_CUSTOM0] = light
			flags = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		if str(rec["group"]).begins_with("slot_"):          # stand-ins live in the scene file, one mesh each
			_save(m, rec["group"])
			continue
		if not groups.has(rec["group"]):
			groups[rec["group"]] = {"draw": rec["draw"] == 1, "cast": rec["cast"] == 1, "meshes": [], "mirror": []}
		(groups[rec["group"]]["meshes"] as Array).append(m)
		if rec["mirror"] == 1:                              # stands near the water
			(groups[rec["group"]]["mirror"] as Array).append(m)
	var pack: Resource = Resource.new()
	pack.set_meta("groups", groups)
	_save(pack, "bay")
	if not OS.get_cmdline_user_args().has("--skip-maps"):
		_maps()
	_flat("floorlight", index["floorlight"], false)
	_flat("probe_all", index["probe"], false)
	_flat("probe_side", index["probe"], false)
	_save(ImageTexture.create_from_image(Image.create_from_data(int(index["sea"][0]), int(index["sea"][1]), false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(dir + "sea.rgbah"))), "sea")
	_flat("sealight", index["sealight"], false)
	var meta: Resource = Resource.new()
	meta.set_meta("stage", JSON.parse_string(FileAccess.get_file_as_string(dir + "stage.json")))
	meta.set_meta("map", JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_tide_torii.json")))
	_save(meta, "stage")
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


## Textures that do not depend on the light: skins, reliefs, leaves, the painting on the ground, the noise sheet.
func _maps() -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "maps.json"))
	for id: String in ["skin", "relief"]:
		var layers: Array[Image] = []
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(dir + id + ".rgba8")
		for i: int in range(int(maps["layers"])):
			var img: Image = Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, raw.slice(i * 1048576, (i + 1) * 1048576))
			img.generate_mipmaps()
			layers.append(img)
		var set_: Resource = Resource.new()
		set_.set_meta("layers", layers)
		_save(set_, id)
	var leaf: PackedByteArray = PackedByteArray()          # its smaller copies keep the share of leaf and air, see plants.py
	for i: int in range((maps["leaf"] as Array).size()):
		leaf.append_array(FileAccess.get_file_as_bytes(dir + "leaf_%d.rgba8" % i))
	_save(ImageTexture.create_from_image(Image.create_from_data(int(maps["leaf"][0]), int(maps["leaf"][0]), true, Image.FORMAT_RGBA8, leaf)), "leaf")
	_flat("noise", [512, 512], true)
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "index.json"))
	_flat("floor", index["floor"], true)
	_flat("floor_relief", index["floor"], true)


func _flat(id: String, size: Array, mips: bool) -> void:
	var img: Image = Image.create_from_data(int(size[0]), int(size[1]), false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(dir + id + ".rgba8"))
	if mips:
		img.generate_mipmaps()
	_save(ImageTexture.create_from_image(img), id)


func _save(r: Resource, id: String) -> void:
	print("[pack] ", id, " ", error_string(ResourceSaver.save(r, HOME + "res/" + id + ".res", ResourceSaver.FLAG_COMPRESS)))
