extends Control
## Hauptmenü: Spielen / Einstellungen / Beenden.

const CYAN := UiTheme.CYAN
const MAGENTA := UiTheme.MAGENTA
const DIM := UiTheme.DIM
const BUTTON_SIZE := Vector2(480, 78)

var _main_box: VBoxContainer
var _settings: SettingsPanel
var _scores: HighscorePanel
var _info: Label
var _challenge: Label
var _controls: Label
var _subtitle: Label
var _logo: Array = []
var _diff_box: VBoxContainer
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP  # Klicks nicht ans Spiel durchreichen

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.02, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	for spec in [[Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.4), 0, 156], [Color(1, 1, 1), 14, 150]]:
		var l := _label("PULSE DRIFT", 150, spec[0], spec[1])
		_place_centered(l, spec[2])
		_logo.append(l)
	_subtitle = _label("BULLET HELL · IN EINFACH", 32, CYAN)
	_place_centered(_subtitle, 330)
	# Herausforderung aus einem geteilten Link
	var c: Dictionary = GameManager.challenge
	_challenge = _label("", 24, Color(1.0, 0.8, 0.2), 6)
	if not c.is_empty():
		_challenge.text = "» %s FORDERT DICH HERAUS: %s PUNKTE · WELLE %d · %s «" % [
			c.name, Share.fmt(c.score), c.wave, GameManager.DIFFICULTY_NAMES[c.difficulty]]
	_place_centered(_challenge, 384)

	_main_box = make_button_column(self, Vector2(960 - BUTTON_SIZE.x / 2, 440), [
		["SPIELEN", _on_play],
		["HIGHSCORES", _on_scores],
		["EINSTELLUNGEN", _on_settings],
		["BEENDEN", func(): get_tree().quit()],
	])

	_settings = SettingsPanel.new()
	add_child(_settings)
	_settings.position = Vector2(960 - 410, 410)
	_settings.closed.connect(func(): _show_settings(false))

	_build_difficulty()

	_scores = HighscorePanel.new()
	add_child(_scores)
	_scores.position = Vector2(960 - 330, 90)
	_scores.size = Vector2(660, 0)
	_scores.closed.connect(func(): _show_settings(false))

	_controls = _label("", 20, DIM, 6)
	_place_centered(_controls, 930)
	_update_controls_hint()
	GameManager.touch_mode_changed.connect(_update_controls_hint)
	_info = _label("", 22, Color(1.0, 0.8, 0.2), 6)
	_place_centered(_info, 980)

	GameManager.state_changed.connect(_on_state)
	_on_state(GameManager.state)


## Baut eine Spalte Neon-Buttons ([Text, Callable], …) – auch vom Pausenmenü genutzt.
static func make_button_column(parent: Control, pos: Vector2, entries: Array) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.position = pos
	box.size = Vector2(BUTTON_SIZE.x, 0)
	parent.add_child(box)
	for e in entries:
		var b := Button.new()
		b.text = e[0]
		b.custom_minimum_size = BUTTON_SIZE
		b.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
		b.pressed.connect(e[1])
		box.add_child(b)
	return box


func _label(text: String, size: int, color: Color, outline := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", outline)
	return l


func _place_centered(l: Label, y: float) -> void:
	add_child(l)
	l.position = Vector2(0, y)
	l.size = Vector2(1920, 0)


func _on_state(s: int) -> void:
	visible = s == GameManager.State.TITLE
	if visible:
		_show_settings(false)
		var parts: Array[String] = []
		var l := Highscores.list(GameManager.difficulty_key())
		if not l.is_empty():
			parts.append("HIGHSCORE %s: %s %d" % [GameManager.DIFFICULTY_NAMES[GameManager.difficulty], l[0].name, l[0].score])
		if GameManager.last_wave > 0:
			parts.append("LETZTER RUN: WELLE %d · %d PUNKTE" % [GameManager.last_wave, GameManager.last_score])
		_info.text = "   ·   ".join(parts)


func _update_controls_hint() -> void:
	if GameManager.touch_mode:
		_controls.text = "FINGER WISCHEN — STEUERN   ·   SCHIESSEN AUTOMATISCH   ·   RUNDE BUTTONS — POWERUPS"
	else:
		_controls.text = "MAUS — AUSWEICHEN   ·   ZIELEN & SCHIESSEN AUTOMATISCH   ·   LMB / RMB — POWERUPS   ·   ESC — PAUSE"


func _show_settings(on: bool) -> void:
	_main_box.visible = not on
	_subtitle.visible = not on
	_challenge.visible = not on
	_scores.visible = false
	_diff_box.visible = false
	for l in _logo:
		l.visible = true
	if on:
		_settings.open()
	else:
		_settings.visible = false


func _on_scores() -> void:
	Sfx.play("ui_select", -6.0, 0.0, 0.9)
	_main_box.visible = false
	_subtitle.visible = false
	_challenge.visible = false
	_settings.visible = false
	for l in _logo:
		l.visible = false  # die volle Liste braucht den Platz
	_scores.open()


func _on_play() -> void:
	Sfx.play("ui_select", -6.0, 0.0, 0.9)
	_main_box.visible = false
	_challenge.visible = false
	_refresh_difficulty()
	_diff_box.visible = true


## Auswahl Leicht / Normal / Schwer mit Kurzbeschreibung; die zuletzt gewählte ist markiert.
func _build_difficulty() -> void:
	_diff_box = VBoxContainer.new()
	_diff_box.add_theme_constant_override("separation", 16)
	_diff_box.position = Vector2(960 - 380, 420)
	_diff_box.size = Vector2(760, 0)
	add_child(_diff_box)
	for d in 3:
		var b := Button.new()
		b.custom_minimum_size = Vector2(760, 104)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("difficulty", d)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(v)
		var name_l := _label(GameManager.DIFFICULTY_NAMES[d], 38, GameManager.DIFFICULTY_COLORS[d])
		v.add_child(name_l)
		v.add_child(_label(GameManager.DIFFICULTY_DESC[d].to_upper(), 18, DIM, 4))
		b.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
		b.pressed.connect(func():
			Sfx.play("ui_select", -4.0, 0.0)
			GameManager.start_run(d))
		_diff_box.add_child(b)
	var back := Button.new()
	back.text = "ZURÜCK"
	back.custom_minimum_size = BUTTON_SIZE
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func():
		Sfx.play("ui_select", -6.0, 0.0, 0.8)
		_show_settings(false))
	_diff_box.add_child(back)
	_diff_box.visible = false


func _refresh_difficulty() -> void:
	for b in _diff_box.get_children():
		if not b.has_meta("difficulty"):
			continue
		var d: int = b.get_meta("difficulty")
		var c: Color = GameManager.DIFFICULTY_COLORS[d]
		var selected: bool = d == Settings.difficulty
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.035, 0.035, 0.09, 0.92)
		box.border_color = c if selected else Color(0.32, 0.36, 0.55)
		box.set_border_width_all(4 if selected else 2)
		box.set_corner_radius_all(4)
		var hover := box.duplicate()
		hover.border_color = c
		hover.set_border_width_all(4)
		hover.bg_color = Color(0.06, 0.08, 0.16, 0.95)
		hover.shadow_color = Color(c.r, c.g, c.b, 0.3)
		hover.shadow_size = 12
		b.add_theme_stylebox_override("normal", box)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)


func _on_settings() -> void:
	Sfx.play("ui_select", -6.0, 0.0, 0.9)
	_show_settings(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _settings.visible:
			_settings.close()
		elif _scores.visible:
			_scores.close()
		elif _diff_box.visible:
			_show_settings(false)
		else:
			return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_subtitle.modulate.a = 0.8 + 0.2 * sin(_t * 1.5)
		_challenge.modulate.a = 0.75 + 0.25 * BeatSync.pulse
