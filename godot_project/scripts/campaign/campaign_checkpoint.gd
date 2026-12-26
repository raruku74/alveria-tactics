extends RefCounted
## 保存媒体と戦闘盤面の解釈は呼び出し元に残す。1行動ごとに同じスロットを置換。
const State := preload("campaign_state.gd")
const V := preload("campaign_values.gd")
const VERSION := 1

var prep: String = ""
var slot: String = ""


func begin(game: State) -> bool:
	if game.game_over:
		return false
	var saved := game.serialize()
	if saved.is_empty():
		return false
	prep = saved
	slot = ""
	return true


func after_action(game: State, battle_save: String) -> bool:
	if prep.is_empty() or battle_save.is_empty():
		return false
	var current := game.serialize()
	if current.is_empty():
		return false
	slot = JSON.stringify({"version": VERSION, "prep": prep, "campaign": current, "battle": battle_save})
	return true


func resume(game: State, saved_slot: String) -> String:
	var data := V.parse_object(saved_slot)
	if data.get("version") != VERSION or not data.get("prep") is String \
			or not data.get("campaign") is String or not V.identifier(data.get("battle")):
		return ""
	var baseline := State.new(game.catalog)
	if not baseline.restore(data.prep) or baseline.game_over or not game.restore(data.campaign):
		return ""
	prep = data.prep
	slot = saved_slot
	return data.battle


func retry(game: State) -> bool:
	if not game.restore(prep):
		return false
	slot = ""
	return true
