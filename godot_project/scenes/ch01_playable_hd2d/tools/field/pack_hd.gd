extends SceneTree
## Packs the textures of paint_hd.py, and the interface art of the old units pack without its stand-in sprites.
## godot --headless --path godot_project --script res://scenes/ch01_playable_hd2d/tools/field/pack_hd.gd -- <dir of paint_hd.py>

const TEX: String = "res://scenes/ch01_playable_hd2d/field/tex/"


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	for t: String in ["stone", "wood", "floor", "foliage", "glass"]:
		if FileAccess.file_exists(dir + t + ".png"):
			var img: Image = Image.load_from_file(dir + t + ".png")
			img.generate_mipmaps()
			print("[PACK] ", t, " ", img.get_size(), " ", ResourceSaver.save(ImageTexture.create_from_image(img), TEX + t + ".res", ResourceSaver.FLAG_COMPRESS))
	if ResourceLoader.exists(TEX + "units.res"):
		var all: Dictionary = (load(TEX + "units.res") as Resource).get_meta("tex")
		var ui: Dictionary = {}
		for key: String in all:
			if key.begins_with("ui_"):
				ui[key] = all[key]
				print("[PACK] ui ", key, " ", (all[key] as Texture2D).get_size())
		var pack: Resource = Resource.new()
		pack.set_meta("tex", ui)
		print("[PACK] ui ", ResourceSaver.save(pack, TEX + "ui.res", ResourceSaver.FLAG_COMPRESS))
	quit(0)
