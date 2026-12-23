class_name BattleSpriteBank
extends RefCounted

## Finds the production sheets of a character and fills the gaps.
##
## Drop `<char>_<idle|walk|attack>_se_<N>f.png` into res://assets/sprites/<char>/ and it is used from the next
## start on; no code or list has to change. `<char>_sprite_meta.json` supplies fps, hit_frame and foot_y when it
## knows the sheet, otherwise the studio defaults below apply. A clip without a sheet is derived from the idle
## sheet (or `<char>_ref1_se.png`): a breath, a light step, or a wind-up and lunge.
## Relight normals are rendered once on the GPU, so new sheets need no baking step either.

const ROOT: String = "res://assets/sprites/"
const CELL: int = 64
const HIP: int = 45          ## first row that stays planted when a derived frame breathes or leans
const DEFAULT_FPS: Dictionary = {"idle": {4: 4.0, 8: 6.0}, "walk": {4: 6.0, 8: 8.5}, "attack": {4: 8.0}}
const NORMAL_SHADER: Shader = preload("res://scenes/ch01_battle/sprites/relight_normal.gdshader")


## {"clips": Dictionary, "feet": float, "official": PackedStringArray}, or {} when the character has no art yet.
static func load_character(who: String, host: Node) -> Dictionary:
	var dir: String = ROOT + who + "/"
	var meta: Dictionary = {}
	var meta_path: String = dir + who + "_sprite_meta.json"
	if FileAccess.file_exists(meta_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if parsed is Dictionary:
			meta = parsed
	var clips: Dictionary = {}
	var official: PackedStringArray = PackedStringArray()
	for kind: String in ["idle", "walk", "attack"]:
		var found: Dictionary = _find_sheet(dir, who, kind, meta.get("sheets", {}))
		if not found.is_empty():
			clips[kind] = found
			official.append(kind)
	if official.size() < 3:
		var still: Image = _still(dir + who + "_ref1_se.png", clips)
		if still == null:
			return {}
		for kind: String in ["idle", "walk", "attack"]:
			if not clips.has(kind):
				clips[kind] = derive(kind, still)
	for kind: String in clips:
		clips[kind]["normal"] = _normals(clips[kind]["tex"], int(clips[kind]["cells"]), host)
	return {"clips": clips, "feet": float(CELL) - float(meta.get("foot_y", 60)), "official": official}


static func _find_sheet(dir: String, who: String, kind: String, sheets: Dictionary) -> Dictionary:
	for n: int in range(16, 1, -1):  # the smoothest version wins
		var file: String = "%s_%s_se_%df.png" % [who, kind, n]
		var tex: Texture2D = _texture(dir + file)
		if tex == null:
			continue
		var cells: int = maxi(1, roundi(float(tex.get_width()) / float(CELL)))
		var info: Dictionary = sheets.get("%s_%df" % [kind, n], {})
		var fps: float = float(info.get("fps", (DEFAULT_FPS[kind] as Dictionary).get(cells, 8.0)))
		return {
			"tex": tex, "cells": cells, "first": 0, "count": cells, "fps": fps,
			"loop": bool(info.get("loop", kind != "attack")), "hit": int(info.get("hit_frame", roundi(float(cells) * 0.5))),
		}
	return {}


## Imported texture, or the raw PNG when it was copied in and the editor has not imported it yet.
static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):
		var img: Image = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(img)
	return null


static func _still(ref_path: String, clips: Dictionary) -> Image:
	var tex: Texture2D = clips["idle"]["tex"] if clips.has("idle") else _texture(ref_path)
	if tex == null:
		return null
	var img: Image = tex.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_region(Rect2i(0, 0, CELL, CELL))


# --- Derived clips ------------------------------------------------------------------------------

## Each pose: bob = upper body sinks, lean = head offset forward (+) or back (-), stride / lift = feet.
const POSES: Dictionary = {
	"idle": [{}, {"head": 1}, {"bob": 1}, {"head": 1}],
	"walk": [{"bob": 1, "lean": 1, "stride": 2}, {"lean": 1, "lift": 2}, {"bob": 1, "lean": 1, "stride": -2}, {"lean": 1, "lift": -2}],
	"attack": [{"bob": 1, "lean": -1}, {"bob": 2, "lean": -3, "stride": 1}, {"bob": 1, "lean": 4, "stride": 3}, {"bob": 1, "lean": 2, "stride": 2}],
}


static func derive(kind: String, still: Image) -> Dictionary:
	var poses: Array = POSES[kind]
	var sheet: Image = Image.create_empty(CELL * poses.size(), CELL, false, Image.FORMAT_RGBA8)
	var split: int = _between_feet(still)
	for i: int in range(poses.size()):
		_pose(sheet, still, i * CELL, poses[i], split)
	return {
		"tex": ImageTexture.create_from_image(sheet), "cells": poses.size(), "first": 0, "count": poses.size(),
		"fps": {"idle": 3.0, "walk": 7.0, "attack": 8.0}[kind], "loop": kind != "attack", "hit": 2,
	}


## Rows are only shifted by whole texels, so the drawing keeps its own pixels.
static func _pose(sheet: Image, still: Image, at: int, p: Dictionary, split: int) -> void:
	var stride: int = p.get("stride", 0)
	var lift: int = p.get("lift", 0)
	for y: int in range(HIP, CELL):
		var reach: float = clampf(float(y - HIP) / 13.0, 0.0, 1.0)
		var step: int = roundi(float(stride) * reach)
		var planted: bool = y < 51
		if step != 0 and y < 54 and still.get_pixel(split, y).a > 0.5:  # a skirt or trousers: no gap opens
			_row(sheet, still, at, y, split - absi(step), split + absi(step) + 1, 0, 0)
		# far foot, then near foot; a lifted foot loses its lowest rows of leg, never its sole
		_row(sheet, still, at, y, 0, split, -step, 0 if planted else -maxi(lift, 0))
		_row(sheet, still, at, y, split, CELL, step, 0 if planted else -maxi(-lift, 0))
	var bob: int = p.get("bob", 0)
	var lean: float = float(p.get("lean", 0))
	for y: int in range(HIP):
		var up: float = clampf(float(HIP - y) / 26.0, 0.0, 1.0)
		var sink: int = bob + (int(p.get("head", 0)) if y < 27 else 0)
		_row(sheet, still, at, y, 0, CELL, roundi(lean * up), sink)


static func _row(sheet: Image, still: Image, at: int, y: int, x0: int, x1: int, dx: int, dy: int) -> void:
	var from: int = maxi(x0, -dx)
	var to: int = mini(x1, CELL - dx)
	if y + dy >= 0 and y + dy < CELL and to > from:
		sheet.blend_rect(still, Rect2i(from, y, to - from, 1), Vector2i(at + from + dx, y + dy))


## Column between the two boots (centre of the lowest drawn rows).
static func _between_feet(still: Image) -> int:
	var sum: int = 0
	var count: int = 0
	for y: int in range(55, 60):
		for x: int in range(CELL):
			if still.get_pixel(x, y).a > 0.5:
				sum += x
				count += 1
	return CELL / 2 if count == 0 else roundi(float(sum) / float(count))


# --- Relight normals ----------------------------------------------------------------------------

static func _normals(tex: Texture2D, cells: int, host: Node) -> Texture2D:
	var vp: SubViewport = SubViewport.new()
	vp.name = "RelightNormals"
	vp.disable_3d = true
	vp.size = Vector2i(cells * CELL, CELL)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r: TextureRect = TextureRect.new()
	r.texture = tex
	r.size = Vector2(vp.size)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = NORMAL_SHADER
	r.material = mat
	vp.add_child(r)
	host.add_child(vp)
	return vp.get_texture()
