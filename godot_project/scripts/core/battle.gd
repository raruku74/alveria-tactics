extends RefCounted
## Public, synchronous chapter controller. A proposed move, action and optional
## Canto form ONE command. A UI can animate events between enemy_step() calls.

const Data := preload("res://scripts/core/battle_data.gd")
const State := preload("res://scripts/core/battle_state.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const AI := preload("res://scripts/core/enemy_ai.gd")
const ACCESSORY := -2 # supply_from: deposit the worn accessory
const UNEQUIP := Unit.UNEQUIP # wait / equip_from: leave the weapon slot empty

signal changed(events: Array)

var data: Data
var state: State
var history: Array = []
var rewinds: int = 0


func _init(path: String = Data.CHAPTER) -> void:
	data = Data.new(path)
	if data.error == "":
		state = State.new(data)
		rewinds = int(data.map.objectives.rewind_uses)


func preview(id: String, to: Vector2i, target: Vector2i = Grid.NONE, slot: int = -1,
		art: String = "", canto: Vector2i = Grid.NONE, nominal: bool = true) -> Dictionary:
	var unit: Unit = state.units.get(id)
	if state.phase != "player" or not state.ready(unit):
		return {}
	var area: Dictionary = state.destinations(unit)
	if not area.has(to):
		return {}
	var plan: Dictionary = Actions.forecast_from(state, unit, to, target, slot, art, nominal)
	if plan.is_empty():
		return {}
	plan.cost = area[to]
	plan.path = state.grid.path(unit.pos, to, unit.job.movement, plan.cost, state.occupancy(unit))
	plan.canto_area = state.canto(unit, to, plan.cost) if target != Grid.NONE and plan.kind != "item" else {}
	if plan.kind == "attack":
		if plan.end_pos != to:
			plan.canto_area.clear()
		plan.canto_area.erase(plan.target_end_pos)
	if canto != Grid.NONE:
		if not plan.canto_area.has(canto):
			return {}
		plan.canto = canto
	if state.grid.chests.has(to) and not state.grid.chests[to].locked:
		plan.reward = data.reward_id(state.grid.chests[to])
	return plan


## Only the command parameters cross the trust boundary. Never execute numbers
## from an old forecast or a panel modified by the caller.
func act(id: String, to: Vector2i, target: Vector2i = Grid.NONE, slot: int = -1,
		art: String = "", canto: Vector2i = Grid.NONE) -> bool:
	var plan: Dictionary = preview(id, to, target, slot, art, canto)
	if plan.is_empty():
		return false
	_execute(plan)
	return true


## Explicit move + lever action. Walking through the cell never activates it.
func divert(id: String) -> bool:
	if not data.map.has("diversion") or state.diverted:
		return false
	var plan := preview(id, Data.position_of(data.map.diversion))
	if plan.is_empty():
		return false
	plan.kind = "divert"
	_execute(plan)
	return true


func escort_preview() -> Dictionary:
	return state.escort_preview()


## Approach and signal are one action, with a single checkpoint.
func set_escort_wait(id: String, escort_id: String, paused: bool, to: Vector2i = Grid.NONE) -> bool:
	if not state.escorts.has(escort_id) or not state.units.has(id):
		return false
	var escort: Unit = state.units[escort_id]
	if not state.deployed(escort) or state.escorts[escort_id].paused == paused:
		return false
	if to == Grid.NONE:
		to = state.units[id].pos
	if Grid.distance(to, escort.pos) != 1:
		return false
	var plan := preview(id, to)
	if plan.is_empty():
		return false
	plan.kind = "escort_order"
	plan.other = escort_id
	plan.paused = paused
	_execute(plan)
	return true


func _bridge_plan(id: String, bridge_id: String) -> Dictionary:
	if not state.bridge_clear(bridge_id):
		return {}
	return preview(id, state.bridges[bridge_id].lever)


func can_toggle_bridge(id: String, bridge_id: String) -> bool:
	return not _bridge_plan(id, bridge_id).is_empty()


func toggle_bridge(id: String, bridge_id: String) -> bool:
	var plan := _bridge_plan(id, bridge_id)
	if plan.is_empty():
		return false
	plan.kind = "bridge"
	plan.bridge = bridge_id
	_execute(plan)
	return true


func _execute(plan: Dictionary) -> void:
	_record(plan.unit, plan.kind, plan.get("other", plan.get("bridge", "")), plan.to)
	Actions.resolve(state, plan)
	state.check_capture()
	if state.phase == "player":
		var attacked: Unit = state.units.get(plan.get("other", "")) if plan.kind in ["attack", "status"] else null
		AI.alert(state, attacked)
	changed.emit(state.events)


func end_turn() -> bool:
	if state.phase != "player" or state.result != "":
		return false
	_record("", "end")
	state.advance_escorts()
	if state.result == "":
		AI.alert(state)
		state.change_phase()
	changed.emit(state.events)
	return true


## Returns false when there is no enemy command left. Idle units never add
## meaningless rewind points, and the final phase transition is automatic.
func enemy_step() -> bool:
	if state.phase != "enemy" or state.result != "":
		return false
	var plan: Dictionary = AI.choose(state)
	if plan.is_empty():
		state.events = []
		state.change_phase()
		changed.emit(state.events)
		return false
	_execute(plan)
	return true


func _record(id: String, kind: String, target: String = "", dest: Vector2i = Grid.NONE) -> void:
	# Serialize an immutable checkpoint once. A suspend save can then copy
	# the previous actions as buffers instead of walking every unit again.
	var bytes: PackedByteArray = var_to_bytes(state.snapshot())
	history.append({
		"unit": id, "kind": kind, "turn": state.turn, "phase": state.phase,
		"other": target, "to": dest,
		"size": bytes.size(), "bytes": bytes.compress(FileAccess.COMPRESSION_FASTLZ)
	})
	state.events = []


## The use count lives outside the snapshots. Replaying a command restores the
## exact RNG stream but cannot refund any previous rewind.
func rewind(index: int = -1) -> bool:
	if index == -1:
		index = history.size() - 1
	if rewinds <= 0 or index < 0 or index >= history.size():
		return false
	var entry: Dictionary = history[index]
	var bytes: PackedByteArray = entry.bytes.decompress(entry.size, FileAccess.COMPRESSION_FASTLZ)
	if bytes.size() != entry.size:
		return false
	state.restore(bytes_to_var(bytes))
	history.resize(index)
	rewinds -= 1
	# Repaint from the restored state without replaying the preceding action.
	changed.emit([])
	return true


func danger_zone() -> Dictionary:
	return Actions.danger(state)


## Queries never commit a move. Commands recheck the current board and slots
## before recording a single rewind point for movement plus transfer.
func _transfer_cost(unit: Unit, to: Vector2i) -> int:
	if state.phase != "player" or not state.ready(unit):
		return -1
	return state.destinations(unit).get(to, -1)


func _partner(unit: Unit, to: Vector2i, ally: Unit) -> bool:
	return ally != null and ally != unit and ally.team == "player" and ally.alive() and not state.escorts.has(ally.id) \
			and Grid.distance(to, ally.pos) == 1


func trade_partners(id: String, to: Vector2i) -> Array[String]:
	var partners: Array[String] = []
	var unit: Unit = state.units.get(id)
	if _transfer_cost(unit, to) >= 0:
		for ally: Unit in state.units.values():
			if _partner(unit, to, ally):
				partners.append(ally.id)
	return partners


func _start_transfer(unit: Unit, to: Vector2i, cost: int, kind: String, other: String) -> void:
	_record(unit.id, kind, other, to)
	if not unit.move_locked:
		unit.move_spent = cost
		unit.canto_left = state.canto_budget(unit, cost)
		unit.move_locked = true
		if unit.pos != to:
			unit.pos = to
			state.events.append({"kind": "move", "unit": unit.id, "to": to})


func _finish_transfer(unit: Unit, event: Dictionary) -> bool:
	state.events.append(event)
	# Resolve the selected slots first. A chest on the destination can then
	# fill a vacant slot or overflow to the convoy without invalidating indices.
	state.collect(unit)
	AI.alert(state)
	changed.emit(state.events)
	return true


func _valid_slot(unit: Unit, slot: int) -> bool:
	if slot == -1:
		return unit.inventory.size() < data.rules.max_items
	return slot >= 0 and slot < unit.inventory.size()


## A nonnegative slot gives its item. -1 receives into a free slot.
func trade(id: String, to: Vector2i, ally_id: String, slot_a: int, slot_b: int) -> bool:
	var unit: Unit = state.units.get(id)
	var ally: Unit = state.units.get(ally_id)
	var cost: int = _transfer_cost(unit, to)
	if cost < 0 or not _partner(unit, to, ally) or (slot_a == -1 and slot_b == -1) \
			or not _valid_slot(unit, slot_a) or not _valid_slot(ally, slot_b):
		return false
	var a: Dictionary = unit.inventory[slot_a] if slot_a >= 0 else {}
	var b: Dictionary = ally.inventory[slot_b] if slot_b >= 0 else {}
	_start_transfer(unit, to, cost, "trade", ally_id)
	unit.exchange_slot(slot_a, b)
	ally.exchange_slot(slot_b, a)
	return _finish_transfer(unit, {"kind": "trade", "unit": id, "target": ally_id,
			"give": a.get("id", ""), "take": b.get("id", "")})


## Commit movement but keep the action. For cancellable equipment use preview + wait.
func equip_from(id: String, to: Vector2i, slot: int) -> bool:
	var unit: Unit = state.units.get(id)
	var cost: int = _transfer_cost(unit, to)
	if cost < 0:
		return false
	if slot == UNEQUIP:
		if unit.equipped < 0:
			return false
	elif slot < 0 or unit.weapon(slot).is_empty() or (slot == 0 and unit.equipped == 0):
		return false
	_start_transfer(unit, to, cost, "trade", id)
	unit.equip_front(slot)
	return _finish_transfer(unit, {"kind": "trade", "unit": id, "target": id,
			"give": "", "take": unit.weapon().get("id", "")})


func can_supply(id: String, to: Vector2i) -> bool:
	var unit: Unit = state.units.get(id)
	return _transfer_cost(unit, to) >= 0 and state.convoy_access(unit, to)


## Unlike supply(), keep the action available. -1 means no item on that
## side. Accessories use their dedicated slot, even when all five slots are full.
func supply_from(id: String, to: Vector2i, give: int, take: int) -> bool:
	var unit: Unit = state.units.get(id)
	var cost: int = _transfer_cost(unit, to)
	if cost < 0 or not state.convoy_access(unit, to) or take < -1 or take >= state.convoy.size():
		return false
	var incoming: Dictionary = state.convoy[take] if take >= 0 else {}
	var accessory: bool = incoming.get("accessory", false)
	var outgoing: Dictionary = {}
	if accessory or give == ACCESSORY:
		if give not in [-1, ACCESSORY] or (give == ACCESSORY and unit.accessory_id == ""):
			return false
		if take >= 0 and (not accessory or not data.accessories.has(incoming.id)):
			return false
		if unit.accessory_id != "":
			outgoing = {"id": unit.accessory_id, "accessory": true}
	else:
		if (give == -1 and take == -1) or not _valid_slot(unit, give):
			return false
		if take >= 0 and not data.weapons.has(incoming.id) and not data.items.has(incoming.id):
			return false
		if give >= 0:
			outgoing = unit.inventory[give]
	_start_transfer(unit, to, cost, "supply", state.hero_id)
	if accessory or give == ACCESSORY:
		unit.accessory_id = incoming.get("id", "")
	else:
		unit.exchange_slot(give, incoming)
	if take == -1:
		state.convoy.append(outgoing)
	elif outgoing.is_empty():
		state.convoy.remove_at(take)
	else:
		state.convoy[take] = outgoing
	return _finish_transfer(unit, {"kind": "supply", "unit": id, "target": state.hero_id,
			"give": outgoing.get("id", ""), "take": incoming.get("id", "")})


## In-battle supply commands. Only ready allies at the protagonist's square
## or one tile away may transfer an item. Swaps consume the unit's action.
func supply(id: String, give: int, take: int) -> bool:
	var unit: Unit = state.units.get(id)
	if not state.ready(unit) or not state.convoy_access(unit):
		return false
	if give < -1 or give >= unit.inventory.size() or take < -1 or take >= state.convoy.size():
		return false
	var accessory: bool = take != -1 and state.convoy[take].get("accessory", false)
	if give == -1 and (take == -1 or (not accessory and unit.inventory.size() >= data.rules.max_items)):
		return false
	if accessory:
		if give != -1:
			return false
		_record(id, "supply")
		var old: String = unit.accessory_id
		unit.accessory_id = state.convoy.pop_at(take).id
		if old != "":
			state.convoy.append({"id": old, "accessory": true})
	else:
		_record(id, "supply")
		var stay_unarmed := unit.unarmed_by_choice()
		if give != -1:
			state.convoy.append(unit.inventory.pop_at(give))
		if take != -1:
			unit.inventory.append(state.convoy.pop_at(take))
		if not stay_unarmed:
			unit.select_available()
	unit.acted = true
	state.events.append({"kind": "supply", "unit": id})
	changed.emit(state.events)
	return true


func repair(id: String, ally_id: String, slot: int) -> bool:
	var engineer: Unit = state.units.get(id)
	var ally: Unit = state.units.get(ally_id)
	if not state.ready(engineer) or engineer.repairs <= 0 or ally == null or not ally.alive() \
			or engineer.team != ally.team or Grid.distance(engineer.pos, ally.pos) > 1:
		return false
	if slot < 0 or slot >= ally.inventory.size():
		return false
	var item: Dictionary = ally.inventory[slot]
	if not data.weapons.has(item.id):
		return false
	var weapon: Dictionary = data.weapons[item.id]
	if weapon.kind != "physical" or weapon.get("brave", false) or Unit.repairable(weapon) \
			or item.uses <= 0 or item.uses >= weapon.uses:
		return false
	_record(id, "repair")
	var amount: int = mini(int(weapon.uses) - int(item.uses), clampi(floori(weapon.uses * 0.25), 3, 8))
	item.uses += amount
	engineer.repairs -= 1
	engineer.acted = true
	state.events.append({"kind": "repair", "unit": id, "target": ally_id, "amount": amount})
	changed.emit(state.events)
	return true
