extends "res://tests/test_suite.gd"

const Suspend := preload("res://scripts/core/battle_suspend.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const SHEET := "res://scenes/ch01_playable_hd2d/data/chapter_screens.json"
const HERO := "protag_sword"
const LANCE := "ally_lance"
const BRIDGE := Vector2i(6, 7)
const FOE := Vector2i(6, 6)


func _bridge() -> Battle:
	var b := Battle.new()
	b.state.units[HERO].pos = Vector2i(7, 7)
	return b


func _locked(b: Battle, unit: Unit, to: Vector2i) -> void:
	eq(unit.pos, to, "position committed")
	check(unit.move_locked and not unit.acted and b.state.ready(unit), "locked but ready")
	eq(b.state.destinations(unit), {to: 0}, "no other destination")


func test_move_and_trade() -> bool:
	var b := _bridge()
	var a: Unit = b.state.units[LANCE]
	var h: Unit = b.state.units[HERO]
	h.acted = true
	a.inventory[1].uses = 4
	var before := b.state.snapshot()
	eq(b.trade_partners(LANCE, BRIDGE), [HERO], "from proposed destination including acted partner")
	eq(b.state.snapshot(), before, "query is pure")
	check(b.trade(LANCE, BRIDGE, HERO, 1, -1), "give after move")
	_locked(b, a, BRIDGE)
	eq(a.move_spent, 3, "path cost")
	eq(h.inventory[1], {"id": "javelin", "uses": 4}, "exact item")
	check(h.acted and not h.move_locked, "partner's turn unchanged")
	eq([b.history[0].kind, b.history[0].unit, b.history[0].other, b.history[0].to],
			["trade", LANCE, HERO, BRIDGE], "history")
	eq([b.state.events[0].kind, b.state.events[1].kind], ["move", "trade"], "move then trade")
	check(b.trade(LANCE, BRIDGE, HERO, -1, 1), "take back")
	eq(a.inventory[1].uses, 4, "uses preserved")
	check(b.trade(LANCE, BRIDGE, HERO, 0, 0), "swap both weapons")
	eq(a.inventory[0].id, "iron_sword", "replaced in place")
	eq(a.equipped, 1, "fallback javelin")
	eq(h.equipped, -1, "cannot equip lance")
	check(b.trade(LANCE, BRIDGE, HERO, 0, 0), "swap back")
	eq(h.weapon().id, "iron_sword", "arm previously unarmed")
	eq(a.weapon().id, "javelin", "existing equipped weapon retained")
	check(b.trade(LANCE, BRIDGE, HERO, 0, -1), "remove earlier slot")
	eq(a.equipped, 0, "equipped index adjusted")
	eq(a.durability(), 4, "same javelin")
	eq(a.move_spent, 3, "no movement refund")
	return true


func test_rejections_are_atomic() -> bool:
	var b := _bridge()
	var s := b.state
	var a: Unit = s.units[LANCE]
	var h: Unit = s.units[HERO]
	var before := s.snapshot()
	check(not b.trade(LANCE, a.pos, HERO, 0, 0), "not adjacent")
	check(not b.trade(LANCE, BRIDGE, "e_a1_axe", 0, 0), "enemy")
	check(not b.trade(LANCE, BRIDGE, LANCE, 0, 1), "no self trade")
	check(not b.trade(LANCE, h.pos, HERO, 0, 0), "occupied")
	check(not b.trade(LANCE, BRIDGE, "unknown", 0, 0), "missing partner")
	check(not b.trade("unknown", BRIDGE, HERO, 0, 0), "missing actor")
	for slots: Array in [[-1, -1], [-2, 0], [0, -2], [2, 0], [0, 1]]:
		check(not b.trade(LANCE, BRIDGE, HERO, slots[0], slots[1]), "invalid slots")
	check(not b.can_supply(LANCE, a.pos), "out of range")
	check(not b.supply_from(LANCE, a.pos, 0, -1), "far supply")
	check(not b.can_supply(HERO, Vector2i(-1, 0)), "outside map")
	eq(s.snapshot(), before, "rejected actions change nothing")
	h.pos = Vector2i(7, 1)
	check(not b.trade(LANCE, Vector2i(7, 2), HERO, 0, 0), "unreachable even if adjacent")
	h.pos = Vector2i(7, 7)
	h.hp = 0
	check(not b.trade(LANCE, BRIDGE, HERO, 0, 0), "fallen partner")
	check(not b.can_supply(LANCE, BRIDGE), "fallen hero")
	h.hp = int(h.stats.hp)
	for reason: String in ["acted", "sleep", "dead", "spawn", "enemy", "terminal"]:
		s.restore(before)
		match reason:
			"acted": a.acted = true
			"sleep": a.statuses.sleep = 1
			"dead": a.hp = 0
			"spawn": a.spawn_turn = s.turn
			"enemy": s.phase = "enemy"
			"terminal": s.result = "victory"
		check(b.trade_partners(LANCE, BRIDGE).is_empty(), reason)
		check(not b.trade(LANCE, BRIDGE, HERO, 0, 0), reason)
		check(not b.supply_from(LANCE, BRIDGE, 0, -1), reason)
	eq(b.history.size(), 0, "no fake actions")
	return true


func test_full_bags_and_equipment_order() -> bool:
	var b := Battle.new()
	var h: Unit = b.state.units[HERO]
	var a: Unit = b.state.units[LANCE]
	while h.inventory.size() < 5:
		h.inventory.append(b.data.new_item("vulnerary"))
	while a.inventory.size() < 5:
		a.inventory.append(b.data.new_item("concoction"))
	var before := b.state.snapshot()
	check(not b.trade(HERO, h.pos, LANCE, 0, -1), "cannot give into full bag")
	check(not b.trade(HERO, h.pos, LANCE, -1, 0), "cannot take into full bag")
	check(not b.equip_from(LANCE, a.pos, 3), "not a weapon")
	check(not b.equip_from(LANCE, a.pos, 0), "no-op")
	eq(b.state.snapshot(), before, "not locked on failure")
	check(b.trade(HERO, h.pos, LANCE, 4, 4), "full bags can swap")
	eq([h.inventory[4].id, a.inventory[4].id], ["concoction", "vulnerary"], "two-way consumables")
	check(b.equip_from(LANCE, a.pos, 1), "switch weapon")
	_locked(b, a, a.home)
	eq([a.inventory[0].id, a.equipped, a.inventory[1].id], ["javelin", 0, "iron_lance"], "front")
	check(b.rewind(), "undo equip")
	eq(a.weapon().id, "iron_lance", "original equipment")
	return true


func test_lock_attack_and_rewind() -> bool:
	var b := _bridge()
	var s := b.state
	var a: Unit = s.units[LANCE]
	var before := s.snapshot()
	check(b.trade(LANCE, BRIDGE, HERO, 1, -1), "trade")
	var locked := s.snapshot()
	check(not b.act(LANCE, a.home), "no cancel")
	check(not b.act(LANCE, Vector2i(6, 8)), "cannot move again")
	check(not b.trade(LANCE, Vector2i(7, 8), HERO, 0, 0), "cannot move via another trade")
	check(not b.supply_from(LANCE, Vector2i(7, 8), 0, -1), "cannot move via convoy")
	eq(s.snapshot(), locked, "failed moves atomic")
	check(b.act(LANCE, a.pos, FOE), "attack after trade")
	check(a.acted, "attack ends action")
	eq(b.history.size(), 2, "two checkpoints")
	check(b.rewind(), "undo attack")
	eq(s.snapshot(), locked, "including events, equipment and RNG")
	_locked(b, a, BRIDGE)
	check(b.rewind(), "undo trade")
	eq(s.snapshot(), before, "before movement")
	check(not a.move_locked and a.move_spent == 0, "lock cleared on rewind")
	return true


func test_trade_item_wait_and_phase() -> bool:
	for use_item: bool in [true, false]:
		var b := _bridge()
		var a: Unit = b.state.units[LANCE]
		b.state.units[HERO].inventory.append(b.data.new_item("vulnerary"))
		a.hp -= 12
		check(b.trade(LANCE, BRIDGE, HERO, -1, 1), "receive")
		if use_item:
			check(b.act(LANCE, BRIDGE, BRIDGE, 2), "use received item")
			eq(a.hp, int(a.stats.hp) - 2, "healing")
			eq(a.inventory[2].uses, 2, "spent one")
		else:
			check(b.act(LANCE, BRIDGE), "wait")
		check(a.acted and not b.supply_from(LANCE, BRIDGE, 0, -1), "finished")
		check(b.end_turn(), "end phase")
		b.state.change_phase()
		check(not a.acted and not a.move_locked and a.move_spent == 0, "next turn unlocked")
		check(b.state.destinations(a).has(a.home), "can move back next turn")
	return true


func test_canto_and_staff() -> bool:
	var b := _bridge()
	var a: Unit = b.state.units[LANCE]
	a.job = b.data.jobs.cavalier
	a.stats.mov = 4
	check(b.trade(LANCE, BRIDGE, HERO, 1, -1), "cavalry trades")
	check(b.trade(LANCE, BRIDGE, HERO, -1, 1), "trade twice")
	b.state.convoy.append({"id": "march_ring", "accessory": true})
	check(b.supply_from(LANCE, BRIDGE, -1, 0), "equip movement bonus")
	eq(b.state.movement_budget(a), 5, "march ring active")
	eq(a.canto_left, 1, "no retroactive movement credit")
	var step := Vector2i(6, 8)
	check(not b.act(LANCE, BRIDGE, Grid.NONE, -1, "", step), "no wait canto")
	var attack := b.preview(LANCE, BRIDGE, FOE)
	check(attack.canto_area.has(step) and not attack.canto_area.has(Vector2i(6, 9)), "one point left")
	check(b.act(LANCE, BRIDGE, FOE, 0, "", step), "attack canto")
	eq(a.pos, step, "canto after combat")
	b = _bridge()
	var u: Unit = b.state.units.ally_cleric
	u.pos = Vector2i(6, 10)
	b.state.units[LANCE].pos = Vector2i(8, 9)
	u.job = u.job.duplicate()
	u.job.canto = 2
	u.stats.mov = 3
	var h: Unit = b.state.units[HERO]
	h.hp -= 10
	check(b.trade(u.id, BRIDGE, HERO, -1, 0), "receive before staff")
	var plan := b.preview(u.id, BRIDGE, h.pos)
	eq(plan.kind, "heal", "staff after trade")
	check(plan.canto_area.is_empty(), "movement exhausted")
	check(b.act(u.id, BRIDGE, h.pos), "heal")
	check(u.acted and h.hp == h.stats.hp, "staff ends action")
	return true


func test_stationary_bonus_and_chest() -> bool:
	var b := _bridge()
	var a: Unit = b.state.units[LANCE]
	var h: Unit = b.state.units[HERO]
	arm(a, "siege_crossbow", "crossbowman")
	a.skills = ["archer_class"]
	b.state.units.e_a1_axe.pos = Vector2i(6, 5)
	var target := Vector2i(6, 5)
	var forecast := b.preview(a.id, BRIDGE, target)
	check(b.trade(a.id, BRIDGE, h.id, -1, 0), "move and trade")
	var after := b.preview(a.id, BRIDGE, target)
	eq(after.attack, forecast.attack, "no stationary bonus after movement")
	check(b.act(a.id, BRIDGE, target), "fire")
	eq(b.state.units.e_a1_axe.hp, forecast.target_hp, "actual damage")
	b = Battle.new()
	h = b.state.units[HERO]
	h.pos = Vector2i(11, 4)
	var chest := Vector2i(11, 1)
	for i: int in 3:
		h.inventory.append(b.data.new_item("vulnerary"))
	b.state.convoy.append(b.data.new_item("elixir"))
	var before := b.state.snapshot()
	check(b.supply_from(HERO, chest, -1, 0), "convoy on treasure")
	eq(h.inventory.size(), 5, "no overflow")
	eq(h.inventory[4].id, "elixir", "chosen withdrawal")
	eq(b.state.convoy, [b.data.new_item("armorslayer")], "treasure sent to convoy")
	check(b.rewind(), "rewind treasure")
	eq(b.state.snapshot(), before, "treasure, supply, activation and move restored")
	return true


func test_convoy_after_movement() -> bool:
	var b := _bridge()
	var s := b.state
	var h: Unit = s.units[HERO]
	var a: Unit = s.units[LANCE]
	s.convoy = [b.data.new_item("elixir"), b.data.new_item("iron_lance")]
	var before := s.snapshot()
	check(not b.can_supply(a.id, a.pos) and b.can_supply(a.id, BRIDGE), "walk to protagonist")
	check(b.can_supply(h.id, Vector2i(7, 9)), "hero follows own move")
	check(not b.can_supply(h.id, a.pos), "no occupied destination")
	for pair: Array in [[-1, -1], [-3, 0], [2, 0], [0, -2], [0, 2], [Battle.ACCESSORY, -1]]:
		check(not b.supply_from(a.id, BRIDGE, pair[0], pair[1]), "bad inventory operation")
	eq(s.snapshot(), before, "no premature move")
	check(b.supply_from(a.id, BRIDGE, 0, 0), "swap from adjacent tile")
	_locked(b, a, BRIDGE)
	eq([b.history[0].kind, b.history[0].other, b.history[0].to], ["supply", HERO, BRIDGE], "history")
	eq(a.inventory[0].id, "elixir", "received")
	eq(a.weapon().id, "javelin", "reselect")
	eq(s.convoy[0].id, "iron_lance", "deposited")
	check(b.supply_from(a.id, BRIDGE, 1, -1), "deposit")
	eq(a.equipped, -1, "unarmed")
	check(b.supply_from(a.id, BRIDGE, -1, 1), "take")
	eq(a.weapon().id, "iron_lance", "equipped automatically")
	check(b.trade(a.id, BRIDGE, HERO, 0, -1), "trade after supply")
	check(b.act(a.id, BRIDGE, FOE), "attack after supply")
	check(a.acted, "action used")
	check(b.supply_from(h.id, Vector2i(7, 9), 1, -1), "hero supplies self after moving")
	_locked(b, h, Vector2i(7, 9))
	check(b.act(h.id, h.pos), "hero waits")
	return true


func test_accessories_and_legacy_supply() -> bool:
	var b := _bridge()
	var s := b.state
	var u: Unit = s.units[LANCE]
	u.accessory_id = "buckler"
	s.convoy = [{"id": "speed_ring", "accessory": true}, b.data.new_item("elixir")]
	while u.inventory.size() < 5:
		u.inventory.append(b.data.new_item("vulnerary"))
	var before := s.snapshot()
	check(not b.supply_from(u.id, BRIDGE, -1, 1), "bag full")
	check(not b.supply_from(u.id, BRIDGE, 0, 0), "weapon for accessory")
	check(not b.supply_from(u.id, BRIDGE, Battle.ACCESSORY, 1), "accessory for consumable")
	eq(s.snapshot(), before, "no invalid change")
	check(b.supply_from(u.id, BRIDGE, -1, 0), "exchange accessory at capacity")
	_locked(b, u, BRIDGE)
	eq(u.accessory_id, "speed_ring", "new accessory")
	eq(s.convoy[0], {"id": "buckler", "accessory": true}, "old accessory")
	check(b.supply_from(u.id, BRIDGE, Battle.ACCESSORY, -1), "unequip")
	eq(u.accessory_id, "", "empty slot")
	eq(s.convoy.back().id, "speed_ring", "returned")
	check(b.supply_from(u.id, BRIDGE, -1, 0), "equip again")
	eq(u.inventory.size(), 5, "normal bag intact")
	u.hp -= 10
	check(b.act(u.id, BRIDGE, BRIDGE, 2), "can use medicine")
	b = Battle.new()
	var hero: Unit = b.state.units[HERO]
	check(b.supply(HERO, 0, -1), "old method")
	check(hero.acted and not hero.move_locked, "legacy supply still ends turn")
	return true


func _slot() -> String:
	return "user://trade_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _cleanup(path: String) -> void:
	eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK, "remove test slot")


func test_solo_wait_enemy_phase_suspend_and_rewind() -> bool:
	for slot: int in [1, Battle.UNEQUIP]:
		var b := Battle.new()
		var s := b.state
		var actor := s.units[LANCE]
		var enemy := s.units.e_a3_lance
		isolate(s, [actor.id, enemy.id])
		enemy.pos = FOE
		var start := s.snapshot()
		var bag := actor.inventory.duplicate(true)
		check(b.trade_partners(LANCE, BRIDGE).is_empty(), "solo")
		var plan := b.preview(LANCE, BRIDGE, Grid.NONE, slot)
		eq([plan.kind, plan.slot], ["wait", slot], "pending selection")
		eq(s.snapshot(), start, "cancel drops both pending move and equipment")
		check(b.history.is_empty() and b.act(LANCE, BRIDGE, Grid.NONE, slot), "confirm solo wait")
		check(actor.pos == BRIDGE and actor.acted and b.history.size() == 1, "one command")
		var unarmed := slot == Battle.UNEQUIP
		eq(actor.equipped, -1 if unarmed else 0, "persist only real equipment indices")
		eq(actor.inventory, bag if unarmed else [bag[1], bag[0]], "order and uses")
		var waited := s.snapshot()
		var path := _slot()
		eq(Suspend.save(b, path), OK, "save after solo wait")
		var copy := Battle.new()
		check(Suspend.resume(copy, path), "resume solo wait")
		_cleanup(path)
		eq(copy.state.snapshot(), waited, "exact equipment after resume")
		eq(copy.history, b.history, "resume wait checkpoint")
		check(b.end_turn(), "start enemy turn")
		var choice := AI.choose(s)
		eq([choice.kind, choice.other, choice.can_reply, choice.countered],
				["attack", LANCE, not unarmed, not unarmed], "AI sees actual equipped weapon")
		check(not choice.target_broken and choice.counter.is_empty() == unarmed, "no invented break or reply")
		var events := enemy_phase(b)
		var incoming := 0
		var replies := 0
		for event: Dictionary in events:
			if event.kind == "strike":
				incoming += int(event.unit == enemy.id)
				replies += int(event.unit == LANCE)
				if unarmed:
					eq(event["break"], "", "no break")
		check(incoming > 0 and (replies == 0) == unarmed, "actual attack and counter count")
		if unarmed:
			eq([actor.equipped, actor.inventory, actor.broken], [-1, bag, 0], "still unarmed next turn")
		eq(enemy_phase(copy), events, "same strikes and rolls from suspend")
		eq(copy.state.snapshot(), s.snapshot(), "same next turn")
		check(copy.rewind(1), "rewind enemy phase")
		eq(copy.state.snapshot(), waited, "back to equipped or unarmed wait")
		eq(enemy_phase(copy), events, "enemy replay")
		check(copy.rewind(0), "rewind solo wait")
		eq(copy.state.snapshot(), start, "original tile, slots, uses and RNG")
	return true


func test_solo_equip_lock_and_validation() -> bool:
	var b := Battle.new()
	var a := b.state.units[LANCE]
	isolate(b.state, [LANCE, "e_a1_axe"])
	a.inventory.append(b.data.new_item("vulnerary"))
	a.inventory.append(b.data.new_item("iron_sword"))
	a.equipped = 1
	var before := b.state.snapshot()
	for slot: int in [Battle.ACCESSORY, -4, 2, 3, 4]:
		check(not b.act(LANCE, BRIDGE, Grid.NONE, slot), "invalid wait equipment")
		check(not b.equip_from(LANCE, BRIDGE, slot), "invalid equip")
	check(not b.act(LANCE, BRIDGE, FOE, Battle.UNEQUIP), "no unarmed attack")
	check(not b.act(LANCE, BRIDGE, Grid.NONE, Battle.UNEQUIP, "thrust"), "no art on wait")
	check(b.history.is_empty(), "no invalid checkpoints")
	eq(b.state.snapshot(), before, "rejections preserve state")
	check(b.act(LANCE, a.pos), "default wait")
	eq([a.equipped, a.inventory], [1, before.units[LANCE].inventory], "keep slot and order")
	check(b.rewind(), "undo default wait")
	check(b.equip_from(LANCE, BRIDGE, Battle.UNEQUIP), "commit move and disarm")
	_locked(b, a, BRIDGE)
	check(a.equipped == -1 and not b.equip_from(LANCE, BRIDGE, Battle.UNEQUIP), "no duplicate transfer")
	check(not b.act(LANCE, BRIDGE, FOE), "no implicit attack")
	check(b.act(LANCE, BRIDGE, FOE, 1), "explicit weapon attacks after disarm")
	check(a.acted and a.weapon().id == "javelin", "attack equips weapon")
	check(b.rewind() and a.equipped == -1 and a.move_locked, "undo just attack")
	check(b.act(LANCE, BRIDGE) and a.equipped == -1, "default wait keeps unarmed")
	return true


func test_solo_chest_and_supply_preserve_unequip() -> bool:
	var b := Battle.new()
	var hero := b.state.units[HERO]
	hero.pos = Vector2i(11, 4)
	var chest := Vector2i(11, 1)
	check(b.equip_from(HERO, chest, Battle.UNEQUIP), "disarm on chest")
	check(hero.equipped == -1 and hero.inventory[1].id == "armorslayer", "loot without rearming")
	check(b.supply_from(HERO, chest, 1, -1) and hero.equipped == -1, "supply respects unequip")
	check(b.equip_from(HERO, chest, 0) and hero.equipped == 0, "rearm in place")
	check(b.act(HERO, chest, Grid.NONE, Battle.UNEQUIP) and hero.equipped == -1, "unarmed in-place wait")
	return true


func test_suspend_chain() -> bool:
	var b := _bridge()
	var a: Unit = b.state.units[LANCE]
	b.state.convoy = [{"id": "speed_ring", "accessory": true}]
	var initial := b.state.snapshot()
	check(b.trade(LANCE, BRIDGE, HERO, 1, -1), "trade")
	var traded := b.state.snapshot()
	check(b.supply_from(LANCE, BRIDGE, -1, 0), "supply")
	var locked := b.state.snapshot()
	var path := _slot()
	eq(Suspend.save(b, path), OK, "save")
	var copy := Battle.new()
	check(Suspend.resume(copy, path), "load")
	_cleanup(path)
	eq(copy.state.snapshot(), locked, "exact mid-action state")
	eq(copy.history, b.history, "complete compressed history")
	eq(copy.rewinds, b.rewinds, "budget")
	_locked(copy, copy.state.units[LANCE], BRIDGE)
	check(not copy.act(LANCE, a.home), "no cancel after resume")
	check(copy.act(LANCE, BRIDGE, FOE), "attack after resume")
	check(copy.rewind(), "undo attack")
	eq(copy.state.snapshot(), locked, "still locked")
	check(copy.rewind(), "undo convoy")
	eq(copy.state.snapshot(), traded, "before accessory")
	check(copy.rewind(), "undo trade")
	eq(copy.state.snapshot(), initial, "before move and trade")
	eq(copy.rewinds, 0, "three commands")
	return true


## Mirror the chapter's changed -> Link.after connection without a scene or UI.
func _after(events: Array, link: Link, battle_ref: WeakRef) -> void:
	link.after(battle_ref.get_ref(), events)


func test_chapter_victory_and_paired_suspend() -> bool:
	var path := _slot()
	var file := path + ".json"
	var sheet := Link.V.read_object(SHEET)
	var link := Link.new()
	link.open(sheet, file, 90127)
	var depot := link.camp.inventory
	for id: String in ["vulnerary", "buckler", "elixir", "speed_ring", "boots"]:
		check(depot.grant(id), "grant " + id)
	var hero := link.camp.units.elias
	check(depot.withdraw(hero, 0), "pack medicine")
	check(depot.withdraw(hero, 0), "wear shield")
	hero.bag[1].uses = 2
	link.camp.units.celia.bag[1].uses = 7
	check(link.save(), "save preparations")
	var prep := link.camp.serialize()
	var b := Battle.new(Link.CHAPTER)
	link.teach(b)
	link.enter(b)
	b.changed.connect(_after.bind(link, weakref(b)))
	var to := Vector2i(6, 12)
	check(b.trade(HERO, to, LANCE, 1, 1), "move and trade with Celia")
	check(b.supply_from(HERO, to, 1, 0), "javelin for elixir")
	check(b.supply_from(HERO, to, -1, 1), "buckler for ring")
	eq(link.camp.serialize(), prep, "base untouched before victory")
	check(link.keep(b, path), "save campaign side")
	eq(Suspend.save(b, path), OK, "save battle side")
	var loaded := Link.new()
	loaded.open(sheet, file)
	var game := Battle.new(Link.CHAPTER)
	loaded.teach(game)
	check(Suspend.resume(game, path), "resume chapter")
	check(loaded.resume(game, path), "matching ledger and stamp")
	game.changed.connect(_after.bind(loaded, weakref(game)))
	eq(game.state.snapshot(), b.state.snapshot(), "paired state")
	eq(game.history, b.history, "paired history")
	eq(loaded.war.serialize(), link.war.serialize(), "campaign half")
	check(game.rewind(), "undo accessory")
	eq(game.state.units[HERO].accessory_id, "buckler", "equipped before accessory")
	check(game.supply_from(HERO, to, -1, 1), "repeat accessory")
	eq(game.state.snapshot(), b.state.snapshot(), "identical after replay")
	# Isolate the final blow. The normal combat result triggers Link's real victory save.
	var boss: Unit = game.state.units[game.state.boss_id]
	boss.pos = to + Vector2i.LEFT
	boss.hp = 1
	boss.stats.def = 0
	boss.stats.spd = 0
	boss.stats.lck = 0
	check(game.act(HERO, to, boss.pos), "finish chapter")
	eq(game.state.result, "victory", "normal objective")
	var home := Link.new()
	home.open(sheet, file)
	eq(home.camp.serialize(), loaded.camp.serialize(), "victory persisted")
	eq(home.camp.cleared, ["ch01"], "chapter credited")
	eq(home.camp.units.elias.bag[1], {"id": "elixir", "uses": 3}, "supply received")
	eq(home.camp.units.celia.bag[1], {"id": "vulnerary", "uses": 2}, "medicine and uses transferred")
	eq(home.camp.units.elias.accessory, {"id": "speed_ring", "uses": 0}, "worn accessory")
	eq(home.camp.inventory.convoy, [{"id": "boots", "uses": 1}, {"id": "javelin", "uses": 7},
			{"id": "buckler", "uses": 0}], "camp-only item, deposited weapon and old shield")
	for id: String in Link.PARTY:
		var f: Unit = game.state.units[id]
		var p := home.camp.units[Link.PARTY[id]]
		eq(p.bag, f.inventory, "entire bag " + id)
		eq(p.accessory.get("id", ""), f.accessory_id, "accessory " + id)
	for suffix: String in ["", ".campaign", ".json"]:
		_cleanup(path + suffix)
	return true
