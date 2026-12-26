extends SceneTree
## Turns the raw buffers of tools/bake.py into compressed resources, so nothing in the chapter needs an import step.
## godot --headless --path godot_project --script res://scenes/ch01_playable_hd2d/field/tools/pack.gd -- <bake_dir>
## With "--units <dir>" instead: packs the sheets of tools/sprites.py and tools/glyphs.py.

const HOME: String = "res://scenes/ch01_playable_hd2d/field/"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args[0] == "--units":
		_units(args[1].trim_suffix("/") + "/")
		quit(0)
		return
	var dir: String = args[0].trim_suffix("/") + "/"
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "index.json"))
	var meshes: Dictionary = {}
	for rec: Dictionary in index["meshes"]:
		var f: FileAccess = FileAccess.open(dir + str(rec["name"]) + ".bin", FileAccess.READ)
		var n: int = int(rec["verts"])
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		var rgba: PackedByteArray = f.get_buffer(n * 4)
		var col: PackedColorArray = PackedColorArray()
		col.resize(n)
		for i: int in range(n):
			col[i] = Color8(rgba[i * 4], rgba[i * 4 + 1], rgba[i * 4 + 2], rgba[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(rec["tris"]) * 12).to_int32_array()
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.set_meta("mat", rec["mat"])
		m.set_meta("chunk", rec["chunk"])
		meshes[rec["name"]] = m
	var pack: Resource = Resource.new()
	pack.set_meta("meshes", meshes)
	pack.set_meta("cards", FileAccess.get_file_as_bytes(dir + "cards.f32").to_float32_array())
	print("[PACK] meshes ", ResourceSaver.save(pack, HOME + "mesh/stage.res", ResourceSaver.FLAG_COMPRESS))
	for t: String in ["stone", "wood", "floor", "foliage", "glass", "gobo"]:
		var img: Image = Image.load_from_file(dir + t + ".png")
		img.generate_mipmaps()
		ResourceSaver.save(ImageTexture.create_from_image(img), HOME + "tex/%s.res" % t, ResourceSaver.FLAG_COMPRESS)
	var p: Dictionary = index["probe"]
	var probe: Image = Image.create_from_data(int(p["w"]), int(p["h"]), false, Image.FORMAT_RGBAF, FileAccess.get_file_as_bytes(dir + "probe.f32"))
	probe.convert(Image.FORMAT_RGBAH)
	ResourceSaver.save(ImageTexture.create_from_image(probe), HOME + "tex/probe.res", ResourceSaver.FLAG_COMPRESS)
	var s: Dictionary = index["shore"]
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(int(s["w"]), int(s["h"]), false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(dir + "shore.rgba8"))), HOME + "tex/shore.res", ResourceSaver.FLAG_COMPRESS)
	var out: FileAccess = FileAccess.open(HOME + "data/stage.json", FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(dir + "stage.json"))
	out.close()
	print("[PACK] %d meshes" % meshes.size())
	quit(0)


func _units(dir: String) -> void:
	var pack: Resource = Resource.new()
	var tex: Dictionary = {}
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and (f.begins_with("unit_") or f.begins_with("ui_")):
			var img: Image = Image.load_from_file(dir + f)
			img.convert(Image.FORMAT_RGBA8)
			tex[f.get_basename()] = ImageTexture.create_from_image(img)
	pack.set_meta("index", JSON.parse_string(FileAccess.get_file_as_string(dir + "units.json")))
	pack.set_meta("tex", tex)
	print("[PACK] units ", tex.size(), " ", ResourceSaver.save(pack, HOME + "tex/units.res", ResourceSaver.FLAG_COMPRESS))
