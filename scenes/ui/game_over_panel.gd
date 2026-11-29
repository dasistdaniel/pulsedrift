extends Control
## Nach dem Game Over: Arcade-Namenseingabe (3 Zeichen), falls der Run in die Top 10 kommt,
## danach die Highscore-Liste mit hervorgehobenem Eintrag und Button zurück ins Hauptmenü.
## Links daneben die Run-Statistik, rechts die im Run gewählten Karten.
##
## Eingabe: Buchstabe anklicken = auswählen · Mausrad oder ▲/▼ = ändern · Tastatur A–Z/0–9 tippt
## direkt · Rücktaste = zurück · Enter oder EINTRAGEN = bestätigen.

const CYAN := UiTheme.CYAN
const DIM := UiTheme.DIM
const SLOT_SIZE := Vector2(120, 140)

var _entry_box: VBoxContainer
var _slots: Array = []        # Buttons mit je einem Zeichen
var _letters: Array = []      # Indizes in Highscores.CHARS
var _active := 0
var _table: HighscoreTable
var _table_box: VBoxContainer
var _table_title: Label
var _menu_button: Button
var _share_button: Button
var _versus: Label
var _share_t := 0.0
var _entry_hint: Label
var _stats_panel: PanelContainer
var _stats_grid: GridContainer
var _cards_panel: PanelContainer
var _cards_list: VBoxContainer
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_entry()
	_build_table()
	_build_stats()
	visible = false
	GameManager.state_changed.connect(_on_state)


# ------------------------------------------------------------------ Aufbau
func _build_entry() -> void:
	_entry_box = VBoxContainer.new()
	_entry_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_entry_box.add_theme_constant_override("separation", 14)
	_entry_box.position = Vector2(0, 330)
	_entry_box.size = Vector2(1920, 0)
	add_child(_entry_box)

	_entry_box.add_child(_label("NEUER HIGHSCORE!", 48, Color(1.0, 0.8, 0.2)))
	_entry_box.add_child(_label("GIB DEINE INITIALEN EIN", 24, DIM))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_entry_box.add_child(row)
	for i in Highscores.NAME_LEN:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)
		col.add_child(_arrow("▲", i, 1))
		var slot := Button.new()
		slot.custom_minimum_size = SLOT_SIZE
		slot.add_theme_font_size_override("font_size", 96)
		slot.focus_mode = Control.FOCUS_NONE
		slot.pressed.connect(func(): _select(i))
		col.add_child(slot)
		_slots.append(slot)
		col.add_child(_arrow("▼", i, -1))

	var ok := Button.new()
	ok.text = "EINTRAGEN"
	ok.custom_minimum_size = Vector2(420, 72)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.focus_mode = Control.FOCUS_NONE
	ok.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
	ok.pressed.connect(_confirm)
	_entry_box.add_child(ok)
	_entry_hint = _label("", 18, DIM)
	_entry_box.add_child(_entry_hint)


func _arrow(glyph: String, slot: int, dir: int) -> Button:
	var b := Button.new()
	b.text = glyph
	b.custom_minimum_size = Vector2(SLOT_SIZE.x, 44)
	b.add_theme_font_size_override("font_size", 22)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		_select(slot)
		_change(dir))
	return b


func _build_table() -> void:
	_table_box = VBoxContainer.new()
	_table_box.add_theme_constant_override("separation", 18)
	_table_box.position = Vector2(960 - 330, 330)
	_table_box.size = Vector2(660, 0)
	add_child(_table_box)
	_table_title = _label("HIGHSCORES", 30, Color(1, 1, 1))
	_table_box.add_child(_table_title)
	_table = HighscoreTable.new()
	_table.font_size = 26
	_table_box.add_child(_table)
	_versus = _label("", 24, Color(1.0, 0.8, 0.2))
	_table_box.add_child(_versus)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	_table_box.add_child(row)
	_share_button = Button.new()
	_share_button.text = "ERGEBNIS TEILEN"
	_share_button.custom_minimum_size = Vector2(320, 72)
	_share_button.focus_mode = Control.FOCUS_NONE
	_share_button.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
	_share_button.pressed.connect(_share)
	row.add_child(_share_button)
	_menu_button = Button.new()
	_menu_button.text = "HAUPTMENÜ"
	_menu_button.custom_minimum_size = Vector2(320, 72)
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
	_menu_button.pressed.connect(func():
		Sfx.play("ui_select", -4.0, 0.0)
		GameManager.to_title())
	row.add_child(_menu_button)
	var hint := _label("KOPIERT EINEN LINK MIT DEINEM ERGEBNIS – EINFACH BEI WHATSAPP EINFÜGEN", 16, DIM)
	_table_box.add_child(hint)


func _side_panel(x: float, title: String) -> Array:
	var panel := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.02, 0.06, 0.85)
	bg.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.35)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", bg)
	panel.position = Vector2(x, 330)
	panel.custom_minimum_size = Vector2(440, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(_label(title, 26, CYAN))
	return [panel, v]


func _build_stats() -> void:
	var left := _side_panel(130, "RUN-STATISTIK")
	_stats_panel = left[0]
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 24)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	left[1].add_child(_stats_grid)
	var right := _side_panel(1920 - 130 - 440, "KARTEN")
	_cards_panel = right[0]
	_cards_list = VBoxContainer.new()
	_cards_list.add_theme_constant_override("separation", 6)
	right[1].add_child(_cards_list)


func _fill_stats() -> void:
	var r: Dictionary = GameManager.run
	for c in _stats_grid.get_children() + _cards_list.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var secs := int(r.time)
	var dc: Color = GameManager.DIFFICULTY_COLORS[GameManager.difficulty]
	var rows := [
		["Schwierigkeit", GameManager.DIFFICULTY_NAMES[GameManager.difficulty], dc],
		["Spielzeit", "%d:%02d" % [secs / 60, secs % 60], null],
		["Wellen geschafft", str(maxi(GameManager.wave - 1, 0)), null],
		["Abschüsse", str(r.kills), null],
		["Bosse besiegt", str(r.bosses), Color(1.0, 0.8, 0.2) if r.bosses > 0 else null],
		["Treffer kassiert", str(r.hits), null],
		["Vom Schild geblockt", str(r.blocked), null],
		["Powerups gesammelt", str(r.pickups), null],
		["Powerups eingesetzt", str(r.powers), null],
		["Bullets aufgelöst", str(r.cleared), null],
	]
	if GameManager.taken_cards.has("graze"):
		rows.append(["Streifschüsse", str(r.grazes), null])
	if r.phoenix > 0:
		rows.append(["Phönix ausgelöst", str(r.phoenix), Color(1.0, 0.8, 0.2)])
	for row in rows:
		var k := _label(row[0], 20, DIM)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stats_grid.add_child(k)
		var v := _label(row[1], 20, row[2] if row[2] != null else Color(0.95, 0.97, 1.0))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_stats_grid.add_child(v)
	# Karten zusammenfassen: "Rapid Cycling ×3", seltenste zuerst
	var counts := {}
	var order: Array = []
	for card in r.cards:
		if not counts.has(card.id):
			order.append(card)
		counts[card.id] = counts.get(card.id, 0) + 1
	order.sort_custom(func(a, b): return a.rarity > b.rarity)
	if order.is_empty():
		_cards_list.add_child(_label("keine", 20, DIM))
	for card in order:
		var n: int = counts[card.id]
		var l := _label(card.name + ("  ×%d" % n if n > 1 else ""), 20, Cards.RARITY_COLORS[card.rarity])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_cards_list.add_child(l)
	_stats_panel.size = Vector2.ZERO
	_cards_panel.size = Vector2.ZERO


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ------------------------------------------------------------------ Ablauf
func _on_state(s: int) -> void:
	if s != GameManager.State.GAME_OVER:
		visible = false
		return
	_entry_box.visible = false
	_table_box.visible = false
	_fill_stats()
	_stats_panel.modulate.a = 0.0
	_cards_panel.modulate.a = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	await get_tree().create_timer(1.2, true, false, true).timeout
	if GameManager.state != GameManager.State.GAME_OVER:
		return
	for p in [_stats_panel, _cards_panel]:
		create_tween().tween_property(p, "modulate:a", 1.0, 0.4)
	if Highscores.qualifies(GameManager.score, GameManager.difficulty_key()):
		_start_entry()
	else:
		Highscores.last_rank = -1
		_show_table(-1)


func _start_entry() -> void:
	_letters.clear()
	var proposal := Highscores.last_name.rpad(Highscores.NAME_LEN, "A")
	for i in Highscores.NAME_LEN:
		_letters.append(maxi(Highscores.CHARS.find(proposal[i]), 0))
	_active = 0
	_entry_hint.text = "▲/▼ ANTIPPEN ÄNDERT · EINTRAGEN BESTÄTIGT" if GameManager.touch_mode \
		else "MAUSRAD ODER ▲/▼ ÄNDERT · TASTATUR TIPPT DIREKT · ENTER BESTÄTIGT"
	_entry_box.visible = true
	_refresh_slots()
	Sfx.play("wave_clear", -4.0, 0.0, 1.2)


func _show_table(rank: int) -> void:
	_entry_box.visible = false
	_table.key = GameManager.difficulty_key()
	_table_title.text = "HIGHSCORES · " + GameManager.DIFFICULTY_NAMES[GameManager.difficulty]
	_table_title.add_theme_color_override("font_color", GameManager.DIFFICULTY_COLORS[GameManager.difficulty])
	_table.highlight = rank
	_table.refresh()
	_share_t = 0.0
	_share_button.text = "ERGEBNIS TEILEN"
	_versus.text = _versus_text()
	_versus.visible = _versus.text != ""
	_table_box.visible = true


## Herausforderung aus dem Link: gleiche Schwierigkeit → geschlagen oder wie viel fehlt.
func _beaten_name() -> String:
	var c: Dictionary = GameManager.challenge
	if c.is_empty() or c.difficulty != GameManager.difficulty or GameManager.score <= c.score:
		return ""
	return c.name


func _versus_text() -> String:
	var c: Dictionary = GameManager.challenge
	if c.is_empty() or c.difficulty != GameManager.difficulty:
		return ""
	if GameManager.score > c.score:
		return "%s GESCHLAGEN! (+%s)" % [c.name, Share.fmt(GameManager.score - c.score)]
	return "NOCH %s PUNKTE BIS %s" % [Share.fmt(c.score - GameManager.score + 1), c.name]


func _share() -> void:
	var player_name: String = Highscores.last_name.substr(0, Highscores.NAME_LEN)
	Share.copy(Share.make_text(player_name, GameManager.score, GameManager.wave, GameManager.difficulty, _beaten_name()))
	Sfx.play("pickup", -4.0, 0.0, 1.2)
	_share_button.text = "LINK KOPIERT ✓"
	_share_t = 2.5


func _select(i: int) -> void:
	_active = clampi(i, 0, Highscores.NAME_LEN - 1)
	_refresh_slots()


func _change(dir: int) -> void:
	var n := Highscores.CHARS.length()
	_letters[_active] = posmod(_letters[_active] + dir, n)
	Sfx.play("ui_hover", -8.0, 0.0, 1.0 + 0.02 * _letters[_active])
	_refresh_slots()


func _type(ch: String) -> void:
	var idx := Highscores.CHARS.find(ch.to_upper())
	if idx < 0:
		return
	_letters[_active] = idx
	Sfx.play("ui_hover", -8.0, 0.0, 1.3)
	if _active < Highscores.NAME_LEN - 1:
		_active += 1
	_refresh_slots()


func _confirm() -> void:
	var player_name := ""
	for i in _letters:
		player_name += Highscores.CHARS[i]
	var rank := Highscores.add(player_name, GameManager.score, GameManager.wave, GameManager.difficulty_key())
	GameManager.best_score = Highscores.best(GameManager.difficulty_key())
	Sfx.play("ui_select", -2.0, 0.0)
	_show_table(rank)


func _refresh_slots() -> void:
	for i in _slots.size():
		var b: Button = _slots[i]
		b.text = Highscores.CHARS[_letters[i]]
		var active: bool = i == _active
		b.add_theme_color_override("font_color", CYAN if active else Color(0.9, 0.93, 1.0))
		b.add_theme_color_override("font_hover_color", CYAN if active else Color(0.9, 0.93, 1.0))
		b.self_modulate = Color(1.2, 1.2, 1.2) if active else Color(0.75, 0.75, 0.8)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _entry_box.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		# Mausrad irgendwo ändert den aktiven Buchstaben
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_change(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_change(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_confirm()
			KEY_BACKSPACE, KEY_LEFT:
				_select(_active - 1)
			KEY_RIGHT:
				_select(_active + 1)
			KEY_UP:
				_change(1)
			KEY_DOWN:
				_change(-1)
			_:
				if event.unicode > 0:
					_type(char(event.unicode))
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _share_t > 0.0:
		_share_t -= delta
		if _share_t <= 0.0:
			_share_button.text = "ERGEBNIS TEILEN"
	if not visible or not _entry_box.visible:
		return
	_t += delta
	# aktiver Buchstabe pulsiert im Takt
	var b: Button = _slots[_active]
	b.scale = Vector2.ONE * (1.0 + 0.04 * BeatSync.pulse)
	b.pivot_offset = SLOT_SIZE / 2
