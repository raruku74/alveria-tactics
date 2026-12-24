extends RefCounted
## A careful player for tests: reads only what the forecast shows a human, and gives one legal order at a time.

const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")

var bold: float = 1.0          ## how much a wound is worth compared with staying out of reach
var care: float = 1.0          ## how much a companion's life is worth


## {unit, to, target, slot, art}, or empty when it is time to end the turn.
func order(game: Battle) -> Dictionary:
	var threat: Dictionary = _threat(game)
	var best: Dictionary = {}
	var top: float = -INF
	for unit: Unit in game.state.living("player"):
		if not game.state.ready(unit):
			continue
		var moves: Dictionary = game.state.destinations(unit)
		var options: Array[Dictionary] = Actions.options(unit)
		for to: Vector2i in moves:
			var wait: float = _stay(game, unit, to, threat) - 40.0
			if wait > top:
				top = wait
				best = {"unit": unit.id, "to": to, "target": Grid.NONE, "slot": unit.equipped, "art": ""}
			for o: Dictionary in options:
				for other: Unit in game.state.units.values():
					if not other.alive() or other == unit:
						continue
					var plan: Dictionary = Actions.forecast_from(game.state, unit, to, other.pos, o["slot"], o["art"])
					if plan.is_empty():
						continue
					var v: float = _worth(game, unit, other, plan) + _stay(game, unit, to, threat) * (0.55 if care < 2.0 else 0.8)
					if v > top:
						top = v
						best = {"unit": unit.id, "to": to, "target": other.pos, "slot": o["slot"], "art": o["art"]}
	return best


func _worth(game: Battle, unit: Unit, other: Unit, plan: Dictionary) -> float:
	if plan["kind"] == "heal":
		var need: float = float(other.stats.hp - other.hp)
		return minf(need, float(plan["amount"])) * (2.6 if other.id == game.state.hero_id else 1.7) - (30.0 if need < 6.0 else 0.0)
	if plan["kind"] != "attack":
		return -100.0
	var odds: float = float(plan["attack"]["hit"]) / 100.0
	var dealt: float = float(other.hp - int(plan["target_hp"]))
	var lost: float = float(unit.hp - int(plan["hp"])) * (float(plan["counter"].get("hit", 0)) / 100.0 if plan["countered"] else 0.0)
	var v: float = dealt * odds * 2.0 * bold - lost * (2.4 if unit.id == game.state.hero_id else 1.2)
	if int(plan["target_hp"]) <= 0:
		v += 34.0 * odds
	if plan["target_broken"]:
		v += 8.0 * odds
	if other.id == game.state.boss_id:
		v += float(other.shields - int(plan["target_shields"])) * 14.0 * odds + (500.0 * odds if int(plan["target_hp"]) <= 0 else 0.0)
	if int(plan["hp"]) <= 0:
		v -= 200.0 if unit.id != game.state.hero_id else 900.0
	return v


func _stay(game: Battle, unit: Unit, to: Vector2i, threat: Dictionary) -> float:
	var hero: bool = unit.id == game.state.hero_id
	var v: float = 0.0
	var danger: float = 0.0
	for id: String in threat.get(to, []):
		var foe: Unit = game.state.units[id]
		var item: Dictionary = foe.weapon()
		var power: float = float(foe.stat("mag" if item.get("kind", "") == "magic" else "str", item)) + float(item.get("might", item.get("mt", 6)))
		var guard: float = float(unit.stat("res" if item.get("kind", "") == "magic" else "def", unit.weapon()))
		danger += maxf(0.0, power - guard)
	var left: float = float(unit.hp) - danger
	v -= danger * (1.5 if hero else 0.8 * sqrt(care))
	if left <= 0.0:
		v -= 400.0 if hero else 90.0 * care
	for enemy: Unit in game.state.units.values():
		if enemy.alive() and enemy.team == "enemy" and (enemy.stance.get("area", []) as Array).has(to):
			v -= 300.0
	# advance on the boss, but together
	var boss: Unit = game.state.units[game.state.boss_id]
	v -= float(Grid.distance(to, boss.pos)) * 1.6
	var near: int = 0
	for ally: Unit in game.state.living("player"):
		if ally != unit and Grid.distance(ally.pos, to) <= 2:
			near += 1
	v += minf(3.0, float(near)) * 1.5
	v += float(game.state.grid.tile(to).get("defense_bonus", 0)) + game.state.grid.elevation(to)
	return v


func _threat(game: Battle) -> Dictionary:
	return Actions.danger(game.state)
