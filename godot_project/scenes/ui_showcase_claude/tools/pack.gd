extends SceneTree
## Packs the pictures of make_art.py into self-contained resources, so nothing here needs an editor import.
## godot --headless --path godot_project --script res://scenes/ui_showcase_claude/tools/pack.gd -- <dir>

const HOME: String = "res://scenes/ui_showcase_claude/art/"


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var pack: Resource = Resource.new()
	var tex: Dictionary = {}
	for n: String in ["icons", "scroll", "cloth", "flare"]:
		var img: Image = Image.load_from_file(dir + n + ".png")
		img.generate_mipmaps()
		tex[n] = ImageTexture.create_from_image(img)
	pack.set_meta("tex", tex)
	pack.set_meta("icons", JSON.parse_string(FileAccess.get_file_as_string(dir + "icons.json")))
	print("[PACK] kit ", ResourceSaver.save(pack, HOME + "kit.res", ResourceSaver.FLAG_COMPRESS))
	for n: String in ["camp", "talk", "map"]:
		if not FileAccess.file_exists(dir + n + ".png"):
			continue
		var img: Image = Image.load_from_file(dir + n + ".png")
		img.generate_mipmaps()
		var t: PortableCompressedTexture2D = PortableCompressedTexture2D.new()
		t.keep_compressed_buffer = true
		t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.92)
		print("[PACK] ", n, " ", ResourceSaver.save(t, HOME + n + ".res", ResourceSaver.FLAG_COMPRESS))
	quit(0)
