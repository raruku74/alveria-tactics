extends RefCounted
## Wrap Godot-encoded, opaque WebP frames as a looping preview. No external codec or editor.
const SIZE: Vector2i = Vector2i(960, 540)
var _body: PackedByteArray = "WEBP".to_ascii_buffer()
var _count: int
var _size: Vector2i
var _fps: float
var _quality: float


func _init(size: Vector2i = SIZE, fps: float = 60.0, quality: float = 0.91) -> void:
	_size = size
	_fps = fps
	_quality = quality
	var canvas: PackedByteArray = PackedByteArray([2, 0, 0, 0]) # animation flag
	canvas.append_array(_u24(_size.x - 1))
	canvas.append_array(_u24(_size.y - 1))
	_chunk("VP8X", canvas)
	_chunk("ANIM", PackedByteArray([0, 0, 0, 255, 0, 0]))


func push(shot: Image) -> bool:
	var frame: Image = shot.duplicate() as Image
	frame.convert(Image.FORMAT_RGB8)
	if frame.get_size() != _size:
		frame.resize(_size.x, _size.y, Image.INTERPOLATE_LANCZOS)
	var webp: PackedByteArray = frame.save_webp_to_buffer(true, _quality)
	if webp.size() < 20 or webp.slice(12, 16).get_string_from_ascii() != "VP8 ":
		return false
	var ms: int = roundi((_count + 1) * 1000.0 / _fps) - roundi(_count * 1000.0 / _fps)
	var payload: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0])
	payload.append_array(_u24(_size.x - 1))
	payload.append_array(_u24(_size.y - 1))
	payload.append_array(_u24(ms))
	payload.append(2) # replace full frame
	payload.append_array(webp.slice(12))
	_chunk("ANMF", payload)
	_count += 1
	return true


func save(path: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(_body.size())
	file.store_buffer(_body)
	file.flush()
	return file.get_error()


func _chunk(tag: String, payload: PackedByteArray) -> void:
	_body.append_array(tag.to_ascii_buffer())
	var pos: int = _body.size()
	_body.resize(pos + 4)
	_body.encode_u32(pos, payload.size())
	_body.append_array(payload)
	if payload.size() % 2 == 1:
		_body.append(0)


static func _u24(value: int) -> PackedByteArray:
	return PackedByteArray([value & 255, (value >> 8) & 255, (value >> 16) & 255])
