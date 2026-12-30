extends RefCounted
## The official portraits, read from portraits_manifest.json. New people and new expressions appear on their own.
## Pictures are decoded on worker threads, straight from the PNG when the editor has not imported it yet.

const DIR: String = "res://assets/portraits/"
const MANIFEST: String = DIR + "portraits_manifest.json"
const KEEP: int = 10                     ## full-size pictures held in memory

const FACE_WORDS: Dictionary = {
	"default": "平常", "serious": "真剣", "sad": "悲しみ", "smile": "笑顔", "worried": "不安", "blush": "照れ",
	"laugh": "大笑い", "melancholy": "憂い", "flustered": "動揺", "excited": "高揚",
}

static var people: Dictionary = {}       ## id -> manifest record
static var ids: Array[String] = []
static var thumbs: Dictionary = {}       ## id -> Texture2D
static var _full: Dictionary = {}        ## path -> Texture2D
static var _order: Array[String] = []
static var _jobs: Dictionary = {}        ## path -> {task, box}
static var _small: Dictionary = {}


static func open() -> void:
	if not ids.is_empty():
		return
	people = (JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) as Dictionary)["characters"]
	for id: String in people:
		ids.append(id)
	for id: String in ids:
		var p: String = path_of(id, "default")
		if FileAccess.file_exists(p):
			var box: Dictionary = {}
			_small[id] = {"box": box, "task": WorkerThreadPool.add_task(_shrink.bind(p, box))}
		elif ResourceLoader.exists(p):
			thumbs[id] = load(p) as Texture2D


static func path_of(id: String, face: String) -> String:
	var set_: Dictionary = people[id]["expressions"]
	return DIR + str(set_.get(face, set_["default"]))


static func faces(id: String) -> Array:
	return (people[id]["expressions"] as Dictionary).keys()


static func face_word(face: String) -> String:
	return FACE_WORDS.get(face, face)


## The registered Japanese name; people without one yet appear under their file name.
static func short_name(id: String) -> String:
	return people[id].get("short_ja", id.capitalize())


static func full_name(id: String) -> String:
	return people[id].get("name_ja", id.capitalize())


static func named(id: String) -> bool:
	return people[id].has("name_ja")


static func tint(id: String) -> Color:
	var c: Array = people[id].get("theme_rgb", [40, 58, 104])
	return Color8(int(c[0]), int(c[1]), int(c[2]))


static func _decode(path: String) -> Image:
	var img: Image = null
	if FileAccess.file_exists(path):
		img = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			img = null
	elif ResourceLoader.exists(path):            # an exported game only carries the imported picture
		img = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
	return img


static func _shrink(path: String, box: Dictionary) -> void:
	var img: Image = _decode(path)
	if img != null:
		img.resize(256, roundi(256.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		box["img"] = img
	box["done"] = true


static func _read(path: String, box: Dictionary) -> void:
	var img: Image = _decode(path)
	if img != null:
		img.generate_mipmaps()
		box["img"] = img
	box["done"] = true


## Call once a frame: turns finished pictures into textures, a few at a time.
static func pump() -> bool:
	var news: bool = false
	for id: String in _small.keys():
		if (_small[id]["box"] as Dictionary).has("done"):
			WorkerThreadPool.wait_for_task_completion(_small[id]["task"])
			if _small[id]["box"].has("img"):
				thumbs[id] = ImageTexture.create_from_image(_small[id]["box"]["img"])
			_small.erase(id)
			news = true
	for path: String in _jobs.keys():
		if (_jobs[path]["box"] as Dictionary).has("done"):
			_finish(path)
			news = true
	return news


static func _finish(path: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[path]["task"])
	if _jobs[path]["box"].has("img"):
		_full[path] = ImageTexture.create_from_image(_jobs[path]["box"]["img"])
		_order.append(path)
		while _order.size() > KEEP:
			_full.erase(_order.pop_front())
	_jobs.erase(path)


## Null until the picture has arrived; asking for it starts the work.
static func portrait(id: String, face: String) -> Texture2D:
	var path: String = path_of(id, face)
	if _full.has(path):
		_order.erase(path)
		_order.append(path)
		return _full[path]
	if not FileAccess.file_exists(path) and ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_full[path] = tex
			_order.append(path)
			while _order.size() > KEEP:
				_full.erase(_order.pop_front())
		return tex
	if not _jobs.has(path):
		var box: Dictionary = {}
		_jobs[path] = {"box": box, "task": WorkerThreadPool.add_task(_read.bind(path, box), true)}
	return null


static func prefetch(id: String) -> void:
	for f: String in faces(id):
		portrait(id, f)


static func ready() -> bool:
	return _small.is_empty() and _jobs.is_empty()


static func close() -> void:
	for id: String in _small.keys():
		WorkerThreadPool.wait_for_task_completion(_small[id]["task"])
	for path: String in _jobs.keys():
		WorkerThreadPool.wait_for_task_completion(_jobs[path]["task"])
	_small.clear()
	_jobs.clear()
	_full.clear()
	_order.clear()
	thumbs.clear()
	ids.clear()
