extends Node
## The sound desk of this scene (after docs/sound/ALVERIA-SOUND-R01/samples/sound_manager.gd), a plain node: no autoload.
##   Sound.se("se_sword_slash")   Sound.bgm("bgm_camp")   Sound.stop_bgm()   Sound.volume("BGM", 0.8)
## assets/audio/sound_table.json decides file, bus, loop point, polyphony and order. Works on imported files as well as on
## the raw OGG and WAV of a checkout the editor has not scanned yet.

const TABLE: String = "res://assets/audio/sound_table.json"
const VOICES: int = 16
const NEED: Array = ["files", "bus", "volume_db", "pitch_random", "max_polyphony", "order", "loop", "loop_offset"]

static var desk: Node                    ## the running node; every call is silent without it
static var heard: Array[String] = []     ## filled while `listening`: what the checks look at
static var listening: bool = false

var _table: Dictionary = {}
var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _ids: PackedStringArray = PackedStringArray()
var _last: Dictionary = {}
var _decks: Array[AudioStreamPlayer] = []
var _fades: Array[Tween] = [null, null]
var _deck: int = 0
var _tune: String = ""
var _todo: PackedStringArray = PackedStringArray()


static func se(id: String) -> void:
	if desk != null:
		desk._play(id)


static func bgm(id: String, fade: float = 0.9) -> void:
	if desk != null:
		desk._tune_in(id, fade)


static func stop_bgm(fade: float = 0.9) -> void:
	if desk != null:
		desk._tune_in("", fade)


static func tune() -> String:
	return desk._tune if desk != null else ""


static func volume(bus: String, value: float) -> void:
	var i: int = AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(value * value, 0.0001, 1.0)))     # squared: even steps for the ear
		AudioServer.set_bus_mute(i, value <= 0.001)


func _enter_tree() -> void:
	desk = self
	name = "Sound"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if desk == self:
		desk = null


func _ready() -> void:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	if not read is Dictionary:
		push_error("音の一覧を読めません: " + TABLE)
		return
	_table = read
	for bus: String in ["BGM", "SE", "UI"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i: int in range(VOICES):
		_voices.append(_player())
		_ids.append("")
	for i: int in range(2):
		_decks.append(_player())
	for id: String in _table:
		if not _table[id]["loop"] and not id.begins_with("bgm"):
			for f: String in _table[id]["files"]:
				_todo.append(f)


func _player() -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(p)
	return p


## The short sounds come in one after another while the first screen is up, so no blow ever waits for the disk.
func _process(_delta: float) -> void:
	for i: int in range(mini(2, _todo.size())):
		_stream(_todo[-1])
		_todo.remove_at(_todo.size() - 1)
	if _todo.is_empty():
		set_process(false)


func _stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	elif path.ends_with(".ogg"):
		s = AudioStreamOggVorbis.load_from_file(path)
	else:
		s = AudioStreamWAV.load_from_file(path)
	if s == null:
		push_error("音を読めません: " + path)
	if not path.contains("/bgm/"):
		_streams[path] = s
	return s


func _play(id: String) -> void:
	if not _table.has(id):
		push_error("音の一覧にありません: " + id)
		return
	if listening:
		heard.append(id)
	var e: Dictionary = _table[id]
	var free: int = -1
	var same: int = 0
	for i: int in range(VOICES):
		if not _voices[i].playing:
			free = i if free < 0 else free
		elif _ids[i] == id:
			same += 1
	if free < 0 or same >= int(e["max_polyphony"]):
		return
	var s: AudioStream = _stream(e["files"][_pick(id, (e["files"] as Array).size(), e["order"])])
	if s == null:
		return
	var p: AudioStreamPlayer = _voices[free]
	_ids[free] = id
	p.stream = s
	p.bus = e["bus"]
	p.volume_db = float(e["volume_db"])
	var r: float = maxf(1.0, float(e["pitch_random"]))
	p.pitch_scale = randf_range(1.0 / r, r)          # hearing only: the battle's own dice are never touched
	p.play()


func _pick(id: String, count: int, order: String) -> int:
	if count <= 1:
		return 0
	var last: int = _last.get(id, -1)
	var i: int = (last + 1) % count
	if order != "sequence":
		i = randi() % count
		if i == last:
			i = (i + 1) % count
	_last[id] = i
	return i


## Two decks: the old tune sinks on its own deck while the new one starts at full height. "" = silence.
func _tune_in(id: String, fade: float) -> void:
	if id == _tune and (id == "" or _decks[_deck].playing):
		return
	if id != "" and not _table.has(id):
		push_error("曲の一覧にありません: " + id)
		return
	_sink(_deck, fade)
	_tune = id
	if id == "":
		return
	if listening:
		heard.append(id)
	_deck = 1 - _deck
	var e: Dictionary = _table[id]
	var s: AudioStream = _stream(e["files"][0])
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		s.loop = e["loop"]                             # the table decides, not the import settings
		s.loop_offset = float(e["loop_offset"])
	if _fades[_deck] != null:
		_fades[_deck].kill()
		_fades[_deck] = null
	var p: AudioStreamPlayer = _decks[_deck]
	p.stop()
	p.stream = s
	p.bus = e["bus"]
	p.volume_db = float(e["volume_db"])
	p.play()


func _sink(i: int, seconds: float) -> void:
	if _fades[i] != null:
		_fades[i].kill()
	if not _decks[i].playing:
		return
	_fades[i] = create_tween().set_ignore_time_scale(true)
	_fades[i].tween_property(_decks[i], "volume_db", -60.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fades[i].tween_callback(_decks[i].stop)
