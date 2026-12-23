extends Node

const Sheet := preload("res://scenes/vfx_lab/storyboard.gd")
const Reel := preload("res://scenes/vfx_lab/reel.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const STORIES: Dictionary = {
	&"thunderstorm": {"frames": [27, 40, 42, 56, 78], "labels": ["詠唱", "先行放電", "主落雷", "副落雷", "残光"]},
	&"crimson_slash": {"frames": [16, 27, 30, 44, 71], "labels": ["溜め", "振り抜き", "命中", "炎柱", "残り火"]},
}
var _folder: String
var _frames: Dictionary = {}
var _ok: bool = true


func run(lab: Node, folder: String, animate: bool) -> void:
	_folder = folder
	if DirAccess.make_dir_recursive_absolute(folder) != OK or DisplayServer.get_name() == "headless":
		push_error("Capture needs a graphics device and a writable output directory")
		get_tree().quit(1)
		return
	lab.player.set_process(false)
	for i: int in 12:
		await RenderingServer.frame_post_draw
	var first: Image = get_viewport().get_texture().get_image()
	print("CAPTURE ", first.get_size(), " grid=", lab.room.get_viewport().size, " ", RenderingServer.get_video_adapter_name())
	if first.get_size() != Vector2i(1920, 1080) or lab.room.get_viewport().size != Vector2i(480, 270):
		push_error("Capture requires a 1920x1080 output and a 480x270 world")
		get_tree().quit(1)
		return
	_saved(first.save_png(folder.path_join("00_room.png")), "00_room")
	lab.dock.hide()
	for low: bool in [false, true]:
		lab.player.low_spec = low
		for id: StringName in STORIES:
			await _record(lab, id, low, animate and not low)
			if not _ok:
				get_tree().quit(1)
				return
			lab.player.cancel()
	for id: StringName in STORIES:
		await _story(id)
	await _quality()
	await _contact()
	print("CAPTURE ", "PASS " if _ok else "FAIL ", folder)
	get_tree().quit(0 if _ok else 1)


func _saved(error: Error, item: String) -> void:
	if error == OK:
		print("  wrote ", item)
	else:
		_ok = false
		push_error("Could not write %s: %s" % [item, error_string(error)])


func _record(lab: Node, id: StringName, low: bool, animate: bool) -> void:
	var take: Dictionary = {}
	var marks: Array = STORIES[id].frames
	var hit: int = marks[2]
	var reel: Reel = Reel.new() if animate else null
	lab.fire(id)
	if roundi(lab.player.contact * 60.0) != hit:
		push_error("Capture keyframes need to follow the contact time for " + id)
		_ok = false
		return
	var count: int = ceili((lab.player.duration() + 0.37) * 60.0) if animate else int(marks[-1]) + 1
	for i: int in count:
		await RenderingServer.frame_post_draw
		var keep: bool = (i in marks or (i >= hit - 3 and i <= hit + 1)) if not low else i in [hit, marks[3]]
		if keep or animate:
			var frame: Image = get_viewport().get_texture().get_image()
			if keep:
				take[i] = frame
			if i == hit:
				if not low:
					_saved(frame.save_png(_folder.path_join(id + "_hit.png")), id + "_hit")
				_meter(frame, id, low)
			if animate and not reel.push(frame):
				push_error("Could not encode preview frame")
				_ok = false
				return
		lab.player.advance(1.0 / 60.0)
	if animate:
		_saved(reel.save(_folder.path_join(id + ".webp")), id + ".webp")
	_frames[[id, low]] = take


## Spot-check clipping at the native grid scale over the middle four fifths of the image.
func _meter(image: Image, id: StringName, low: bool) -> void:
	var white: int = 0
	var black: int = 0
	var count: int = 0
	for y: int in range(108, 972, 4):
		for x: int in range(192, 1728, 4):
			var pixel: Color = image.get_pixel(x, y)
			if minf(pixel.r, minf(pixel.g, pixel.b)) > 0.98:
				white += 1
			if maxf(pixel.r, maxf(pixel.g, pixel.b)) < 0.025:
				black += 1
			count += 1
	print("  %s %s  grid samples >98%% white %.3f%% / <2.5%% black %.3f%%" % [
		id, "low" if low else "normal", 100.0 * white / count, 100.0 * black / count])


func _story(id: StringName) -> void:
	var sheet: Sheet = Sheet.new()
	var cue: Resource = Player.CATALOG.effects[id]
	sheet.setup(cue.title, "ALVERIA TACTICS     /     270p PixelGrid     /     60 fps", cue.accent, 2193)
	var marks: Array = STORIES[id].frames
	var labels: Array = STORIES[id].labels
	var xs: Array[int] = [0, 832, 0, 0, 832]
	var ys: Array[int] = [142, 142, 666, 1658, 1658]
	for i: int in marks.size():
		sheet.photo(_frames[[id, false]][marks[i]], xs[i], ys[i], "%02d    %s" % [i + 1, labels[i]], marks[i], i == 2)
	_saved(await sheet.output(self, _folder.path_join(id + "_sequence.png")), id + "_sequence")


func _quality() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.setup("標準   /   Low-Spec", "GEFORCE GTX 960     /     1920 × 1080     /     270p PixelGrid", Color("efcf8e"), 1725)
	var row: int = 0
	for pair: Array in [[&"thunderstorm", 2], [&"crimson_slash", 2], [&"crimson_slash", 3]]:
		var id: StringName = pair[0]
		var idx: int = pair[1]
		var frame: int = STORIES[id].frames[idx]
		for low: bool in [false, true]:
			var label: String = "%s    /    %s" % ["Low-Spec" if low else "標準", STORIES[id].labels[idx]]
			sheet.photo(_frames[[id, low]][frame], 832 if low else 0, 142 + 524 * row, label, frame)
		row += 1
	_saved(await sheet.output(self, _folder.path_join("quality.png")), "quality")


func _contact() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.setup("命中前後の連続 5 フレーム", "ALVERIA TACTICS     /     60 fps     /     1 frame = 16.67 ms", Color("efcf8e"), 2773)
	for id: StringName in STORIES:
		var hit: int = STORIES[id].frames[2]
		for i: int in 5:
			var frame: int = hit - 3 + i
			var action: String = ["−3", "−2", "−1", "命中", "停止中"][i]
			sheet.photo(_frames[[id, false]][frame], 0 if id == &"thunderstorm" else 832, 142 + 524 * i,
				Player.CATALOG.effects[id].title + "    /    " + action, frame)
	_saved(await sheet.output(self, _folder.path_join("contact_frames.png")), "contact_frames")
