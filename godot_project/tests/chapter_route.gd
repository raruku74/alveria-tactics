extends RefCounted
## Public player commands only. The core and scene both play this same route.
const TURNS: Array = [
	[
		{"unit": "ally_mage", "to": Vector2i(6, 8), "target": Vector2i(6, 6), "slot": 1},
		{"unit": "ally_lance", "to": Vector2i(8, 7), "target": Vector2i(8, 6)},
		{"unit": "ally_archer", "to": Vector2i(8, 8), "target": Vector2i(8, 6)},
		{"unit": "ally_armor_axe", "to": Vector2i(7, 7), "target": Vector2i(7, 5), "slot": 1, "art": "smash"},
		{"unit": "protag_sword", "to": Vector2i(7, 6), "target": Vector2i(7, 5)},
		{"unit": "ally_cleric", "to": Vector2i(7, 8)}
	],
	[
		{"unit": "ally_lance", "to": Vector2i(6, 7), "target": Vector2i(6, 6), "slot": 0, "art": "thrust"},
		{"unit": "ally_armor_axe", "to": Vector2i(8, 7), "target": Vector2i(8, 6), "slot": 1, "art": "smash"},
		{"unit": "protag_sword", "to": Vector2i(7, 6), "target": Vector2i(8, 6)},
		{"unit": "ally_archer", "to": Vector2i(6, 9), "target": Vector2i(6, 6), "slot": 0, "art": "aim"},
		{"unit": "ally_mage", "to": Vector2i(7, 7), "target": Vector2i(7, 5), "slot": 0},
		{"unit": "ally_cleric", "to": Vector2i(8, 6), "target": Vector2i(7, 6)}
	],
	[
		{"unit": "ally_armor_axe", "to": Vector2i(8, 7), "target": Vector2i(8, 5), "slot": 1},
		{"unit": "protag_sword", "to": Vector2i(8, 5), "target": Vector2i(9, 5)},
		{"unit": "ally_lance", "to": Vector2i(10, 6)},
		{"unit": "ally_archer", "to": Vector2i(6, 4), "target": Vector2i(6, 1), "slot": 0, "art": "aim"},
		{"unit": "ally_mage", "to": Vector2i(7, 4)},
		{"unit": "ally_cleric", "to": Vector2i(8, 6), "target": Vector2i(8, 7)}
	],
	[
		{"unit": "ally_cleric", "to": Vector2i(9, 6), "target": Vector2i(10, 6)},
		{"unit": "ally_lance", "to": Vector2i(11, 3), "target": Vector2i(10, 2), "slot": 1, "art": "thrust"},
		{"unit": "ally_archer", "to": Vector2i(8, 2), "target": Vector2i(10, 2)},
		{"unit": "ally_mage", "to": Vector2i(7, 2), "target": Vector2i(6, 1), "slot": 1},
		{"unit": "protag_sword", "to": Vector2i(11, 4)},
		# Confirm the hand axe on Wait. This moves it ahead of the iron axe.
		{"unit": "ally_armor_axe", "to": Vector2i(7, 4), "slot": 1}
	],
	[
		{"unit": "protag_sword", "to": Vector2i(11, 1)},
		{"unit": "ally_lance", "to": Vector2i(9, 1), "target": Vector2i(7, 1), "slot": 1, "art": "thrust"},
		{"unit": "ally_armor_axe", "to": Vector2i(6, 1), "target": Vector2i(7, 1), "slot": 1, "art": "smash"},
		{"unit": "ally_mage", "to": Vector2i(7, 3), "target": Vector2i(7, 1), "slot": 0}
	]
]
