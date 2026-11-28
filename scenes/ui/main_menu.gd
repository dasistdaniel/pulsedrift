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
var _subtitle: Label
var _logo: Array = []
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

	_scores = HighscorePanel.new()
	add_child(_scores)
	_scores.position = Vector2(960 - 330, 90)
	_scores.size = Vector2(660, 0)
	_scores.closed.connect(func(): _show_settings(false))

	_place_centered(_label("MAUS — AUSWEICHEN   ·   ZIELEN & SCHIESSEN AUTOMATISCH   ·   LMB / RMB — POWERUPS   ·   ESC — PAUSE", 20, DIM, 6), 930)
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
		if not Highscores.entries.is_empty():
			var top: Dictionary = Highscores.entries[0]
			parts.append("HIGHSCORE %s %d" % [top.name, top.score])
		if GameManager.last_wave > 0:
			parts.append("LETZTER RUN: WELLE %d · %d PUNKTE" % [GameManager.last_wave, GameManager.last_score])
		_info.text = "   ·   ".join(parts)


func _show_settings(on: bool) -> void:
	_main_box.visible = not on
	_subtitle.visible = not on
	_scores.visible = false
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
	_settings.visible = false
	for l in _logo:
		l.visible = false  # die volle Liste braucht den Platz
	_scores.open()


func _on_play() -> void:
	Sfx.play("ui_select", -4.0, 0.0)
	GameManager.start_run()


func _on_settings() -> void:
	Sfx.play("ui_select", -6.0, 0.0, 0.9)
	_show_settings(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _settings.visible:
			_settings.close()
		elif _scores.visible:
			_scores.close()
		else:
			return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_subtitle.modulate.a = 0.8 + 0.2 * sin(_t * 1.5)
