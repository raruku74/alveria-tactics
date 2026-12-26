extends RefCounted
const Unit := preload("campaign_unit.gd")
const MODES := ["random", "fixed"]

var mode: String
var rng := RandomNumberGenerator.new()


func _init(growth_mode: String = "random", initial_seed: int = 0) -> void:
	mode = growth_mode
	rng.seed = initial_seed


func award(unit: Unit, amount: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not unit.available() or not mode in MODES or amount <= 0:
		return events
	var rules: Dictionary = unit.catalog.rules
	var next: int = rules.exp_per_level
	while amount > 0 and unit.level < rules.level_cap:
		var grant := mini(amount, next - unit.exp)
		unit.exp += grant
		amount -= grant
		if unit.exp == next:
			unit.exp = 0
			events.append(_advance(unit))
	return events


func _advance(unit: Unit) -> Dictionary:
	unit.level += 1
	for stat: String in unit.catalog.stats:
		unit.expected[stat] = mini(unit.expected[stat] + unit.rate(stat), unit.expectation_limit(stat))
	var gains: Dictionary = _roll(unit)
	var retried: bool = mode == "random" and gains.is_empty()
	if retried:
		gains = _roll(unit)
	for stat: String in gains:
		unit.gains[stat] = unit.gains.get(stat, 0) + gains[stat]
	return {"level": unit.level, "gains": gains, "retried": retried}


func _roll(unit: Unit) -> Dictionary:
	var gains: Dictionary = {}
	for stat: String in unit.catalog.stats:
		var room: int = unit.cap(stat) - unit.value(stat)
		if room <= 0:
			continue
		var points: int = unit.rate(stat)
		if mode == "fixed":
			points += unit.carry.get(stat, 0)
			unit.carry[stat] = points % 100
		elif rng.randi_range(0, 99) < points % 100:
			points += 100
		@warning_ignore("integer_division")
		var gained := mini(room, points / 100)
		if gained > 0:
			gains[stat] = gained
	return gains
