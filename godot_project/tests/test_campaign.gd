extends RefCounted

const Catalog := preload("res://scripts/campaign/campaign_catalog.gd")
const V := preload("res://scripts/campaign/campaign_values.gd")
const State := preload("res://scripts/campaign/campaign_state.gd")
const Unit := preload("res://scripts/campaign/campaign_unit.gd")
const Promotion := preload("res://scripts/campaign/campaign_promotion.gd")
const Inventory := preload("res://scripts/campaign/campaign_inventory.gd")
const Checkpoint := preload("res://scripts/campaign/campaign_checkpoint.gd")
const Growth := preload("res://scripts/campaign/campaign_growth.gd")
const FIXTURES := "res://scripts/campaign/fixtures/r03"

var checks: int = 0
var failures: int = 0
var catalog := Catalog.new()


func _init() -> void:
	catalog.load_files(FIXTURES.path_join("classes_master.json"), FIXTURES.path_join("weapons_items_master.json"))


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("    FAIL ", message)


func eq(value: Variant, expected: Variant, message: String) -> void:
	check(value == expected, "%s (got %s, expected %s)" % [message, str(value), str(expected)])


func test_catalog() -> bool:
	eq(catalog.error, "", "R03 validation")
	eq([catalog.classes.size(), catalog.skills.size(), catalog.weapons.size(),
			catalog.accessories.size(), catalog.items.size(), catalog.arts.size()],
			[105, 210, 149, 17, 7, 13], "all tables")
	eq(catalog.gear.size(), 173, "distinct inventory IDs")
	return true


func _masters() -> Array:
	return [V.read_object(FIXTURES.path_join("classes_master.json")),
			V.read_object(FIXTURES.path_join("weapons_items_master.json")), V.read_object(Catalog.DEFAULT_RULES)]


func _reject(tables: Array, label: String) -> void:
	var data := Catalog.new()
	check(not data.configure(tables[0], tables[1], tables[2]) and data.error != "", label)


func test_catalog_rejects_inconsistent_references() -> bool:
	var source := _masters()
	var bad := source.duplicate(true)
	bad[0].classes.lord.promotes_to.append("unknown")
	_reject(bad, "missing target")
	bad = source.duplicate(true)
	bad[0].classes.master_lord.promotes_from.clear()
	_reject(bad, "asymmetric route")
	bad = source.duplicate(true)
	bad[0].classes.master_lord.promotion_item = "?"
	_reject(bad, "missing seal")
	bad = source.duplicate(true)
	bad[0].classes.master_lord.rank_requirement.rank = "Z"
	_reject(bad, "rank letter")
	bad = source.duplicate(true)
	bad[0].classes.lord.rank_caps.sword = "S"
	_reject(bad, "tier limit")
	bad = source.duplicate(true)
	bad[0].classes.lord.class_skill = "lord_mastery"
	_reject(bad, "skill type")
	bad = source.duplicate(true)
	bad[0].classes.lord.stat_caps.erase("hp")
	_reject(bad, "incomplete stat")
	bad = source.duplicate(true)
	bad[1].weapons.iron_sword.uses = 0
	_reject(bad, "durability")
	bad = source.duplicate(true)
	bad[1].weapons.iron_sword.class_only = ["?"]
	_reject(bad, "class restriction")
	bad = source.duplicate(true)
	bad[1].items.iron_sword = bad[1].items.vulnerary
	_reject(bad, "ambiguous inventory ID")
	bad = source.duplicate(true)
	bad[1].combat_arts.aim.cost = -1
	_reject(bad, "art cost")
	bad = source.duplicate(true)
	bad[2].support.A.points = 1
	_reject(bad, "non-increasing bond thresholds")
	return true


func test_all_r03_classes_and_gear() -> bool:
	var game := State.new(catalog)
	for id: String in catalog.classes:
		var job: Dictionary = catalog.classes[id]
		var u: Unit = game.enlist(id, id, "individual", {"level": job.level_requirement,
				"gender": job.get("gender", ""), "unlocks": [job.get("unlock", "open")]})
		check(u != null and u.valid(), "recruit " + id)
		eq(u.slots()[1], job.class_skill, id)
		eq(u.stats(), job.base_stats, id)
	for id: String in catalog.gear:
		check(game.inventory.grant(id), id)
		var item: Dictionary = game.inventory.convoy.back()
		check(game.inventory.valid_item(item), id)
		eq(game.shop.stock.get(id, 0), {"limited": 1, "unlimited": -1, "none": 0}[catalog.shop_mode(id)], id)
	var saved := game.serialize()
	var copy := State.new(catalog)
	check(copy.restore(saved), "restore whole catalog roster")
	eq(copy.serialize(), saved, "all R03 entries")
	return true


func test_level_cap_fixed_carry_and_stat_cap() -> bool:
	var game := State.new(catalog, "fixed", 719)
	check(game.enlist("invalid", "lord", "p", {"level": 0}) == null, "Lv0")
	check(game.enlist("invalid", "lord", "p", {"level": 51}) == null, "Lv51")
	check(game.enlist("invalid", "lord", "p", {"cap_mod": {"str": 4}}) == null, "above modifier range")
	check(game.enlist("invalid", "lord", "p", {"cap_mod": {"hp": -3}}) == null, "below modifier range")
	var unit := game.enlist("a", "lord", "p", {"growth": {"hp": 35, "str": 45, "lck": 205},
			"cap_mod": {"hp": -2, "str": 3}})
	eq(unit.level, 1, "initial level")
	eq(unit.rate("str"), 50, "growth includes class")
	eq(unit.cap("str"), 25, "positive cap mod")
	eq(unit.cap("hp"), 40, "negative cap mod")
	var before: int = game.growth.rng.state
	eq(game.growth.award(unit, -5), [], "negative EXP")
	eq(game.growth.award(unit, 99), [], "99")
	eq(unit.exp, 99, "retained EXP")
	var first := game.growth.award(unit, 1)
	eq(first[0].gains, {"lck": 2}, "over 100%")
	eq(unit.carry.hp, 35, "first carry")
	eq(game.growth.award(unit, 250).size(), 2, "multi level")
	eq([unit.level, unit.exp, unit.value("hp"), unit.carry.hp], [4, 50, 25, 5], "carry 105")
	eq(game.growth.award(unit, 99999).size(), 46, "truncated at 50")
	eq([unit.level, unit.exp, unit.value("hp"), unit.value("str")], [50, 0, 40, 25], "caps")
	eq(game.growth.award(unit, 100), [], "cap stays final")
	eq(game.growth.rng.state, before, "fixed consumes no RNG")
	var empty := game.enlist("empty", "lord", "p")
	var event: Dictionary = game.growth.award(empty, 100)[0]
	check(event.gains.is_empty() and not event.retried, "no rescue in fixed mode")
	return true


func test_random_zero_retry_once_and_single_pin() -> bool:
	# HP 以外を上限に置き、独立した乱数列の消費位置と突き合わせる。
	var capped: Dictionary = {}
	for stat: String in catalog.stats:
		if stat != "hp":
			capped[stat] = catalog.classes.lord.stat_caps[stat] - catalog.classes.lord.base_stats[stat]
	var witnessed: Dictionary = {}
	for initial: int in 64:
		var ref := RandomNumberGenerator.new()
		ref.seed = initial
		var retry: bool = ref.randi_range(0, 99) >= 50
		var pin: bool = not retry or ref.randi_range(0, 99) < 50
		var engine := Growth.new("random", initial)
		var unit := Unit.new(catalog)
		check(unit.setup("a", "lord", "p", {"gains": capped, "growth": {"hp": 50}}), "one roll")
		var result: Dictionary = engine.award(unit, 100)[0]
		eq(result.retried, retry, "rescue iff no gains")
		eq(result.gains, {"hp": 1} if pin else {}, "rescue outcome")
		eq(engine.rng.state, ref.state, "no extra RNG")
		witnessed[[retry, pin]] = true
	eq(witnessed.size(), 3, "zero twice / zero then one / one immediately")
	return true


func test_promotion_window_and_seal_atomicity() -> bool:
	var game := State.new(catalog)
	for level: int in [14, 15, 20, 21]:
		var unit := game.enlist(str(level), "lord", "personal", {"level": level,
				"proficiency": {"sword": 6000}})
		eq(Promotion.eligible(unit, "master_lord"), level in [15, 20], "advanced window")
	var early: Unit = game.units["14"]
	var ready: Unit = game.units["15"]
	check(not game.change_class("15", "master_lord"), "missing seal")
	game.inventory.grant("advanced_seal")
	var before := game.serialize()
	check(not game.change_class("14", "master_lord"), "too early")
	check(not game.change_class("15", "hero"), "different tree")
	check(not game.change_class("15", "conqueror_king"), "no tier skip")
	eq(game.serialize(), before, "failed promotion no cost")
	check(game.inventory.withdraw(early, 0), "carry seal")
	check(not game.change_class("15", "master_lord"), "no borrowing from another unit")
	check(game.inventory.deposit(early, 0), "return seal")
	ready.proficiency.sword = 5999
	check(not game.change_class("15", "master_lord"), "below C")
	ready.proficiency.sword = 6000
	check(game.change_class("15", "master_lord"), "advance from convoy")
	eq(game.inventory.convoy.size(), 0, "seal consumed")
	eq([ready.level, ready.exp, ready.highest_tier], [15, 0, 2], "continuous level")
	var special := game.enlist("no_cc", "dancer", "p", {"level": 20, "branches": ["mercenary"]})
	check(not Promotion.eligible(special, "mercenary"), "special class stays special")
	return true


func test_floor_lateral_and_both_tiers() -> bool:
	var game := State.new(catalog, "fixed")
	var unit := game.enlist("a", "mercenary", "p", {"level": 15, "growth": {"hp": 45,
			"str": 45, "mag": 50, "spd": 45}, "proficiency": {"sword": 13000}, "gains": {"skl": 9}})
	game.inventory.grant("advanced_seal")
	game.inventory.withdraw(unit, 0)
	check(game.change_class("a", "hero"), "held seal")
	eq(unit.bag, [], "remove proof from bag")
	eq([unit.value("hp"), unit.value("str")], [34, 16], "first floor = new base + 7 - 2")
	eq(unit.gains.skl, 9, "no reduction above floor")
	eq(unit.value("mag"), unit.job().base_stats.mag, "non-key excluded")
	# 新しい主要能力 spd にも保証しない。既存の獲得値はそのまま。
	var gains: Dictionary = unit.gains.duplicate()
	check(game.change_class("a", "ranger"), "lateral sibling")
	eq(unit.gains, gains, "no new floor on lateral")
	eq(unit.value("spd"), unit.job().base_stats.spd, "speed not raised")
	check(game.change_class("a", "hero"), "lateral return")
	eq(unit.gains, gains, "no farming")
	eq(unit.value("hp"), 34, "class bases reversible")
	var upper := game.enlist("b", "hero", "p", {"level": 29, "growth": {"hp": 40},
			"proficiency": {"sword": 25000}})
	game.inventory.grant("master_seal")
	check(not game.change_class("b", "champion"), "Lv29")
	game.growth.award(upper, 100)
	upper.proficiency.sword = 24999
	check(not game.change_class("b", "champion"), "249.99 below single A")
	upper.proficiency.sword = 25000
	check(game.change_class("b", "champion"), "Lv30 A")
	eq(upper.highest_tier, 3, "master recorded")
	eq(upper.gains.hp, 13, "second tier floor round(14.5)-2")
	eq(game.inventory.convoy.size(), 0, "master seal consumed once")
	return true


func test_rank_thresholds_fraction_and_caps() -> bool:
	var game := State.new(catalog)
	var unit := game.enlist("rank", "lord", "p", {"talents": ["sword"]})
	eq(Promotion.rank(unit, "sword"), "E", "0")
	check(not Promotion.can_equip(unit, "iron_sword"), "D item at E")
	check(Promotion.train(unit, "sword", "hit"), "aptitude hit")
	eq(Promotion.points(unit, "sword"), 2.3, "x1.15")
	check(not Promotion.train(unit, "lance", "hit"), "cannot train unavailable family")
	check(not Promotion.train(unit, "sword", "unknown"), "unknown action")
	for i: int in 8:
		Promotion.train(unit, "sword", "counter")
	eq(Promotion.rank(unit, "sword"), "D", "20.70")
	check(Promotion.can_equip(unit, "iron_sword"), "D item at D")
	eq(unit.proficiency.sword, 2070, "exact fractions")
	for i: int in 60:
		Promotion.train(unit, "sword", "hit")
	eq(unit.proficiency.sword, 13000, "base stops at B")
	check(not Promotion.train(unit, "sword", "kill"), "no hidden overflow")
	var upper := game.enlist("upper", "master_lord", "p", {"level": 15, "proficiency": {"sword": 24999}})
	Promotion.train(upper, "sword", "follow_up")
	eq(upper.proficiency.sword, 25000, "advanced A")
	var top := game.enlist("top", "conqueror_king", "p", {"level": 30})
	var marks := [0, 20, 60, 130, 250, 430]
	for i: int in marks.size():
		top.proficiency.sword = marks[i] * 100
		eq(Promotion.rank(top, "sword"), Catalog.RANKS[i], "threshold")
		if i > 0:
			top.proficiency.sword -= 1
			eq(Promotion.rank(top, "sword"), Catalog.RANKS[i - 1], "one hundredth below")
	Promotion.train(top, "sword", "art")
	eq(top.proficiency.sword, 43000, "master S")
	var caster := game.enlist("staff", "cleric", "p")
	Promotion.train(caster, "staff", "staff")
	eq(caster.proficiency.staff, 300, "staff")
	return true


func test_rank_expressions_and_light_dark_exclusion() -> bool:
	var game := State.new(catalog)
	var ranger := game.enlist("r", "ranger", "p", {"level": 30, "proficiency": {"sword": 13000, "bow": 5999}})
	check(not Promotion.eligible(ranger, "commando_general"), "B+below C")
	ranger.proficiency.bow = 6000
	check(Promotion.eligible(ranger, "commando_general"), "B+C")
	var spell := game.enlist("s", "spell_fencer", "p", {"level": 30,
			"proficiency": {"sword": 13000, "ice": 12999}, "unlocks": ["hidden"]})
	check(not Promotion.eligible(spell, "spellblade"), "B+B required")
	spell.proficiency.ice = 13000
	check(Promotion.eligible(spell, "spellblade"), "group anima B")
	spell.unlocks.clear()
	check(not Promotion.eligible(spell, "spellblade"), "hidden branch")
	var axe := game.enlist("b", "berserker", "p", {"level": 30, "proficiency": {"axe": 25000}})
	check(Promotion.eligible(axe, "warmaster"), "one of two A ranks")
	var mage := game.enlist("m", "mage", "p", {"level": 15, "proficiency": {"wind": 6000}})
	check(Promotion.eligible(mage, "sage"), "elemental C")
	check(game.enlist("x", "cleric", "p", {"proficiency": {"dark": 0}}) == null, "opposite rank E")
	check(game.enlist("y", "dark_mage", "p", {"talents": ["light"]}) == null, "opposite talent")
	var shadow := game.enlist("z", "dark_mage", "p", {"branches": ["cleric"]})
	check(Promotion.can_equip(shadow, "mire_tome"), "native element")
	check(not Promotion.can_equip(shadow, "training_light_tome"), "opposing element")
	check(not game.change_class(shadow.id, "cleric"), "lifetime exclusivity")
	return true


func test_mastery_and_five_slots() -> bool:
	var game := State.new(catalog)
	var unit := game.enlist("a", "mercenary", "fixed", {"level": 15, "proficiency": {"sword": 6000}})
	eq(unit.slots(), ["fixed", "mercenary_class", "", "", ""], "fixed slots")
	check(not Promotion.practice(unit, false), "invalid action")
	check(not Promotion.equip(unit, ["mercenary_mastery"]), "not learned")
	game.inventory.grant("advanced_seal")
	var earned: Array = []
	for job: String in ["mercenary", "hero", "ranger"]:
		if unit.job_id != job:
			check(game.change_class("a", job), "job switch")
		var mastery: String = unit.job().mastery_skill
		for i: int in catalog.skills[mastery].mastery_count - 1:
			check(Promotion.practice(unit, true), "valid action")
		check(not unit.learned(mastery), "one short")
		check(Promotion.practice(unit, true) and unit.learned(mastery), "mastered")
		check(not Promotion.practice(unit, true), "saturated")
		earned.append(mastery)
		check(Promotion.equip(unit, earned), "learned slots")
	eq(unit.slots(), ["fixed", "ranger_class", "mercenary_mastery", "hero_mastery", "ranger_mastery"], "5 slots")
	check(not Promotion.equip(unit, ["mercenary_class"]), "no transfer")
	check(not Promotion.equip(unit, ["fixed"]), "no personal")
	check(not Promotion.equip(unit, [earned[0], earned[0]]), "no duplicates")
	check(not Promotion.equip(unit, earned + ["lord_mastery"]), "no 4th free slot")
	eq(unit.free_skills, earned, "unchanged")
	return true


func _give(game: State, unit: Unit, id: String) -> bool:
	return game.inventory.grant(id) and game.inventory.withdraw(unit, game.inventory.convoy.size() - 1)


func test_slots_loss_and_retreat() -> bool:
	var game := State.new(catalog)
	var unit := game.enlist("lost", "lord", "p")
	var retreat := game.enlist("guest", "lord", "p", {"role": "retreat"})
	var inv := game.inventory
	for id: String in ["iron_sword", "fire_tome", "heal_staff", "vulnerary", "door_key"]:
		check(_give(game, unit, id), "ordinary slot " + id)
	check(_give(game, unit, "buckler"), "dedicated slot")
	check(not _give(game, unit, "chest_key"), "bag full")
	check(not _give(game, unit, "hit_ring"), "accessory full")
	eq(inv.convoy.size(), 2, "neither item lost")
	check(inv.deposit(unit, Inventory.ACCESSORY) and inv.withdraw(unit, 1), "swap accessory via convoy")
	check(inv.deposit(unit, 4) and inv.withdraw(unit, 0), "withdraw after deposit")
	check(not inv.deposit(unit, -2) and not inv.withdraw(unit, -1), "reject negative indexes")
	check(inv.spend(unit, 0, 7), "partial durability")
	var owned := unit.bag.duplicate(true) + [unit.accessory.duplicate()]
	var total := inv.convoy.duplicate(true) + owned
	check(game.fallen("lost"), "lost")
	check(unit.lost and not unit.injured and not unit.available(), "permanent loss")
	eq(inv.convoy, total, "all 5+1 exactly returned")
	eq([unit.bag, unit.accessory], [[], {}], "no duplication")
	check(not game.fallen("lost") and not inv.withdraw(unit, 0), "no repeat or reuse")
	check(inv.withdraw(retreat, 0) and inv.withdraw(retreat, 0), "retreat gear")
	check(game.fallen("guest"), "injured retreat")
	check(not retreat.lost and retreat.injured and not retreat.available(), "permanent injury")
	eq(inv.convoy.size(), total.size(), "same recovery")
	eq(game.growth.award(retreat, 100), [], "no EXP")
	return true


func test_breakage_and_repair() -> bool:
	var game := State.new(catalog)
	var unit := game.enlist("a", "lord", "p")
	var inv := game.inventory
	for id: String in ["iron_sword", "fire_tome", "heal_staff", "vulnerary"]:
		_give(game, unit, id)
		var maximum: int = catalog.gear[id].uses
		check(not inv.spend(unit, 0, maximum + 1), "overdraw")
		check(inv.spend(unit, 0, maximum - 1), "one use remains")
		inv.deposit(unit, 0)
		check(not game.shop.repair(0), "normal repair denied")
		inv.withdraw(unit, 0)
		check(inv.spend(unit, 0), "last charge")
		eq(unit.bag, [], "destroyed")
	for id: String in ["regalia", "regalia_staff"]:
		var wielder := game.enlist(id, "lord", "p")
		_give(game, wielder, id)
		check(inv.spend(wielder, 0, catalog.weapons[id].uses), "spend last charge")
		check(inv.broken(wielder.bag[0]), "broken retained")
		eq(inv.might(wielder.bag[0]), catalog.weapons[id].broken_might, "broken might")
		check(not inv.spend(wielder, 0), "cannot spend again")
		inv.deposit(wielder, 0)
		check(not game.shop.repair(0), "insufficient funds")
		game.shop.credit(catalog.rules.repair_cost)
		check(game.shop.repair(0), "repair")
		eq([inv.convoy[0].uses, game.shop.gold], [catalog.weapons[id].uses, 0], "full repair at cost")
		eq(inv.might(inv.convoy[0]), catalog.weapons[id].might, "original might")
		check(not game.shop.repair(0), "intact")
		check(inv.withdraw(wielder, 0), "return to owner")
	return true


func test_economy_and_restock() -> bool:
	var game := State.new(catalog, "fixed", 100, 100000)
	var shop := game.shop
	for id: String in ["iron_sword", "steel_sword", "fire_tome", "heal_staff", "door_key", "vulnerary"]:
		check(shop.buy(id) and shop.buy(id), "basic stock")
		eq(shop.stock[id], -1, "unlimited")
	for id: String in ["silver_sword", "armorslayer", "killer_sword", "brave_sword", "warp_staff",
			"advanced_seal", "master_seal", "buckler", "hit_ring"]:
		check(shop.buy(id), "limited " + id)
		var gold: int = shop.gold
		check(not shop.buy(id), "sold out")
		eq(shop.gold, gold, "no overdraft")
		eq(shop.stock[id], 0, "exhausted")
	check(not shop.buy("regalia") and not shop.buy("member_card") and not shop.buy("?"), "unavailable")
	var gold: int = shop.gold
	check(game.clear_chapter("ch1", 1000, 200), "clear")
	eq(shop.gold, gold + 1200, "reward plus bonus")
	check(shop.buy("warp_staff"), "chapter refill")
	check(not game.clear_chapter("ch1", 1000, 200), "no double payment")
	eq(shop.stock.warp_staff, 0, "no duplicate refill")
	eq(game.cleared, ["ch1"], "history")
	var empty := State.new(catalog)
	check(not empty.shop.buy("killer_sword"), "no money")
	eq([empty.shop.stock.killer_sword, empty.inventory.convoy.size()], [1, 0], "no side effect")
	return true


func test_sell_proportional_and_round_down() -> bool:
	var game := State.new(catalog)
	var unit := game.enlist("a", "lord", "p")
	_give(game, unit, "killer_sword")
	game.inventory.spend(unit, 0, 7)
	game.inventory.deposit(unit, 0)
	eq(game.shop.sell_price(game.inventory.convoy[0]), 422, "1300 * 13 / 40 = 422.5")
	check(game.shop.sell(0), "sell")
	eq(game.shop.gold, 422, "gold after sale")
	check(not game.shop.sell(0), "cannot sell twice")
	game.inventory.grant("buckler")
	check(game.shop.sell(0), "sell accessory")
	eq(game.shop.gold, 722, "accessory half")
	game.inventory.grant("member_card")
	check(not game.shop.sell(0) and not game.inventory.broken(game.inventory.convoy[0]), "permanent key item")
	return true


func _bond(game: State, a: String, b: String, steps: int) -> void:
	check(game.support.add(a, b, 1000), "bank points")
	for i: int in steps:
		check(game.support.unlock(b, a), "one conversation per rank")


func test_support_distance_and_mutual_lock() -> bool:
	var game := State.new(catalog)
	for id: String in ["a", "b", "c", "d"]:
		game.enlist(id, "lord", "p")
	var support := game.support
	check(not support.add("a", "a", 1) and not support.add("a", "?", 1), "partner required")
	check(not support.add("b", "a", -1), "no negative points")
	check(support.add("b", "a", 29) and not support.unlock("a", "b"), "below C")
	eq(support.bonus("a", "b", 1), {}, "no conversation yet")
	check(support.add("a", "b", 1) and support.unlock("b", "a"), "C")
	eq(support.pair("a", "b"), {"rank": "C", "points": 30}, "single symmetrical pair")
	eq(support.bonus("a", "b", 1), {"hit": 5}, "adjacent")
	eq(support.bonus("b", "a", 3), {"hit": 2}, "at radius")
	eq(support.bonus("a", "b", 4), {}, "out of range")
	eq(support.bonus("a", "b", 0), {}, "not same cell")
	_bond(game, "a", "b", 2)
	_bond(game, "c", "a", 3)
	_bond(game, "b", "d", 3)
	eq(support.total("a", {"b": 1, "c": 2}), {"hit": 15, "avoid": 11}, "multiple A bonuses")
	check(support.unlock("a", "b"), "S")
	eq([support.partner("a"), support.partner("b")], ["b", "a"], "mutual")
	check(not support.unlock("c", "a") and not support.unlock("b", "d"), "both locked")
	eq(support.pair("c", "a").rank, "A", "A still allowed")
	_bond(game, "c", "d", 4)
	check(not support.unlock("a", "b"), "no further rank")
	game.fallen("a")
	eq(support.bonus("a", "b", 1), {}, "inactive")
	eq(support.partner("b"), "a", "does not erase history")
	check(not support.add("a", "b", 1), "no farming after loss")
	return true


func test_custom_catalog_personal_and_non_regalia_s() -> bool:
	# マスターのID、表示名、補正・保証、在庫、価格、修理費を一括差し替え。
	var tables := _masters()
	var jobs: Dictionary = tables[0]
	var goods: Dictionary = tables[1]
	var rules: Dictionary = tables[2]
	var job: Dictionary = jobs.classes.lord
	jobs.classes.erase("lord")
	jobs.classes["custom"] = job
	job.name = "別の兵種"
	job.growth_bonus.hp = 24
	jobs.classes.master_lord.promotes_from = ["custom"]
	jobs.classes.master_lord.promotion_floor = {"hp": 47, "str": 80}
	jobs.skills.lord_class.source_class = "custom"
	jobs.skills.lord_mastery.source_class = "custom"
	goods.items["token"] = goods.items.advanced_seal
	goods.items.erase("advanced_seal")
	for entry: Dictionary in jobs.classes.values():
		if entry.promotion_item == "advanced_seal":
			entry.promotion_item = "token"
	var weapon: Dictionary = goods.weapons.iron_sword.duplicate()
	goods.weapons = {"unique": weapon, "ordinary": goods.weapons.iron_sword}
	goods.weapons.ordinary.rank = "S"
	weapon.merge({"name": "新しい専用装備", "personal": true, "uses": 7, "broken_might": 0,
			"price": 713, "shop": "limited", "stock": 2, "repair_cost": 3301,
			"opens_after": 1, "restock_every": 2}, true)
	rules.support.C.adjacent.hit = 13
	weapon["owner_id"] = "u"
	var data := Catalog.new()
	var loaded := data.configure(jobs, goods, rules)
	check(loaded, data.error)
	if not loaded:
		return false
	var game := State.new(data, "fixed", 0, 5000)
	var unit := game.enlist("u", "custom", "p", {"level": 15, "proficiency": {"sword": 6000}})
	eq(unit.rate("hp"), 24, "new growth")
	check(not game.shop.buy("unique"), "not available yet")
	game.clear_chapter("start")
	check(game.shop.buy("unique"), "new ID")
	eq([game.shop.gold, game.shop.stock.unique], [4287, 1], "custom pricing and quantity")
	game.inventory.withdraw(unit, 0)
	check(game.inventory.spend(unit, 0, 7), "personal break")
	eq(game.inventory.might(unit.bag[0]), 0, "custom broken might")
	game.inventory.deposit(unit, 0)
	check(game.shop.repair(0), "personal repair")
	eq([game.shop.gold, game.inventory.convoy[0].uses], [986, 7], "custom repair terms")
	_give(game, unit, "ordinary")
	check(game.inventory.spend(unit, 0, 40) and unit.bag.is_empty(), "plain S is not regalia")
	game.clear_chapter("second")
	eq(game.shop.stock.unique, 1, "skip restock")
	game.clear_chapter("third")
	eq(game.shop.stock.unique, 2, "custom interval")
	game.inventory.grant("token")
	check(game.change_class("u", "master_lord"), "new seal ID")
	eq([unit.value("hp"), unit.value("str")], [47, unit.cap("str")], "custom floor with caps")
	game.enlist("v", "custom", "p")
	check(Promotion.can_equip(unit, "unique"), "personal weapon owner")
	game.units.v.proficiency.sword = 6000
	check(not Promotion.can_equip(game.units.v, "unique"), "exclusive ownership")
	_bond(game, "u", "v", 1)
	eq(game.support.bonus("u", "v", 1), {"hit": 13}, "custom support")
	var saved := game.serialize()
	check(game.restore(saved), "alternate catalog save")
	check(not State.new(catalog).restore(saved), "different catalog rejected")
	return true


func _campaign(mode: String) -> State:
	var game := State.new(catalog, mode, 908765432123456789, 20000)
	var unit := game.enlist("a", "mercenary", "personal", {"level": 14, "talents": ["sword"],
			"proficiency": {"sword": 6000}, "growth": {"hp": 58, "str": 41, "spd": 39},
			"personal_base": {"lck": 2}, "cap_mod": {"str": -1}})
	game.enlist("b", "cleric", "heal")
	game.enlist("c", "fighter", "fight")
	var lost := game.enlist("d", "archer", "shoot")
	var guest := game.enlist("e", "mage", "magic", {"role": "retreat"})
	_give(game, unit, "iron_sword")
	_give(game, unit, "hit_ring")
	game.inventory.spend(unit, 0, 9)
	_give(game, lost, "regalia")
	game.inventory.spend(lost, 0, 25)
	_give(game, guest, "buckler")
	_give(game, guest, "door_key")
	game.growth.award(unit, 147)
	Promotion.train(unit, "sword", "miss")
	for i: int in 25:
		Promotion.practice(unit, true)
	Promotion.equip(unit, ["mercenary_mastery"])
	game.shop.buy("advanced_seal")
	check(game.change_class("a", "hero"), "promotion before save")
	game.clear_chapter("開幕", 300)
	game.clear_chapter("第二章", 2000, 330)
	game.shop.buy("brave_sword")
	_bond(game, "a", "b", 4)
	_bond(game, "c", "a", 3)
	game.fallen("d")
	game.fallen("e")
	return game


func test_complete_round_trip_and_resume_growth() -> bool:
	for mode: String in ["random", "fixed"]:
		var game := _campaign(mode)
		var text := game.serialize()
		var copy := State.new(catalog)
		check(copy.restore(text), "round trip " + mode)
		eq(copy.snapshot(), game.snapshot(), "all fields")
		check(copy.serialize() == text, "byte-identical canonical JSON")
		eq(copy.growth.rng.seed, 908765432123456789, "large seed")
		eq(copy.growth.rng.state, game.growth.rng.state, "exact RNG state")
		eq(copy.units.a.proficiency.sword, 6115, "fractional WEXP")
		eq(copy.units.a.exp, 47, "partial EXP")
		eq(copy.units.a.free_skills, ["mercenary_mastery"], "equipped skills")
		eq(copy.units.a.highest_tier, 2, "promotion")
		eq(copy.units.a.bag[0].uses, 31, "partial uses")
		eq(copy.units.a.accessory.id, "hit_ring", "accessory")
		eq(copy.inventory.convoy[0].id, "brave_sword", "purchase before loss")
		eq(copy.inventory.convoy[1].id, "regalia", "regalia recovered after purchase")
		check(copy.inventory.broken(copy.inventory.convoy[1]), "broken in storage")
		eq(copy.shop.stock.brave_sword, 0, "no refill on load")
		eq(copy.cleared, ["開幕", "第二章"], "ordered history")
		check(copy.units.d.lost and copy.units.e.injured, "both inactive flags")
		check(not copy.support.unlock("c", "a"), "S lock survives")
		eq(copy.growth.award(copy.units.a, 953), game.growth.award(game.units.a, 953), "continued growth")
		check(copy.serialize() == game.serialize(), "same state after continuation")
		copy.inventory.deposit(copy.units.a, 0)
		eq(game.units.a.bag.size(), 1, "no alias")
	return true


func test_invalid_load_is_atomic() -> bool:
	var game := _campaign("fixed")
	var original := game.serialize()
	var cases: Array = ["", "{", "[]", "null", "{}"]
	var fields: Array = [
		[["version"], 2], [["seed"], "123x"], [["rng"], 0], [["gold"], -1], [["gold"], 1.25],
		[["mode"], "?"], [["cleared"], ["x", "x"]], [["stock", "hit_ring"], 99],
		[["units", "a", "id"], "x"], [["units", "a", "exp"], 100],
		[["units", "a", "job_id"], "missing"], [["units", "a", "highest_tier"], 1],
		[["units", "a", "free_skills"], ["mercenary_class"]], [["units", "a", "carry", "hp"], 100],
		[["units", "a", "accessory"], {"id": "door_key", "uses": 1}],
		[["units", "b", "proficiency", "dark"], 0], [["units", "a", "bag", 0, "uses"], 0],
		[["units", "d", "bag"], [{"id": "door_key", "uses": 1}]], [["convoy", 0, "uses"], 26],
		[["support", "a", "c", "rank"], "S"], [["support", "a", "b", "points"], 0],
		[["support", "a", "unknown"], {"points": 35, "rank": "C"}]
	]
	for entry: Array in fields:
		var record := game.snapshot()
		var cursor: Variant = record
		for i: int in entry[0].size() - 1:
			cursor = cursor[entry[0][i]]
		cursor[entry[0].back()] = entry[1]
		cases.append(JSON.stringify(record))
	for i: int in cases.size():
		check(not game.restore(cases[i]), "reject invalid save %d" % i)
		check(game.serialize() == original, "no mutation on failure %d" % i)
	return true


func test_single_suspend_and_retry() -> bool:
	var game := State.new(catalog, "random", 39, 1200)
	var critical := game.enlist("vip", "lord", "p", {"role": "critical"})
	var prep := game.serialize()
	var checkpoint := Checkpoint.new()
	check(checkpoint.begin(game), "prep")
	game.growth.award(critical, 100)
	check(checkpoint.after_action(game, "opaque-action-1"), "first action")
	var first := checkpoint.slot
	check(game.fallen("vip") and game.game_over, "critical fall")
	check(not game.clear_chapter("blocked"), "no clear after defeat")
	check(checkpoint.after_action(game, "opaque-action-2"), "second action")
	check(checkpoint.slot != first and not checkpoint.slot.contains("opaque-action-1"), "overwrite")
	var resumed := State.new(catalog)
	var recovered := Checkpoint.new()
	eq(recovered.resume(resumed, checkpoint.slot), "opaque-action-2", "latest battle payload")
	eq(resumed.snapshot(), game.snapshot(), "latest campaign")
	check(recovered.retry(resumed), "retry")
	eq(resumed.serialize(), prep, "precise prep including RNG")
	eq(recovered.slot, "", "slot cleared")
	return true


func test_basic_save() -> bool:
	var game := State.new(catalog)
	var unit: Unit = game.enlist("a", "lord", "personal")
	check(unit != null, "new unit")
	var data: String = game.serialize()
	check(not data.is_empty(), "save")
	check(game.restore(data), "load")
	eq(game.serialize(), data, "canonical save")
	return true
