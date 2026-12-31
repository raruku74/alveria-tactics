extends RefCounted
## One overwrite-only slot. Store Variants (including Vector2i and 64-bit RNG
## state) without objects. Replace the previous file only after a complete write.

const Battle := preload("res://scripts/core/battle.gd")
const FORMAT := 2
const SLOT := "user://alveria_chapter_suspend.bin"


static func _revision(battle: Battle, legacy_skills: bool = false) -> int:
	var d: Battle.Data = battle.data
	var skills := d.skills
	if legacy_skills:
		# Match the exact pre-expansion catalog for existing format-2 saves.
		skills = skills.duplicate()
		for id: String in ["poison_strike", "seal_def", "lunge"]:
			skills.erase(id)
	return hash([d.chapter, d.map, d.jobs, d.weapons, d.arts, d.rules, skills, d.accessories, d.items])


static func save(battle: Battle, path: String = SLOT) -> Error:
	var payload: Dictionary = {
		"format": FORMAT, "revision": _revision(battle), "remaining": battle.rewinds,
		"state": battle.state.snapshot(), "history": battle.history
	}
	var temp: String = path + ".writing"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var bytes: PackedByteArray = var_to_bytes(payload)
	file.store_32(bytes.size())
	file.store_32(hash(bytes))
	file.store_buffer(bytes)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))


static func resume(battle: Battle, path: String = SLOT) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return false
	var size: int = file.get_32()
	var checksum: int = file.get_32()
	if size <= 0 or file.get_length() - 8 != size:
		return false
	var bytes: PackedByteArray = file.get_buffer(size)
	if hash(bytes) != checksum:
		return false
	var payload: Variant = bytes_to_var(bytes)
	if not payload is Dictionary or payload.get("format") != FORMAT:
		return false
	if payload.get("revision") != _revision(battle) and payload.get("revision") != _revision(battle, true):
		return false
	if payload.get("remaining", -1) < 0 or payload.remaining > battle.data.map.objectives.rewind_uses:
		return false
	if not payload.get("history") is Array or not payload.get("state") is Dictionary:
		return false
	battle.state.restore(payload.state)
	battle.history = payload.history
	battle.rewinds = payload.remaining
	return true
