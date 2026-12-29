extends SceneTree
## Turns the buffers of build.py into resources, so the stage needs no import step and exports as it is.
## godot --headless --path godot_project --script res://scenes/map_k7_hd2d/tools/pack.gd -- <bin_dir>

const HOME: String = "res://scenes/map_k7_hd2d/"
var dir: String


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "index.json"))
	var groups: Dictionary = {}
	var custom: int = Mesh.ARRAY_CUSTOM_RGBA8_UNORM
	var flags: int = (custom << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (custom << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (custom << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	for rec: Dictionary in index["meshes"]:
		var f: FileAccess = FileAccess.open(dir + str(rec["name"]) + ".mesh", FileAccess.READ)
		var n: int = int(rec["verts"])
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var tint: PackedByteArray = f.get_buffer(n * 4)
		var col: PackedColorArray = PackedColorArray()
		col.resize(n)
		for i: int in range(n):
			col[i] = Color8(tint[i * 4], tint[i * 4 + 1], tint[i * 4 + 2], tint[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_CUSTOM1] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_CUSTOM2] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_INDEX] = _cached(a[Mesh.ARRAY_VERTEX], f.get_buffer(int(rec["tris"]) * 12).to_int32_array())
		var d: Array = []
		d.resize(Mesh.ARRAY_MAX)
		d[Mesh.ARRAY_VERTEX] = f.get_buffer(int(rec["welded"]) * 12).to_vector3_array()
		d[Mesh.ARRAY_INDEX] = _cached(d[Mesh.ARRAY_VERTEX], f.get_buffer(int(rec["dark"]) * 12).to_int32_array())
		var dark: ArrayMesh = ArrayMesh.new()
		dark.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var m: ArrayMesh = ArrayMesh.new()
		if str(rec["group"]) in ["props", "fence", "chest"]:                     # scanned models are dense: they get coarser copies for the distance
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], _coarser(a), flags)
		else:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
			m.shadow_mesh = dark
		if not groups.has(rec["group"]):
			groups[rec["group"]] = []
		(groups[rec["group"]] as Array).append(m)
	var pack: Resource = Resource.new()
	pack.set_meta("groups", groups)
	_save(pack, "fort")
	var skins: Resource = Resource.new()
	var a_list: Array[PackedByteArray] = []
	var b_list: Array[PackedByteArray] = []
	var p_list: Array[PackedByteArray] = []
	for id: String in index["names"]:
		a_list.append(FileAccess.get_file_as_bytes(str(index["tex"]) + "/" + id + "_a.webp"))
		b_list.append(FileAccess.get_file_as_bytes(str(index["tex"]) + "/" + id + "_b.webp"))
	for i: int in range(int(index["props"])):
		p_list.append(FileAccess.get_file_as_bytes(str(index["tex"]) + "/prop_%d.webp" % i))
	skins.set_meta("a", a_list)
	skins.set_meta("b", b_list)
	skins.set_meta("prop", p_list)
	_save(skins, "skins")
	_save(ImageTexture.create_from_image(Image.create_from_data(int(index["probe"][0]), int(index["probe"][1]), false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(dir + "probe.rgbah"))), "probe")
	var levels: PackedByteArray = PackedByteArray()          # the leaves keep their own smaller copies
	var side: int = 1024
	for i: int in range(11):
		levels.append_array(FileAccess.get_file_as_bytes(dir + "leaf_%d.rgba8" % i))
	_save(ImageTexture.create_from_image(Image.create_from_data(side, side, true, Image.FORMAT_RGBA8, levels)), "leaf")
	var meta: Resource = Resource.new()
	meta.set_meta("stage", JSON.parse_string(FileAccess.get_file_as_string(dir + "stage.json")))
	_save(meta, "stage")
	quit(0)


## The same triangles in an order that lets the card reuse the corners it has just computed.
func _cached(v: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = index
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from_arrays(a)
	st.optimize_indices_for_cache()
	return st.commit_to_arrays()[Mesh.ARRAY_INDEX]


func _coarser(a: Array) -> Dictionary:
	var b: Array = []
	b.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		b[k] = a[k]
	var im: ImporterMesh = ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b)
	im.generate_lods(60.0, 25.0, [])
	var out: Dictionary = {}
	for i: int in range(im.get_surface_lod_count(0)):
		out[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	print("[pack] lods ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " ", out.values().map(func(x: PackedInt32Array) -> int: return x.size() / 3))
	return out


func _save(r: Resource, id: String) -> void:
	var path: String = HOME + "res/" + id + ".res"
	print("[pack] ", id, " ", error_string(ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)), " ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB")
