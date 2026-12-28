extends Node
## 【見本・未承認】Alveria Tactics の音を鳴らす窓口。
## 自動読み込み（Autoload）に「Sound」という名前で登録して使う。
##   Sound.se("se_sword_slash")            効果音
##   Sound.bgm("bgm_ch01_dusk_battle")     BGM（同じ曲なら何もしない）
##   Sound.stop_bgm()                      BGM を消す
##   Sound.set_volume("BGM", 0.8)          音量 0.0〜1.0（バス名は BGM / SE / UI）

const TABLE_PATH := "res://assets/audio/sound_table.json"
const VOICES := 16          ## 同時に鳴らせる効果音の数

var _table: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_id: Array[String] = []
var _next: Dictionary = {}  ## 連番（order = sequence）と直前の番号
var _bgm_a := AudioStreamPlayer.new()
var _bgm_b := AudioStreamPlayer.new()
var _bgm_id := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # ポーズ中もメニュー音を鳴らす
	var json := load(TABLE_PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("音の一覧を読めません: " + TABLE_PATH)
		return
	_table = json.data
	for bus in ["BGM", "SE", "UI"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
		_voice_id.append("")
	add_child(_bgm_a)
	add_child(_bgm_b)


func has(id: String) -> bool:
	return _table.has(id)


func se(id: String) -> AudioStreamPlayer:
	if not _table.has(id):
		push_warning("音がありません: " + id)
		return null
	var e: Dictionary = _table[id]
	var free := -1
	var same := 0
	for i in _voices.size():
		if not _voices[i].playing:
			if free == -1:
				free = i
		elif _voice_id[i] == id:
			same += 1
	if free == -1 or same >= int(e["max_polyphony"]):
		return null                              # 鳴らしすぎを防ぐ
	var files: Array = e["files"]
	var stream := load(files[_pick(id, files.size(), e["order"])]) as AudioStream
	if stream == null:
		return null
	var p := _voices[free]
	_voice_id[free] = id
	p.stream = stream
	p.bus = e["bus"]
	p.volume_db = e["volume_db"]
	var r: float = e["pitch_random"]
	p.pitch_scale = randf_range(1.0 / r, r)
	p.play()
	return p


func bgm(id: String, fade_sec := 0.8) -> void:
	if id == _bgm_id and _bgm_a.playing:
		return
	if not _table.has(id):
		push_warning("曲がありません: " + id)
		return
	var e: Dictionary = _table[id]
	var stream := load(e["files"][0]) as AudioStream
	if stream is AudioStreamOggVorbis:
		stream.loop = e["loop"]                  # インポート設定に関係なく、一覧の値を使う
		stream.loop_offset = e["loop_offset"]    # 2周目からの戻り先（秒）
	var old := _bgm_a
	_bgm_a = _bgm_b
	_bgm_b = old
	_bgm_id = id
	_bgm_a.stream = stream
	_bgm_a.bus = e["bus"]
	_bgm_a.volume_db = e["volume_db"]
	_bgm_a.play()
	_fade_out(old, fade_sec)


func stop_bgm(fade_sec := 0.8) -> void:
	_bgm_id = ""
	_fade_out(_bgm_a, fade_sec)


func set_volume(bus: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(value, 0.0001, 1.0)))
		AudioServer.set_bus_mute(i, value <= 0.0)


func _fade_out(p: AudioStreamPlayer, sec: float) -> void:
	if _tween:
		_tween.kill()                            # 途中のフェードは打ち切る
	if not p.playing:
		return
	_tween = create_tween()
	_tween.tween_property(p, "volume_db", -60.0, maxf(sec, 0.01))
	_tween.tween_callback(p.stop)


func _pick(id: String, count: int, order: String) -> int:
	if count <= 1:
		return 0
	var last: int = _next.get(id, -1)
	var i := (last + 1) % count
	if order != "sequence":
		i = randi() % count
		if i == last:
			i = (i + 1) % count                  # 同じ音の連続を避ける
	_next[id] = i
	return i
