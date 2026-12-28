extends RefCounted
## Joins the campaign engine (scripts/campaign) to this chapter. Two states are kept apart:
##   camp   what the camp shows and the file on disk holds; changes with a purchase, and once with a victory
##   war    the same people while they fight; every order has its checkpoint, so a turn back in time takes experience,
##          level-ups and the dice of growth back with it
## A defeat never touches the camp. The core rules know nothing of all this: people get their numbers when a battle
## starts and after every level, their belongings come home with the victory.

signal grew(gains: Array)                ## [{person, unit, amount, exp, level, ups: [{level, gains, stats}]}]

const State := preload("res://scripts/campaign/campaign_state.gd")
const Catalog := preload("res://scripts/campaign/campaign_catalog.gd")
const Person := preload("res://scripts/campaign/campaign_unit.gd")
const Promotion := preload("res://scripts/campaign/campaign_promotion.gd")
const Inventory := preload("res://scripts/campaign/campaign_inventory.gd")
const V := preload("res://scripts/campaign/campaign_values.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Fighter := preload("res://scripts/core/battle_unit.gd")
const PLAN: String = "res://scenes/ch01_playable_hd2d/data/campaign.json"
const CHAPTER: String = "res://scenes/ch01_playable_hd2d/field/data/chapter.json"
const OLD_GEAR: String = "res://scripts/campaign/fixtures/r03/weapons_items_master.json"      ## records of the first version
const USES: String = "res://data/items.json"          ## what can be used up in a battle, and what it does there
const SKILLS: String = "res://data/skills.json"       ## what a skill does in a battle
const FILE: String = "user://ch01_playable_hd2d_campaign.json"
const CONVOY: String = "convoy"
const TRAITS: Dictionary = {"flier": "飛行", "cavalry": "騎馬", "armor": "重装", "monster": "魔物"}
const STAT_WORDS: Dictionary = {"hp": "HP", "str": "力", "mag": "魔力", "skl": "技", "spd": "速さ", "lck": "幸運", "def": "守備", "res": "魔防", "mov": "移動", "hit": "命中", "avoid": "回避", "crit": "必殺", "might": "威力", "crit_avoid": "必殺回避", "damage_reduction": "ダメージ", "post_combat_heal": "戦闘後HP"}
const STATUS_WORDS: Dictionary = {"poison": "毒", "sleep": "睡眠", "silence": "沈黙"}
const PARTY: Dictionary = {"protag_sword": "elias", "ally_lance": "celia", "ally_armor_axe": "bern", "ally_archer": "lutz", "ally_mage": "alma", "ally_cleric": "therese"}

var path: String = FILE
var catalog: Catalog = Catalog.new()
var plan: Dictionary = {}
var uses: Dictionary = {}
var skills: Dictionary = {}
var camp: State
var war: State
var again: bool = false                  ## the next battle repeats the last one from its preparations
var spoils: int = 0                      ## gold of the victory just won
var _sheet: Dictionary = {}
var _prep: String = ""
var _now: String = ""                    ## `war`, written out
var _ledger: Array[String] = []          ## `war` before each entry of the battle's history
var _before: Dictionary = {}


func open(sheet: Dictionary, file: String = FILE, dice: int = 0) -> void:
	path = file
	_sheet = sheet
	plan = V.read_object(PLAN)
	uses = V.read_object(USES)
	skills = V.read_object(SKILLS)
	if not catalog.load_files(plan["classes"], plan["gear"]):
		push_error("キャンペーンのデータを読めません: " + catalog.error)
	if load_file() or _carry_over():
		return
	if FileAccess.file_exists(path):          # never write over a record that could not be read
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path("%s.unread_%d" % [path, int(Time.get_unix_time_from_system())]))
		push_warning("拠点の記録を読めなかったため、別名で残して新しく始めます")
	renew(dice)


## Six people as the chapter's own data describes them, with an empty convoy.
func renew(dice: int = 0) -> void:
	var fresh: Battle = Battle.new(CHAPTER)
	camp = State.new(catalog, "random", dice if dice != 0 else randi(), plan["gold"])
	for id: String in PARTY:
		var f: Fighter = fresh.state.units[id]
		var job: Dictionary = catalog.classes[f.spawn.class_id]
		var own: Dictionary = {}
		for s: String in catalog.stats:
			own[s] = int(f.stats[s]) - int(job["base_stats"][s])
		var known: Dictionary = {}
		for family: String in job["families"]:
			known[family] = roundi(float(f.proficiency.get(family, 0.0)) * 100.0)
		var who: Dictionary = plan["people"][PARTY[id]]
		var p: Person = camp.enlist(PARTY[id], f.spawn.class_id, _sheet["heroes"][PARTY[id]]["skills"][0], {"personal_base": own, "growth": who["growth"], "role": who["role"], "gender": f.spec.get("gender", ""), "proficiency": known})
		if p == null:
			push_error("仲間を登録できません: " + PARTY[id])
			continue
		p.bag = f.inventory.duplicate(true)
		if f.accessory_id != "":
			p.accessory = {"id": f.accessory_id, "uses": 0}
	save()


# --- The file -----------------------------------------------------------------------------------------------

func save() -> bool:
	var text: String = camp.serialize()
	if text == "":
		push_error("拠点の状態が正しくないため保存しませんでした")
		return false
	var bytes: PackedByteArray = text.to_utf8_buffer()
	if not _write(path, bytes):
		push_warning("拠点の記録を保存できませんでした")
		return false
	return true


func load_file() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var s: State = State.new(catalog)
	if not s.restore(FileAccess.get_file_as_string(path)) or not s.units.has_all(PARTY.values()):
		return false
	camp = s
	return true


## A record of the first version names another list of gear. Every thing in it is still sold, so it goes on: only the
## seal, the length of use and the shelves of the shop are brought up to the official list. The original stays beside it.
func _carry_over() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var old: Catalog = Catalog.new()
	var was: State = State.new(old) if old.load_files(plan["classes"], OLD_GEAR) else null
	if was == null or not was.restore(FileAccess.get_file_as_string(path)) or not was.units.has_all(PARTY.values()):
		return false
	var record: Dictionary = was.snapshot()
	record["catalog"] = catalog.signature
	var things: Array = (record["convoy"] as Array).duplicate()
	for p: Dictionary in record["units"].values():
		things.append_array(p["bag"])
	for item: Dictionary in things:
		if not catalog.gear.has(item["id"]):
			return false
		item["uses"] = mini(int(item["uses"]), int(catalog.gear[item["id"]].get("uses", 0)))
	var shelves: State = State.new(catalog)
	for n: int in range(1, was.cleared.size() + 1):
		shelves.shop._restock(n)
	for id: String in shelves.shop.stock:
		var left: int = shelves.shop.stock[id]
		if left >= 0 and int(was.shop.stock.get(id, -1)) >= 0:
			shelves.shop.stock[id] = mini(left, was.shop.stock[id])
	record["stock"] = shelves.shop.stock
	var s: State = State.new(catalog)
	if not s.restore(JSON.stringify(record, "", true, true)):
		return false
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".before_official")) != OK:
		return false
	camp = s
	return save()


static func _write(to: String, bytes: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(to + ".writing", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.flush()
	var good: bool = f.get_error() == OK
	f.close()
	return good and DirAccess.rename_absolute(ProjectSettings.globalize_path(to + ".writing"), ProjectSettings.globalize_path(to)) == OK


# --- Into the battle ----------------------------------------------------------------------------------------

## The battle learns the higher classes; weapons and tools it reads from the official list itself. Always before a
## suspended battle is read: its checksum covers the definitions.
func teach(game: Battle) -> void:
	for id: String in catalog.classes:
		if not game.data.jobs.has(id):
			game.data.jobs[id] = catalog.classes[id].duplicate(true)
			game.data.jobs[id]["id"] = id


func enter(game: Battle) -> void:
	if again and _prep != "":
		if camp.serialize() != _prep:         # a victory that is fought once more has not happened
			camp.restore(_prep)
			save()
	else:
		_prep = camp.serialize()
	again = false
	spoils = 0
	war = State.new(catalog)
	war.restore(_prep)
	for id: String in PARTY:
		var p: Person = war.units[PARTY[id]]
		var f: Fighter = game.state.units[id]
		if not p.available():
			f.hp = 0
			f.lost = "lost"
			f.inventory = []
			f.equipped = -1
			continue
		for i: int in range(p.bag.size() - 1, -1, -1):
			if not game.data.weapons.has(p.bag[i]["id"]) and not handy(p.bag[i]["id"]):
				war.inventory.deposit(p, i)
		_fit(game, f, p)
		f.hp = int(f.stats.hp)
		f.inventory = p.bag.duplicate(true)
		f.accessory_id = p.accessory.get("id", "")
		for family: String in p.proficiency:
			f.proficiency[family] = float(p.proficiency[family]) / 100.0
		f.select_available()
		if not f.set_skills(p.slots().filter(func(s: String) -> bool: return game.data.skills.has(s))):
			push_error("スキルを戦闘へ渡せません: " + PARTY[id])
	var rest: Array = []
	for item: Dictionary in war.inventory.convoy:
		if game.data.weapons.has(item["id"]) or handy(item["id"]):
			game.state.convoy.append(item.duplicate())
		elif game.data.accessories.has(item["id"]):
			game.state.convoy.append({"id": item["id"], "accessory": true})
		else:
			rest.append(item)
	war.inventory.convoy = rest
	_ledger.clear()
	_before = {}
	_now = war.serialize()


func _fit(game: Battle, f: Fighter, p: Person) -> void:
	var s: Dictionary = p.stats()
	for k: String in s:
		f.stats[k] = int(s[k])
	f.job = game.data.jobs[p.job_id]


func _fit_all(game: Battle) -> void:
	for id: String in PARTY:
		_fit(game, game.state.units[id], war.units[PARTY[id]])


# --- During the battle --------------------------------------------------------------------------------------

## After every change of the battle and before it is written down.
func after(game: Battle, events: Array) -> void:
	if game.history.size() < _ledger.size():      # time was turned back
		_now = _ledger[game.history.size()]
		war.restore(_now)
		_ledger.resize(game.history.size())
		_fit_all(game)
		return
	while _ledger.size() < game.history.size():
		_ledger.append(_now)
	for e: Dictionary in events:                  # the scroll of time names the tool; the rules only note that one was used
		if e["kind"] == "item" and not game.history.is_empty():
			game.history[-1]["item"] = e["item"]
	var gains: Array = []
	var earned: Dictionary = _earned(game, events)
	for id: String in earned:
		var f: Fighter = game.state.units[id]
		var p: Person = war.units[PARTY[id]]
		if not f.alive() or p.level >= int(catalog.rules["level_cap"]):
			continue
		var g: Dictionary = {"person": PARTY[id], "unit": id, "amount": earned[id], "exp": p.exp, "level": p.level, "ups": []}
		var stand: Dictionary = p.stats()
		for up: Dictionary in war.growth.award(p, earned[id]):
			g["ups"].append({"level": up["level"], "gains": up["gains"], "stats": stand.duplicate()})
			for k: String in up["gains"]:
				stand[k] += up["gains"][k]
			f.hp += int(up["gains"].get("hp", 0))
		g["exp_after"] = p.exp
		_fit(game, f, p)
		gains.append(g)
	if not game.history.is_empty() and not events.is_empty():
		var last: Dictionary = game.history[-1]
		if PARTY.has(last["unit"]) and last["kind"] in ["attack", "heal", "status"] and earned.has(last["unit"]):
			Promotion.practice(war.units[PARTY[last["unit"]]], true)
	if game.state.result == "victory":
		_come_home(game)
	_now = war.serialize()
	if _now == "":
		push_error("戦闘中のキャンペーン状態が正しくありません")
	if not gains.is_empty():
		grew.emit(gains)


## Experience of one exchange: one sum per person, whoever began it.
func _earned(game: Battle, events: Array) -> Dictionary:
	var e_: Dictionary = plan["exp"]
	var out: Dictionary = {}
	for e: Dictionary in events:
		var id: String = str(e.get("unit", ""))
		if not PARTY.has(id):
			continue
		match e["kind"]:
			"strike":
				var foe: String = e["target"]
				var edge: int = (int(plan["foe_level"].get(foe, plan["foe_level"]["default"])) - war.units[PARTY[id]].level) * int(e_["per_level"])
				var n: int = e_["graze"]
				if e["hit"] and int(e["amount"]) > 0:
					n = maxi(1, int(e_["hit"]) + edge)
					if int(e["hp"]) <= 0:
						n += maxi(1, int(e_["boss" if foe == game.state.boss_id else "kill"]) + edge)
				out[id] = maxi(n, int(out.get(id, 0)))
			"heal", "status":
				out[id] = maxi(int(e_[e["kind"]]), int(out.get(id, 0)))
	return out


## Victory: levels, worn weapons, finds and the reward go to the camp at once, before anything can be closed.
func _come_home(game: Battle) -> void:
	for id: String in PARTY:
		var f: Fighter = game.state.units[id]
		var p: Person = war.units[PARTY[id]]
		if not p.available():
			continue
		p.bag = []
		p.accessory = {}
		for family: String in p.job()["families"]:
			var top: int = int(catalog.rules["rank_thresholds"][p.job()["rank_caps"][family]]) * 100
			p.proficiency[family] = maxi(p.proficiency[family], mini(top, roundi(float(f.proficiency.get(family, 0.0)) * 100.0)))
		if not f.alive():
			war.fallen(PARTY[id])                # the rules have already sent the belongings to the convoy
			continue
		for i: int in range(f.inventory.size()):
			var item: Dictionary = {"id": f.inventory[i]["id"], "uses": int(f.inventory[i]["uses"])}
			if item["uses"] <= 0 and not catalog.repairable(item["id"]):
				continue                         # used up: an ordinary weapon is gone
			if i == f.equipped:
				p.bag.push_front(item)
			else:
				p.bag.append(item)
		if f.accessory_id != "":
			p.accessory = {"id": f.accessory_id, "uses": 0}
	for item: Dictionary in game.state.convoy:
		if int(item.get("uses", 0)) <= 0 and catalog.weapons.has(item["id"]) and not catalog.repairable(item["id"]):
			continue
		war.inventory.convoy.append({"id": item["id"], "uses": int(item.get("uses", 0))})
	if war.clear_chapter(plan["chapter"], plan["reward"]):
		spoils = plan["reward"]
	if camp.restore(war.serialize()):
		save()
	else:
		push_error("戦果を拠点へ引き継げませんでした")


# --- A battle that waits ------------------------------------------------------------------------------------

static func _stamp(game: Battle) -> int:
	return hash([hash(var_to_bytes(game.state.snapshot())), game.history.size(), game.rewinds])


## Written just before the battle's own slot. It keeps the previous entry as well, so whichever battle file survives a
## crash between the two finds its partner here.
func keep(game: Battle, slot: String) -> bool:
	var entry: Dictionary = {"stamp": _stamp(game), "prep": _prep, "war": _now, "ledger": _ledger.duplicate(), "spoils": spoils}
	var raw: PackedByteArray = var_to_bytes({"now": entry, "before": _before})
	_before = entry
	var out: PackedByteArray = PackedByteArray()
	out.resize(8)
	out.encode_u32(0, raw.size())
	out.encode_u32(4, hash(raw))
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return _write(slot + ".campaign", out)


func resume(game: Battle, slot: String) -> bool:
	var all: PackedByteArray = FileAccess.get_file_as_bytes(slot + ".campaign") if FileAccess.file_exists(slot + ".campaign") else PackedByteArray()
	if all.size() <= 8 or all.decode_u32(0) > 67108864:
		return false
	var raw: PackedByteArray = all.slice(8).decompress(all.decode_u32(0), FileAccess.COMPRESSION_ZSTD)
	if raw.size() != all.decode_u32(0) or hash(raw) != all.decode_u32(4):
		return false
	var both: Variant = bytes_to_var(raw)
	if not both is Dictionary:
		return false
	for k: String in ["now", "before"]:
		var e: Dictionary = both.get(k, {})
		if e.get("stamp") != _stamp(game):
			continue
		var s: State = State.new(catalog)
		if not s.restore(e["war"]) or (e["ledger"] as Array).size() != game.history.size():
			continue
		war = s
		_prep = e["prep"]
		_now = e["war"]
		_ledger.assign(e["ledger"])
		spoils = e["spoils"]
		_before = e
		_fit_all(game)
		return true
	return false


# --- In the camp --------------------------------------------------------------------------------------------
# Every order returns "" or the reason why not, and is written down at once.

func person(id: String) -> Person:
	return camp.units.get(id)


func definition(id: String) -> Dictionary:
	return catalog.gear[id]


func usable(id: String, gear: String) -> bool:
	return camp.units.has(id) and catalog.weapons.has(gear) and Promotion.can_equip(camp.units[id], gear)


## The weapon a person will hold: the first one in the bag they can use.
func in_hand(id: String) -> int:
	var p: Person = person(id)
	if p != null:
		for i: int in range(p.bag.size()):
			if usable(id, p.bag[i]["id"]):
				return i
	return -1


func hold(id: String, slot: int) -> String:
	var p: Person = person(id)
	if p == null or slot < 0 or slot >= p.bag.size():
		return "選び直してください"
	if not usable(id, p.bag[slot]["id"]):
		return "いまの兵種や熟練度では装備できません"
	p.bag.push_front(p.bag.pop_at(slot))
	save()
	return ""


func give(id: String, slot: int) -> String:
	var p: Person = person(id)
	if p == null or not camp.inventory.deposit(p, slot):
		return "預けられません"
	save()
	return ""


func take(id: String, index: int) -> String:
	var p: Person = person(id)
	if p == null or not p.available():
		return "この人には渡せません"
	if index < 0 or index >= camp.inventory.convoy.size():
		return "選び直してください"
	var item: Dictionary = camp.inventory.convoy[index]
	if catalog.items.has(item["id"]) and not handy(item["id"]):
		return "戦闘で使わない品は輸送隊で保管します"
	if not camp.inventory.withdraw(p, index):
		return "装身具の枠がふさがっています" if catalog.accessories.has(item["id"]) else "所持品がいっぱいです"
	save()
	return ""


## A tool that is used up in a battle and may therefore be carried: the rest stays in the convoy.
func handy(id: String) -> bool:
	return catalog.items.has(id) and uses.has(id)


## What a tool does, in one short phrase.
func tool_words(id: String) -> String:
	var b: Dictionary = catalog.rules.get("boosters", {}).get(id, {})
	if not b.is_empty():
		return "%sを永久に+%d" % [STAT_WORDS[b["stat"]], int(b["amount"])]
	return catalog.items[id].get("description", "")


## What a permanent booster would do for somebody: {stat, now, then, room, no}. {} = not a booster. `room` is what is
## left to the limit of the class; `no` says why it cannot be used.
func boost(who: String, id: String) -> Dictionary:
	var b: Dictionary = catalog.rules.get("boosters", {}).get(id, {})
	if b.is_empty():
		return {}
	var p: Person = person(who)
	if p == null or not p.available():
		return {"stat": b["stat"], "no": "この人には使えません"}
	var now: int = p.value(b["stat"])
	var room: int = p.cap(b["stat"]) - now
	return {"stat": b["stat"], "now": now, "then": now + clampi(int(b["amount"]), 0, maxi(0, room)), "room": maxi(0, room), "no": "" if room > 0 else "%sはもう上限です" % STAT_WORDS[b["stat"]]}


func use_boost(who: String, where: String, index: int) -> String:
	var from: Array = belongings(who, where).filter(func(l: Dictionary) -> bool: return l["index"] == index and index >= 0)
	if from.is_empty():
		return "選び直してください"
	var b: Dictionary = boost(who, from[0]["id"])
	if b.is_empty():
		return "ここでは使えません"
	if b["no"] != "":
		return b["no"]
	if not camp.use_booster(who, where, index):
		return "使えません"
	save()
	return ""


## Why a purchase cannot be made now, or "".
func refusal(id: String) -> String:
	if int(camp.shop.stock.get(id, 0)) == 0:
		return "売り切れです。次の章で入荷します"
	if camp.shop.gold < int(catalog.gear[id]["price"]):
		return "軍資金が足りません"
	return "" if id in plan["wares"] else "買えません"


## Why a purchase meant for somebody has to go to the convoy: tool, away, trinket (place taken), full, or "" when it
## goes straight into their hands.
func detour(who: String, id: String) -> String:
	var p: Person = person(who)
	if p == null or not p.available():
		return "away"
	if catalog.items.has(id) and not handy(id):
		return "tool"
	if catalog.accessories.has(id):
		return "" if p.accessory.is_empty() else "trinket"
	return "" if p.bag.size() < int(catalog.rules["max_items"]) else "full"


## Buys for a person, or for the convoy (CONVOY). The engine always delivers to the convoy, at its end; from there the
## thing goes on at once. Returns {no: reason or "", to: where it lies now}.
func buy_for(who: String, id: String) -> Dictionary:
	var no: String = refusal(id)
	if no == "" and not camp.shop.buy(id):
		no = "買えません"
	if no != "":
		return {"no": no, "to": ""}
	var there: bool = who != CONVOY and detour(who, id) == "" and camp.inventory.withdraw(person(who), camp.inventory.convoy.size() - 1)
	save()
	return {"no": "", "to": who if there else CONVOY}


## What lies in a bag (the accessory last, index -1) or in the convoy.
func belongings(id: String, where: String) -> Array:
	var out: Array = []
	var p: Person = person(id)
	var from: Array = camp.inventory.convoy if where == "convoy" else (p.bag if p != null else [])
	for i: int in range(from.size()):
		out.append({"where": where, "index": i, "id": from[i]["id"], "uses": int(from[i]["uses"]), "item": from[i]})
	if where == "bag" and p != null and not p.accessory.is_empty():
		out.append({"where": "bag", "index": -1, "id": p.accessory["id"], "uses": 0, "item": p.accessory})
	return out


## The numbers of a person with a weapon and an accessory, by the rules of scripts/core/combat_math.gd on level ground
## with nobody near. `item` {} = bare hands.
func figures(id: String, item: Dictionary, trinket: String) -> Dictionary:
	var own: Dictionary = person(id).stats()
	var d: Dictionary = catalog.weapons.get(item.get("id", ""), {})
	var worn: Dictionary = catalog.accessories.get(trinket, {})
	var s: Dictionary = {}
	var gifts: Array = [d.get("bonus", {}), worn.get("bonus", {})]
	for k: String in person(id).slots():             # what holds unhurt and alone, before any opponent is known
		var skill: Dictionary = skills.get(k, {})
		var c: String = skill.get("condition", "")
		if c in ["always", "full_hp", "hp_above_50", "no_adjacent_ally"] or c == "weapon_family" and d.get("family", "") == skill["family"]:
			gifts.append(skill["bonus"])
	for k: String in ["str", "mag", "skl", "spd", "lck", "def", "res", "hit", "avoid", "crit", "might"]:
		s[k] = gifts.reduce(func(sum: int, g: Dictionary) -> int: return sum + int(g.get(k, 0)), int(own.get(k, 0)))
	var speed: int = s["spd"] - maxi(0, int(d.get("weight", 0)) + int(worn.get("weight", 0)) - floori(s["str"] / 5.0))
	var out: Dictionary = {"speed": speed, "avoid": speed * 2 + s["lck"] + s["avoid"], "def": s["def"], "res": s["res"]}
	if not d.is_empty():
		out["attack"] = s["mag" if d["kind"] in ["magic", "heal"] else "str"] + camp.inventory.might(item) + s["might"]
		out["hit"] = int(d["hit"]) + s["skl"] * 2 + floori(s["lck"] / 2.0) + s["hit"]
		out["crit"] = 0 if d.get("no_crit", false) else int(d["crit"]) + floori(s["skl"] / 2.0) + s["crit"]
	return out


## Sells and mends belongings where they are: the engine works on the convoy, so the thing goes there and back.
func sell(id: String, where: String, index: int) -> String:
	var at: int = _to_convoy(id, where, index)
	if at < 0:
		return "選び直してください"
	if not camp.shop.sell(at):
		_from_convoy(id, where, index, at)
		return "これは売れません"
	save()
	return ""


func mend(id: String, where: String, index: int) -> String:
	var at: int = _to_convoy(id, where, index)
	if at < 0:
		return "選び直してください"
	var broken: bool = camp.inventory.broken(camp.inventory.convoy[at])
	var good: bool = camp.shop.repair(at)
	_from_convoy(id, where, index, at)
	if not good:
		return "軍資金が足りません" if broken else "壊れていません"
	save()
	return ""


func _to_convoy(id: String, where: String, index: int) -> int:
	if where == "convoy":
		return index if index >= 0 and index < camp.inventory.convoy.size() else -1
	var p: Person = person(id)
	return camp.inventory.convoy.size() - 1 if p != null and camp.inventory.deposit(p, index) else -1


func _from_convoy(id: String, where: String, index: int, at: int) -> void:
	if where == "bag" and camp.inventory.withdraw(person(id), at) and index >= 0:
		var p: Person = person(id)
		p.bag.insert(index, p.bag.pop_back())


func mend_cost(id: String) -> int:
	return catalog.weapons[id].get("repair_cost", catalog.rules["repair_cost"])


func seals(id: String, seal: String) -> int:
	var n: int = 0
	for item: Dictionary in camp.inventory.convoy + (person(id).bag if person(id) != null else []):
		n += int(item["uses"]) if item["id"] == seal else 0
	return n


## What a class asks for: [{what, need, have, good}]
func demands(id: String, target: String) -> Array:
	var p: Person = person(id)
	var dst: Dictionary = catalog.classes[target]
	var last: int = catalog.rules["last_promotion_level"].get(str(dst["tier"]), catalog.rules["level_cap"])
	var out: Array = [{"what": "レベル", "need": "Lv%d ～ %d" % [dst["level_requirement"], last], "have": "Lv%d" % p.level, "good": p.level >= dst["level_requirement"] and p.level <= last}]
	var need: PackedStringArray = PackedStringArray()
	var have: PackedStringArray = PackedStringArray()
	var met: bool = false
	for one: Dictionary in catalog.requirements.get(target, []):
		for family: String in one:
			need.append(word(family) + one[family])
			var r: String = Promotion.rank(p, family) if p.proficiency.has(family) else ""
			have.append(word(family) + (r if r != "" else "－"))
		met = met or Promotion._meets(p, one)
	out.append({"what": "熟練度", "need": "・".join(need) + (" のどれか" if need.size() > 1 else ""), "have": "・".join(have), "good": met})
	if dst["tier"] > p.highest_tier:
		var n: int = seals(id, dst["promotion_item"])
		out.append({"what": "転職証", "need": catalog.items[dst["promotion_item"]]["name"], "have": "%d 個" % n, "good": n > 0})
	return out


const WORDS: Dictionary = {"sword": "剣", "axe": "斧", "lance": "槍", "bow": "弓", "crossbow": "弩", "gauntlet": "格闘", "hidden": "暗器", "staff": "杖", "fire": "炎", "wind": "風", "thunder": "雷", "ice": "氷", "anima": "理", "light": "光", "dark": "闇"}
static func word(family: String) -> String:
	return WORDS.get(family, family)


static func reach(d: Dictionary) -> String:
	return str(int(d["min"])) if int(d["min"]) == int(d["max"]) else "%d–%d" % [int(d["min"]), int(d["max"])]


static func bonus_words(bonus: Dictionary, way: int = 1) -> String:
	var out: PackedStringArray = PackedStringArray()
	for k: String in bonus:
		out.append("%s%+d" % [STAT_WORDS.get(k, k), int(bonus[k]) * way])
	return "・".join(out)


## When a skill works and what it does, by the rules of the battle. "" = the battle does not know it.
static func skill_words(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var bonus: Dictionary = d["bonus"]
	var when: String = {"always": "常に", "adjacent_ally": "味方隣接時", "no_adjacent_ally": "味方が隣にいない時", "initiate": "自分から攻撃時",
		"defend": "被弾時" if bonus.has("damage_reduction") else "攻撃された時", "stationary": "移動していない時", "player_phase": "自軍の番",
		"enemy_phase": "敵の番", "hp_below_50": "HP半分未満の時", "hp_above_50": "HPが半分より多い時", "full_hp": "HP満タン時",
		"weapon_family": word(d.get("family", d.get("weapon_family", ""))) + "を装備時"}.get(d["condition"], "")
	var out: PackedStringArray = PackedStringArray()
	for k: String in bonus:
		out.append("%s%+d" % [STAT_WORDS.get(k, k), -int(bonus[k]) if k == "damage_reduction" else int(bonus[k])])
	return when + " " + "・".join(out)


## The five places of somebody: [{name, tag, icon, words, works}]. A skill the battle does not know yet says so.
func skill_rows(p: Person) -> Array:
	var out: Array = []
	var all: Array = p.slots()
	for i: int in range(all.size()):
		var id: String = all[i]
		if id == "":
			continue
		var entry: Dictionary = catalog.skills.get(id, {})
		var works: bool = skills.has(id)
		var text: String = skill_words(skills.get(id, {}))
		if not works:
			text = str(entry.get("description", ""))
		elif i == 1 and p.job().get("break_immune", false):
			text += "・ブレイク無効"
		out.append({"name": skills[id]["name"] if works else entry.get("name", id), "tag": ["固有", "兵種", "自由枠"][mini(i, 2)], "icon": ["crown", "helm", "star"][mini(i, 2)], "words": text, "works": works})
	return out


## What a thing does besides its numbers, one short phrase each.
static func traits_of(d: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not (d.get("effective", []) as Array).is_empty():
		out.append("特効 " + "・".join((d["effective"] as Array).map(func(t: String) -> String: return TRAITS.get(t, t))))
	if d.has("bonus"):
		out.append(bonus_words(d["bonus"]))
	if d.get("no_follow", false):
		out.append("追撃不可")
	if d.get("no_crit", false):
		out.append("必殺不可")
	if d.has("debuff"):
		out.append("相手の" + bonus_words(d["debuff"], -1))
	if d.get("burns_barricade", false):
		out.append("柵を焼く")
	if d.has("regen"):
		out.append("毎ターンHP+%d" % int(d["regen"]))
	if d.has("miracle"):
		out.append("致命傷を一度耐える")
	if d.has("guard"):
		out.append("%s特効を防ぐ" % TRAITS.get(d["guard"], d["guard"]))
	if d.has("description") and out.is_empty():
		out.append(d["description"])
	return out


func promote(id: String, target: String) -> String:
	if not camp.change_class(id, target):
		return "条件を満たしていません"
	save()
	return ""


## The way of growing is chosen for a new game: as long as nobody has learned anything and no chapter is won.
func untouched() -> bool:
	return camp.cleared.is_empty() and camp.units.values().all(func(p: Person) -> bool: return p.level == 1 and p.exp == 0)


func set_mode(mode: String) -> void:
	if mode in camp.growth.MODES and untouched():
		camp.growth.mode = mode
		save()


## A free slot leafs through the learned skills that are not worn elsewhere, then empties.
func turn_skill(id: String, slot: int) -> String:
	var p: Person = person(id)
	if p == null or not p.available():
		return "この人は付け替えられません"
	var known: Array = []
	for job: String in p.mastery:
		var s: String = catalog.classes[job]["mastery_skill"]
		if p.learned(s):
			known.append(s)
	if known.is_empty():
		return "極めた兵種のスキルを付けます"
	var worn: Array = p.free_skills.duplicate()
	if slot < worn.size():
		worn.remove_at(slot)
	else:
		for s: String in known:
			if not s in worn:
				worn.append(s)
				break
	Promotion.equip(p, worn)
	save()
	return ""
