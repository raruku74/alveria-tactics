extends "res://scenes/battle_prototype/tap_surface.gd"
## A fixed logical canvas scaled as a whole in landscape. Buttons and hit tests
## use the same rectangles, even under the project's expand stretch mode.

signal command(key: String)

const Ink := preload("res://scenes/battle_prototype/ink.gd")
const Words := preload("res://scenes/battle_prototype/hud_text.gd")
const Selection := preload("res://scenes/battle_prototype/battle_selection.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Math := preload("res://scripts/core/combat_math.gd")
const PANEL := Vector2(576, 1024)
const PAGE := 5
const ROW := Color("212f45")
const SOFT := Color("182335")
const GOLD := Ink.GOLD
const LIGHT := Ink.LIGHT
const MUTED := Ink.MUTED
const BLUE := Ink.BLUE
const RED := Ink.RED
const GREEN := Ink.GREEN

var view: Selection
var game: Battle
var mode: String = ""
var page: int = 0
var choice: int = -1
var paused: bool = false
var notice: String = ""
var buttons: Dictionary = {}
var font: Font = Ink.font()
var bold: Font = Ink.font(true)


func _ready() -> void:
	super()
	size = PANEL
	tapped.connect(_on_tap)


func _on_tap(pos: Vector2) -> void:
	for key: String in buttons:
		var button: Dictionary = buttons[key]
		if button.enabled and button.rect.has_point(pressed_at) and button.rect.has_point(pos):
			command.emit(key)
			return


func open(panel: String) -> void:
	mode = panel
	page = 0
	choice = -1


func refresh(selection: Selection) -> void:
	view = selection
	game = view.game
	buttons.clear()
	_layout()
	queue_redraw()


func _button(key: String, rect: Rect2, label: String, color: Color = LIGHT, enabled: bool = true,
		filled: bool = false) -> void:
	buttons[key] = {"rect": rect, "label": label, "color": color, "enabled": enabled, "filled": filled}


func _pair(back: String, confirm: String, label: String, enabled: bool = true) -> void:
	_button(back, Rect2(24, 724, 176, 80), "戻る")
	_button(confirm, Rect2(212, 724, 340, 80), label, GOLD, enabled, true)


func _layout() -> void:
	var s: Battle.State = game.state
	var free: bool = mode == "" and s.phase == "player" and s.result == ""
	var can_undo: bool = game.rewinds > 0 and not game.history.is_empty()
	var busy: bool = s.phase == "enemy" and s.result == "" and not paused
	_button("guide", Rect2(436, 14, 116, 60), "手引き", GOLD, not busy and mode == "")
	_button("danger", Rect2(24, 922, 164, 78), "危険範囲", RED, mode == "", view.show_danger)
	_button("rewind", Rect2(198, 922, 165, 78), "時戻し  %d" % game.rewinds, BLUE, can_undo and not busy and mode == "")
	if s.result != "":
		_button("retry", Rect2(373, 922, 179, 78), "再挑戦", GOLD, mode == "", true)
	elif s.phase == "enemy":
		_button("resume", Rect2(373, 922, 179, 78), "再開" if paused else "敵軍行動中", RED, paused and mode == "")
	else:
		_button("end", Rect2(373, 922, 179, 78), "ターン終了", GOLD, free, s.remaining() == 0)
	match mode:
		"guide":
			_button("retry", Rect2(24, 724, 240, 80), "最初から", RED)
			_button("back", Rect2(276, 724, 276, 80), "閉じる", GOLD, true, true)
			return
		"end", "retry":
			_pair("back", "accept", "終了する" if mode == "end" else "やり直す")
			return
		"rewind", "supply":
			_list_buttons()
			return
	if not free:
		if s.result == "defeat" and can_undo:
			_button("undo_defeat", Rect2(24, 724, 528, 80), "直前の行動へ時戻し", BLUE, true, true)
		return
	if view.unit == null:
		var i: int = 0
		for unit: Unit in s.living("player"):
			if i >= 6:
				break
			var x: int = 24 + (i % 2) * 269
			var y: int = 386 + floori(i / 2.0) * 99
			_button("unit/" + unit.id, Rect2(x, y, 259, 88), "", BLUE if not unit.acted else MUTED)
			i += 1
		if s.remaining() > 0:
			_button("next", Rect2(24, 724, 528, 80), "未行動の味方を選択", BLUE)
		else:
			_button("finish", Rect2(24, 724, 528, 80), "全員行動済み   ターンを終了", GOLD)
		return
	if not view.actionable():
		_button("clear", Rect2(24, 724, 528, 80), "詳細を閉じる", LIGHT)
		return
	var unit: Unit = view.unit
	var has_arts: bool = view.art_choices().size() > 1
	var art: Dictionary = game.data.arts.get(view.art, {})
	var art_text: String = "戦技を選択" if has_arts else "戦技なし"
	if not art.is_empty():
		art_text = "%s   −%d" % [art.name, art.cost]
	_button("weapon", Rect2(24, 276, 296, 71), Words.weapon_name(unit, view.slot), BLUE,
			view.selectable_slots().size() > 1)
	_button("art", Rect2(332, 276, 220, 71), art_text, GOLD, has_arts, not art.is_empty())
	if view.pending.is_empty() and s.convoy_access(unit) and not s.convoy.is_empty():
		_button("supply", Rect2(24, 642, 528, 64), "輸送隊から受け取る   %d 点" % s.convoy.size(), GREEN)
	var label: String = "待機を予測"
	if not view.pending.is_empty():
		label = "柵を攻撃する" if view.pending.kind == "barricade" else Words.LABELS[view.pending.kind] + "を確定"
	_pair("back", "confirm", label)


func _list_buttons() -> void:
	var rewind: bool = mode == "rewind"
	var count: int = game.history.size() if rewind else game.state.convoy.size()
	for i: int in PAGE:
		var index: int = count - 1 - page * PAGE - i
		if index < 0:
			break
		var label: String
		var enabled: bool = true
		if rewind:
			var entry: Dictionary = game.history[index]
			var name: String = Words.title(game.state.units[entry.unit]) if entry.unit != "" else ""
			if entry.get("other", "") != "":
				name += " → " + Words.title(game.state.units[entry.other])
			elif entry.kind == "wait" and entry.get("to", Grid.NONE) != Grid.NONE:
				name += " " + str(entry.to)
			var team: String = "自軍" if entry.phase == "player" else "敵軍"
			label = "T%02d  %s   %s   %s" % [entry.turn, team, name, Words.LABELS.get(entry.kind, entry.kind)]
		else:
			var item: Dictionary = game.state.convoy[index]
			if item.get("accessory", false):
				label = game.data.accessories[item.id].name
			else:
				label = "%s   %d/%d" % [game.data.weapons[item.id].name, item.uses, game.data.weapons[item.id].uses]
				enabled = view.unit.can_equip(game.data.weapons[item.id])
		_button("row/" + str(index), Rect2(24, 280 + i * 71, 528, 63), label, BLUE, enabled, choice == index)
	_button("older", Rect2(24, 642, 256, 62), "前のページ", LIGHT, (page + 1) * PAGE < count)
	_button("newer", Rect2(292, 642, 260, 62), "次のページ", LIGHT, page > 0)
	_pair("back", "accept", "この行動の直前へ" if rewind else "受け取って待機", choice >= 0)


func _text(x: float, y: float, w: float, value: String, pixels: int = 25, color: Color = LIGHT,
		strong: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face: Font = bold if strong else font
	var width: float = face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var actual: int = pixels if width <= w else maxi(16, floori(pixels * w / width))
	draw_string(face, Vector2(x, y + actual * 0.36), value, align, w, actual, color)


func _center(y: float, value: String, pixels: int = 26, color: Color = LIGHT, strong: bool = false) -> void:
	_text(30, y, 516, value, pixels, color, strong, HORIZONTAL_ALIGNMENT_CENTER)


func _bar(rect: Rect2, value: int, max_value: int, color: Color) -> void:
	draw_rect(rect, Color("0c111d"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(float(value) / max_value, 0, 1), rect.size.y)), color)


func _line(y: int) -> void:
	draw_line(Vector2(24, y), Vector2(552, y), Ink.LINE, 1.5)


func _draw_button(key: String, button: Dictionary) -> void:
	var r: Rect2 = button.rect
	var accent: Color = button.color
	var enabled: bool = button.enabled
	var hot: bool = enabled and (r.has_point(hovered) or (pointer != -1 and r.has_point(pressed_at)))
	var fill: Color = ROW if enabled else SOFT
	var edge: Color = accent if hot else Color(accent, 0.53 if enabled else 0.18)
	var ink: Color = accent if enabled else Color("838da2")
	if not enabled and key == "weapon":
		ink = LIGHT
	elif button.filled and enabled:
		fill = accent
		ink = Ink.DARK
	elif hot:
		fill = ROW.lightened(0.1)
	draw_rect(r, fill)
	draw_rect(r, edge, false, 2)
	if key.begins_with("unit/"):
		_roster_unit(game.state.units[key.get_slice("/", 1)], r)
	else:
		var label: String = button.label
		if enabled and key in ["weapon", "art"]:
			label += "  ›"
		_text(r.position.x + 8, r.get_center().y - 1, r.size.x - 16, label,
				24 if r.size.x < 190 else 26, ink, true, HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
	if view == null:
		return
	draw_rect(Rect2(Vector2.ZERO, PANEL), Ink.DARK)
	draw_rect(Rect2(Vector2.ZERO, PANEL), Color("73664f"), false, 2)
	Ink.frame(self, Rect2(Vector2.ZERO, PANEL), GOLD, 24.0, 3.0)
	var s: Battle.State = game.state
	_text(24, 32, 400, "A L V E R I A    /    T A C T I C S", 18, GOLD, true)
	_text(24, 74, 404, game.data.map.display_name.replace("（序章）", "   "), 32, LIGHT, true)
	var player: bool = s.phase == "player"
	var side_color: Color = BLUE if player else RED
	draw_rect(Rect2(24, 108, 528, 60), Color(side_color, 0.11))
	draw_rect(Rect2(24, 108, 5, 60), side_color)
	_text(43, 137, 140, "TURN  %02d" % s.turn, 25, side_color, true)
	_text(184, 137, 198, "自軍フェイズ" if player else "敵軍フェイズ", 25, LIGHT, true)
	_text(366, 137, 167, "未行動  %d" % s.remaining() if s.result == "" else "決着", 23, side_color, true, HORIZONTAL_ALIGNMENT_RIGHT)
	if mode != "":
		_modal()
	elif s.result != "" or not player:
		_phase()
	elif view.unit == null:
		_roster()
	else:
		_detail()
	_log()
	for key: String in buttons:
		_draw_button(key, buttons[key])


func _roster_unit(unit: Unit, r: Rect2) -> void:
	var x: float = r.position.x
	var y: float = r.position.y
	var color: Color = MUTED if unit.acted else BLUE
	draw_circle(Vector2(x + 40, y + 42), 26, Color("3c475a") if unit.acted else Color("24537b"))
	draw_arc(Vector2(x + 40, y + 42), 26, 0, TAU, 32, color, 2, true)
	_text(x + 14, y + 41, 52, unit.job.symbol, 28, LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_text(x + 80, y + 27, 130, Words.title(unit), 24, color, true)
	_text(x + 190, y + 27, 56, "済" if unit.acted else ("破" if unit.broken else ""), 21, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(x + 80, y + 55, 155, "HP   %d / %d" % [unit.hp, unit.stats.hp], 21, LIGHT)
	_bar(Rect2(x + 80, y + 73, 162, 5), unit.hp, int(unit.stats.hp), GREEN)


func _roster() -> void:
	var s: Battle.State = game.state
	var boss: Unit = s.units[s.boss_id]
	_text(24, 206, 126, "勝利条件", 24, GOLD, true)
	_text(160, 206, 392, game.data.map.objectives.victory.summary, 25, LIGHT, true)
	_text(24, 251, 126, "敗北条件", 24, RED, true)
	_text(160, 251, 392, game.data.map.objectives.defeat.summary, 25)
	_line(283)
	if view.focus != Grid.NONE:
		_center(312, Words.terrain(s, view.focus), 22, GOLD)
	else:
		_text(24, 313, 314, "敵将   HP %d / %d" % [boss.hp, boss.stats.hp], 24, RED, true)
		_text(311, 313, 110, "シールド", 21, GOLD)
		for i: int in boss.max_shields:
			Ink.diamond(self, Vector2(451 + i * 37, 314), 12, GOLD if i < boss.shields else Ink.LINE)
	_text(24, 359, 240, "出撃部隊", 23, BLUE, true)
	_text(260, 359, 292, "生存  %d   ／   敵  %d" % [s.living("player").size(), s.living("enemy").size()], 22, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_center(694, "青い駒で行動   ／   赤い駒で敵の詳細", 22, MUTED)


func _log() -> void:
	draw_rect(Rect2(24, 822, 528, 84), SOFT)
	var s: Battle.State = game.state
	var boss: Unit = s.units[s.boss_id]
	var lines: PackedStringArray = Words.log_lines(s)
	if mode == "rewind":
		_center(846, "敵軍の行動直前に戻ると進行を一時停止します", 22, BLUE)
		_center(881, "同じ行動なら命中・必殺の結果も同じです", 22, MUTED)
	elif not boss.stance.is_empty():
		_center(846, "奥義予告    次の敵軍フェイズに発動", 23, RED, true)
		_center(881, "金枠の%dマスから退避  ／  全盾破壊で中止" % boss.stance.area.size(), 22, GOLD)
	elif notice != "" or view.hint != "":
		_center(846, notice if notice != "" else view.hint, 22, GOLD, true)
		_center(881, lines[-1], 22, MUTED)
	elif lines.size() >= 2:
		_center(846, lines[-2], 22, MUTED)
		_center(881, lines[-1], 23, LIGHT)
	else:
		_center(864, lines[-1], 23, LIGHT)


func _modal() -> void:
	match mode:
		"end", "retry":
			var end: bool = mode == "end"
			_center(288, "自軍フェイズを終了しますか？" if end else "第1章をやり直しますか？", 32, GOLD, true)
			_line(354)
			if end:
				var names: PackedStringArray = []
				for ally: Unit in game.state.living("player"):
					if game.state.ready(ally):
						names.append(Words.title(ally))
				_center(425, "未行動の味方   %d 人" % names.size(), 29, BLUE, true)
				for start: int in range(0, names.size(), 3):
					_center(492 + start * 21, "  /  ".join(names.slice(start, start + 3)), 24)
				_center(641, "未行動の味方も待機して敵軍に交代します", 22, MUTED)
			else:
				_center(451, "現在の戦闘と時戻し履歴を破棄し、", 26)
				_center(497, "初期配置から再開します。", 26)
		"rewind", "supply":
			var rewind: bool = mode == "rewind"
			_center(210, "時戻し   残り %d 回" % game.rewinds if rewind else "輸送隊", 28, GOLD, true)
			_center(251, "行動を選んで確定すると1回消費します" if rewind else "装備できる品を選択してください", 22, MUTED)
		"guide":
			_text(24, 215, 520, "戦術手引き", 30, GOLD, true)
			var lines: Array[String] = [
				"味方を選択し、青い移動先をタップ。",
				"続けて敵や負傷した味方を選ぶと予測。",
				"同じマスを再タップ、または右下で確定。",
				"移動先を再タップすると、その場で待機。",
				"武器・戦技のボタンで装備を切り替え。",
				"赤い敵を選ぶと射程・小隊・特性を表示。",
				"剣 → 斧 → 槍 → 剣。相性有利でブレイク。",
				"高所は与ダメージ +1、命中 +10。弓は +1 マス。",
				"敵将は%sで盾を削り、奥義を阻止。" % Words.weaknesses(game.state.units[game.state.boss_id]),
				"右クリックか「戻る」で予測を取り消し。"
			]
			for i: int in lines.size():
				_text(28, 274 + i * 43, 520, lines[i], 23, LIGHT if i < 6 else BLUE)


func _phase() -> void:
	var s: Battle.State = game.state
	var won: bool = s.result == "victory"
	if s.result != "":
		_center(322, "VICTORY" if won else "DEFEAT", 50, GOLD if won else RED, true)
		_center(415, "敵将を撃破しました" if won else "主人公が倒れました", 34, LIGHT, true)
		_line(489)
		_center(558, "%d ターン    生存 %d 人    時戻し残り %d 回" % [
			s.turn, s.living("player").size(), game.rewinds], 26, BLUE)
		_center(624, "輸送隊   %d 点" % s.convoy.size(), 24, MUTED)
		return
	_center(293, "敵軍行動を一時停止" if paused else "敵軍行動中", 32, RED, true)
	if not s.events.is_empty():
		var actor: Unit = s.units[s.events[0].unit]
		_center(396, Words.title(actor), 34, LIGHT, true)
		_center(460, game.data.rules.ai_titles.get(actor.ai, ""), 25, MUTED)
		if actor.alive():
			_center(535, Words.weapon_name(actor, actor.equipped), 26, GOLD)
	_center(660, "時戻しまたは再開を選択" if paused else "敵の行動後に自軍のターンになります", 23, MUTED)


func _detail() -> void:
	var u: Unit = view.unit
	var ally: bool = u.team == "player"
	var color: Color = BLUE if ally else RED
	var p: Dictionary = view.pending
	var hp: String = "HP  %d / %d" % [u.hp, u.stats.hp]
	if p.has("hp"):
		hp = "HP  %d → %d" % [u.hp, p.hp]
	_text(24, 208, 239, Words.title(u), 31, color, true)
	_text(265, 208, 287, hp, 29, LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var caption: String = u.job.name if u.job.name != Words.title(u) else "現在地  " + str(u.pos)
	_text(24, 248, 220, caption, 22, MUTED)
	_bar(Rect2(252, 240, 300, 10), u.hp, int(u.stats.hp), GREEN if ally else RED)
	if not view.actionable():
		_inspect(u)
		return
	if p.get("kind", "") == "attack":
		_combat(p)
		return
	var item: Dictionary = u.weapon(view.slot)
	var art: Dictionary = game.data.arts.get(view.art, {})
	_center(380, Words.equipment(item, art), 23, LIGHT)
	_line(415)
	if p.get("kind", "") in ["heal", "barricade", "status"]:
		var other: Unit = game.state.units.get(p.get("other", ""))
		if other != null:
			_center(478, Words.title(other), 31, BLUE if p.kind == "heal" else RED, true)
		else:
			_center(478, "バリケード", 30, GOLD, true)
		if p.kind == "status":
			_center(546, "妨害   命中 %d%%" % p.hit, 31, RED)
		else:
			var before: int = other.hp if other != null else game.state.grid.obstacles[p.target]
			_center(546, "HP  %d → %d" % [before, p.target_hp], 36, GREEN if other != null else GOLD, true)
		_center(625, "移動先  %s     消費移動力 %d" % [p.to, p.cost], 23, MUTED)
		_center(679, "対象マスを再タップで確定", 24, LIGHT)
		return
	var cell: Vector2i = p.get("to", u.pos)
	_stats(u, item, cell, 454)
	_center(565, Words.terrain(game.state, cell), 21, GOLD)
	_center(610, _traits(u, item), 21, MUTED)
	if buttons.has("supply"):
		return
	if p.has("reward"):
		_center(675, "宝箱を回収   " + game.data.weapons[p.reward].name, 26, GOLD, true)
	elif not p.is_empty():
		_center(661, "移動 %d / %d   同じマスで待機" % [p.cost, u.movement_points()], 24, BLUE)
		if view.show_danger:
			_center(694, "現在の敵の攻撃範囲   %d 人" % view.danger.get(cell, []).size(), 21, RED if view.danger.has(cell) else GREEN)
		else:
			_center(694, "対象を選ぶと行動を予測", 21, MUTED)
	else:
		_center(671, "青い移動先、または行動の対象を選択", 23, BLUE)


func _stats(u: Unit, item: Dictionary, cell: Vector2i, y: float) -> void:
	var names: Array[String] = ["力", "魔力", "技", "速さ", "幸運", "守備", "魔防", "移動"]
	var keys: Array[String] = ["str", "mag", "skl", "spd", "lck", "def", "res", "mov"]
	var adjacent: bool = game.state.adjacent_ally(u, cell)
	for i: int in keys.size():
		var x: int = 24 + (i % 4) * 134
		var line: float = y + floori(i / 4.0) * 47
		draw_rect(Rect2(x, line - 20, 126, 40), SOFT)
		_text(x + 9, line, 58, names[i], 21, MUTED)
		_text(x + 68, line, 46, str(maxi(0, u.stat(keys[i], item, adjacent))), 25, LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)


func _traits(u: Unit, item: Dictionary) -> String:
	var traits: PackedStringArray = ["攻速 %d" % Math.speed(u, item)]
	if u.shield_broken():
		traits.append("全盾破壊・被害 ×1.5")
	elif u.broken > 0:
		traits.append("ブレイク中")
	elif u.break_immune():
		traits.append("ブレイク無効")
	for id: String in u.skills:
		traits.append(game.data.skills[id].name)
	if item.get("no_follow", false):
		traits.append("追撃不可")
	if item.get("no_crit", false):
		traits.append("必殺不可")
	for key: String in item.get("effective", []):
		traits.append(game.data.rules.trait_titles.get(key, key) + "特効")
	return "   /   ".join(traits)


func _inspect(u: Unit) -> void:
	var item: Dictionary = u.weapon()
	var ai: String = game.data.rules.ai_titles.get(u.ai, "行動済み")
	var squad: String = game.data.chapter.squads.get(u.squad, "")
	_line(273)
	_center(303, "%s    %s" % [squad, ai], 25, GOLD, true)
	_stats(u, item, u.pos, 355)
	_center(459, Words.weapon_name(u, u.equipped), 25, LIGHT, true)
	_center(499, Words.equipment(item, {}), 23, MUTED)
	_center(541, _traits(u, item), 22, BLUE)
	if not u.ultimate.is_empty():
		var id: String = u.ultimate.art_id
		var art: Dictionary = game.data.arts[id]
		_center(587, "盾 %d / %d    弱点  %s" % [u.shields, u.max_shields, Words.weaknesses(u)], 24, GOLD, true)
		_center(632, "%s   威力 +%d   残り %d 回" % [art.name, art.might, u.art_uses[id]], 22, RED)
		_center(675, "正面%dマスに侵入で予告  ／  %dターン後発動" % [
			art.patterns[u.ultimate.target_pattern].size(), u.ultimate.telegraph_turns], 22, MUTED)
	else:
		if not u.arts.is_empty():
			var art: Dictionary = game.data.arts[u.arts[0]]
			_center(597, "%s   威力 +%d   命中 +%d   残り %d 回" % [
				art.name, art.might, art.hit, u.art_uses.get(art.id, floori(u.durability() / float(art.cost)))], 22, GOLD)
			_center(636, "武器射程内   消費耐久 %d" % art.cost, 21, MUTED)
		elif u.ai in ["squad_linked", "range_triggered"]:
			_center(608, "交戦中" if u.active else "攻撃範囲への侵入・被攻撃で起動", 23, RED)
		_center(677, Words.terrain(game.state, u.pos), 21, GOLD)


func _combat(p: Dictionary) -> void:
	var other: Unit = game.state.units[p.other]
	var line: Dictionary = p.attack
	_text(24, 384, 214, Words.title(other), 27, RED, true)
	_text(255, 384, 297, "HP  %d → %d" % [other.hp, p.target_hp], 28, LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(24, 424, 249, Words.weapon_name(other, other.equipped), 22, MUTED)
	_text(275, 424, 277, "移動先  %s" % p.to, 22, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(451)
	for i: int in 3:
		_text(136 + i * 140, 480, 134, ["ダメージ", "命中", "必殺"][i], 21, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	_combat_line(522, "自軍", line, BLUE)
	var conditional: bool = p.can_reply and not p.countered and p.attack.hit < 100
	_combat_line(570, "反撃※" if conditional else "反撃", p.counter if p.countered or conditional else {}, RED)
	_line(603)
	var info: PackedStringArray = []
	if p.shield_break:
		info.append("全盾破壊   被ダメージ ×%s" % game.data.rules.shield_break_multiplier)
	elif other.max_shields > 0:
		info.append("盾 %d → %d" % [other.shields, p.target_shields])
	if p.target_broken:
		info.append("ブレイク")
	if p.broken:
		info.append("自軍ブレイク")
	info.append(Words.modifiers(line))
	_center(631, "   ".join(info) if not "".join(info).is_empty() else "全命中・非必殺時の予測", 22, GOLD, true)
	if conditional:
		_center(680, "※ 倒せずブレイクもしなければ反撃あり", 21, MUTED)
	elif not p.countered:
		_center(680, "反撃不可   ／   全命中・非必殺時の予測", 21, MUTED)
	elif p.counter.height_hit != 0:
		_center(680, "反撃   " + Words.modifiers(p.counter), 21, MUTED)
	else:
		_center(680, "全命中・非必殺時の予測   ／   再タップで確定", 21, MUTED)


func _combat_line(y: float, label: String, line: Dictionary, color: Color) -> void:
	draw_rect(Rect2(24, y - 21, 528, 43), SOFT)
	_text(35, y, 105, label, 23, color, true)
	var values: Array = ["―", "―", "―"]
	if not line.is_empty():
		values = [Words.damage(line), "%d%%" % line.hit, "%d%%" % line.crit]
	for i: int in 3:
		_text(136 + i * 140, y, 134, values[i], 26, LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
