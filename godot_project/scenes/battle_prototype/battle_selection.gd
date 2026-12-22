extends RefCounted
## Shared input state for the schematic board and an external (x, y) picker.
## A selected destination is never written to the model before confirmation.

const Battle := preload("res://scripts/core/battle.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")

var game: Battle
var unit: Unit
var focus: Vector2i = Grid.NONE
var destination: Vector2i = Grid.NONE
var pending: Dictionary = {}
var slot: int = -1
var art: String = ""
var moves: Dictionary = {}
var reach: Dictionary = {}
var danger: Dictionary = {}
var show_danger: bool = false
var hint: String = ""


func _init(battle: Battle) -> void:
	game = battle


func reset() -> void:
	unit = null
	focus = Grid.NONE
	destination = Grid.NONE
	pending = {}
	slot = -1
	art = ""
	moves = {}
	reach = {}
	hint = ""


func refresh_danger() -> void:
	danger = game.danger_zone() if show_danger else {}


func toggle_danger() -> void:
	show_danger = not show_danger
	refresh_danger()


func actionable() -> bool:
	return unit != null and unit.team == "player" and game.state.ready(unit)


func inspect(pos: Vector2i) -> void:
	reset()
	focus = pos
	unit = game.state.unit_at(pos)
	if unit != null:
		slot = unit.equipped
		if actionable():
			moves = game.state.destinations(unit)
		_update_reach()


func select_next() -> void:
	var ready: Array[Unit] = []
	for ally: Unit in game.state.living("player"):
		if game.state.ready(ally):
			ready.append(ally)
	if not ready.is_empty():
		inspect(ready[(ready.find(unit) + 1) % ready.size()].pos)


func _update_reach() -> void:
	reach = {}
	if actionable():
		var origins: Dictionary = moves if destination == Grid.NONE else {destination: 0}
		reach = Actions.range_from(game.state, unit, origins, slot, art)
	elif unit != null and unit.team == "enemy":
		reach = Actions.threat(game.state, unit)


func art_choices() -> Array[String]:
	var choices: Array[String] = [""]
	if unit != null:
		for id: String in unit.arts:
			if unit.can_use_art(id, slot):
				choices.append(id)
	return choices


func selectable_slots() -> Array[int]:
	var slots: Array[int] = []
	if unit != null:
		for i: int in unit.inventory.size():
			if not unit.weapon(i).is_empty():
				slots.append(i)
	return slots


func cycle_slot() -> void:
	var slots: Array[int] = selectable_slots()
	if not actionable() or slots.is_empty():
		return
	slot = slots[(slots.find(slot) + 1) % slots.size()]
	if not unit.can_use_art(art, slot):
		art = ""
	_refresh_preview()


func cycle_art() -> void:
	if not actionable():
		return
	var choices: Array[String] = art_choices()
	art = choices[(choices.find(art) + 1) % choices.size()]
	_refresh_preview()


func _refresh_preview() -> void:
	hint = ""
	_update_reach()
	var target: Vector2i = pending.get("target", Grid.NONE)
	pending = {}
	if target != Grid.NONE and _target(target):
		return
	if destination != Grid.NONE:
		pending = game.preview(unit.id, destination, Grid.NONE, slot)


func pick(pos: Vector2i) -> bool:
	if not game.state.grid.cells.has(pos) or game.state.result != "" or game.state.phase != "player":
		return false
	hint = ""
	if actionable():
		if not pending.is_empty() and pos == (pending.to if pending.kind == "wait" else pending.target):
			return confirm()
		if pending.get("canto_area", {}).has(pos):
			pending = game.preview(unit.id, pending.to, pending.target, slot, art, pos)
			return false
		if moves.has(pos):
			destination = pos
			pending = game.preview(unit.id, pos, Grid.NONE, slot)
			_update_reach()
			return false
		if _target(pos):
			return false
		var other: Unit = game.state.unit_at(pos)
		if other == null or other.team != unit.team:
			if pending.get("target", Grid.NONE) != Grid.NONE:
				back()
			hint = "射程外です。移動先か装備を選び直してください"
			return false
	inspect(pos)
	return false


## Direct target taps prefer a short walk. Explicitly picking a blue tile locks
## that firing square, so changing equipment can never silently move the unit.
func _target(pos: Vector2i) -> bool:
	if not reach.has(pos):
		return false
	var best: Vector2i = destination
	if best == Grid.NONE:
		var cost: int = 2147483647
		for dest: Vector2i in moves:
			if moves[dest] >= cost:
				continue
			if not Actions.forecast_from(game.state, unit, dest, pos, slot, art).is_empty():
				cost = moves[dest]
				best = dest
	if best == Grid.NONE:
		return false
	var plan: Dictionary = game.preview(unit.id, best, pos, slot, art)
	if plan.is_empty():
		return false
	pending = plan
	return true


func confirm() -> bool:
	if not actionable():
		return false
	if pending.is_empty():
		return pick(unit.pos)
	var command: Dictionary = pending
	if not game.act(unit.id, command.to, command.target, command.slot, command.art, command.get("canto", Grid.NONE)):
		reset()
		return false
	reset()
	return true


func back() -> void:
	hint = ""
	if pending.is_empty():
		reset()
		return
	var was_wait: bool = pending.kind == "wait"
	pending = {}
	if was_wait:
		destination = Grid.NONE
	_refresh_preview()


func overlays() -> Dictionary:
	var warnings: Dictionary = {}
	var linked: Dictionary = {}
	for enemy: Unit in game.state.living("enemy"):
		for cell: Vector2i in enemy.stance.get("area", []):
			warnings[cell] = enemy.id
		if unit != null and unit.squad != "" and unit.squad == enemy.squad:
			linked[enemy.pos] = true
	return {
		"selected": focus, "move": moves, "range": reach, "danger": danger,
		"origin_locked": destination != Grid.NONE,
		"healing": unit != null and unit.weapon(slot).get("kind", "") == "heal",
		"path": pending.get("path", []), "target": pending.get("target", Grid.NONE),
		"canto": pending.get("canto_area", {}), "canto_to": pending.get("canto", Grid.NONE),
		"warnings": warnings, "squad": linked
	}
