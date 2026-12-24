extends RefCounted
## Sprite clips of every fighter. Official sheets win where they exist; tools/sprites.py adds the hero attacks with
## smears and the missing Alma / Therese clips. Every clip: {tex, cells, w, times, hit, release, loop}.

const ROOT: String = "res://assets/sprites/"
const MINE: String = "res://scenes/ch01_contest_claude/tex/units.res"
const HEROES: PackedStringArray = ["elias", "celia", "bern", "lutz", "alma", "therese"]

static var _cache: Dictionary = {}


static func clips(who: String) -> Dictionary:
	if not _cache.has(who):
		_cache[who] = _hero(who) if who in HEROES else _foe(who)
	return _cache[who]


static func _hero(who: String) -> Dictionary:
	var dir: String = ROOT + who + "/"
	var meta: Dictionary = _json(dir + who + "_sprite_meta.json").get("sheets", {})
	var out: Dictionary = {}
	var pack: Resource = load(MINE)
	var index: Dictionary = (pack.get_meta("index") as Dictionary).get(who, {})
	var tex: Dictionary = pack.get_meta("tex")
	for kind: String in ["idle", "walk"]:
		for n: int in [8, 4]:
			var t: Texture2D = _texture(dir + "%s_%s_se_%df.png" % [who, kind, n])
			if t != null:
				var info: Dictionary = meta.get("%s_%df" % [kind, n], {})
				out[kind] = _even(t, n, 64, float(info.get("fps", 6.0 if kind == "idle" else 9.0)), true, 0)
				break
	for kind: String in index:
		if not out.has(kind):
			var c: Dictionary = index[kind]
			out[kind] = {"tex": tex[c["tex"]], "cells": int(c["cells"]), "w": int(c["w"]), "times": PackedFloat32Array(c["times"]),
				"hit": int(c["hit"]), "release": int(c["hit"]), "loop": bool(c["loop"])}
	return out


static func _foe(who: String) -> Dictionary:
	var dir: String = ROOT + "enemies/" + who + "/"
	var meta: Dictionary = _json(dir + who + "_sprite_meta.json").get("sheets", {})
	var out: Dictionary = {}
	for pair: Array in [["idle", "idle_14f"], ["walk", "walk_14f"], ["attack", "attack_32f"], ["quick", "attack_14f"]]:
		var s: Dictionary = meta[pair[1]]
		var c: Dictionary = _even(_texture(dir + str(s["file"])), int(s["hframes"]), int(s["cell_size"][0]), float(s["fps"]), bool(s["loop"]), int(s.get("hit_frame", 0)))
		c["release"] = int(s.get("released_frame", c["hit"]))
		out[pair[0]] = c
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
