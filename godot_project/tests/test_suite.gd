extends RefCounted

const Data := preload("res://scripts/core/battle_data.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const State := preload("res://scripts/core/battle_state.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Math := preload("res://scripts/core/combat_math.gd")
const Combat := preload("res://scripts/core/combat.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const AI := preload("res://scripts/core/enemy_ai.gd")

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("    FAIL ", label)


func eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		checks += 1
	else:
		check(false, "%s [expected %s, got %s]" % [label, str(expected), str(actual)])


## Focused fixtures may isolate a few units. The chapter replay uses no fixtures.
func isolate(s: State, ids: Array) -> void:
	for unit: Unit in s.units.values():
		if not unit.id in ids:
			unit.hp = 0


func arm(unit: Unit, item: String, job: String = "", uses: int = -1) -> void:
	if job != "":
		unit.job = unit.data.jobs[job]
	unit.inventory = [unit.data.new_item(item)]
	unit.equipped = 0
	unit.proficiency = {unit.data.weapons[item].family: 430.0}
	if uses >= 0:
		unit.inventory[0].uses = uses


func enemy_phase(battle: Battle) -> Array:
	var result: Array = []
	if battle.state.phase == "player":
		battle.end_turn()
	var steps: int = 0
	while battle.enemy_step():
		result.append_array(battle.state.events)
		steps += 1
		if steps > battle.state.units.size():
			check(false, "enemy phase must terminate")
			break
	return result
