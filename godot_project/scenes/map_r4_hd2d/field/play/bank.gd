extends RefCounted
## Sprite clips of every fighter, all of them the official sheets of assets/sprites. Every clip:
## {tex, cells, w, times, hit, release, loop}. "attack" is the full performance (32 frames where they exist),
## "quick" the short one for answers and follow-ups.

const ROOT: String = "res://assets/sprites/"
const HEROES: PackedStringArray = ["elias", "celia", "bern", "lutz", "alma", "therese", "miriam", "rocco", "sakunosuke", "finn"]
const WANTED: Dictionary = {
	"idle": ["idle_14f", "idle_8f", "idle_4f"], "walk": ["walk_14f", "walk_8f", "walk_4f"],
	"attack": ["attack_32f", "attack_14f", "attack_8f", "attack_4f"], "quick": ["attack_14f", "attack_8f", "attack_4f"],
}

static var _cache: Dictionary = {}


static func clips(who: String) -> Dictionary:
	if not _cache.has(who):
		_cache[who] = _read(ROOT + (who if who in HEROES else "enemies/" + who) + "/", who)
	return _cache[who]


static func _read(dir: String, who: String) -> Dictionary:
	var sheets: Dictionary = _json(dir + who + "_sprite_meta.json").get("sheets", {})
	var out: Dictionary = {}
	for kind: String in WANTED:
		for key: String in WANTED[kind]:
			if not sheets.has(key):
				continue
			var s: Dictionary = sheets[key]
			var tex: Texture2D = _texture(dir + str(s["file"]))
			if tex == null:
				continue
			var cells: int = int(s["hframes"])
			var c: Dictionary = _even(tex, cells, tex.get_width() / cells, float(s["fps"]), bool(s.get("loop", kind in ["idle", "walk"])), int(s.get("hit_frame", 0)))
			c["release"] = int(s.get("released_frame", c["hit"]))
			c["sheet"] = key
			out[kind] = c
			break
	if out.size() < WANTED.size():
		push_error("公式ドット絵が足りません: " + who)
	return out


static func _even(tex: Texture2D, cells: int, w: int, fps: float, loop: bool, hit: int) -> Dictionary:
	var times: PackedFloat32Array = PackedFloat32Array()
	times.resize(cells)
	times.fill(1.0 / fps)
	return {"tex": tex, "cells": cells, "w": w, "times": times, "hit": hit, "release": hit, "loop": loop}


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


## The imported texture, or the raw PNG while the editor has not imported a freshly delivered sheet.
static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):
		var img: Image = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(img)
	return null
