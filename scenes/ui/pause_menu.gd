extends Control
## Pausenmenü (Esc im Spiel): Weiter / Einstellungen / Hauptmenü. Esc setzt fort bzw. schließt
## die Einstellungen. Läuft während der Pause (process_mode ALWAYS).

const BUTTON_SIZE := Vector2(480, 78)

var _box: VBoxContainer
var _title: Label
var _settings: SettingsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.0, 0.04, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_title = Label.new()
	_title.text = "PAUSE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 96)
	_title.add_theme_constant_override("outline_size", 12)
	_title.position = Vector2(0, 250)
	_title.size = Vector2(1920, 0)
	add_child(_title)

	_box = preload("res://scenes/ui/main_menu.gd").make_button_column(self, Vector2(960 - BUTTON_SIZE.x / 2, 440), [
		["WEITER", resume],
		["EINSTELLUNGEN", _on_settings],
		["HAUPTMENÜ", _on_quit_to_menu],
	])

	_settings = SettingsPanel.new()
	add_child(_settings)
	_settings.position = Vector2(960 - 410, 330)
	_settings.closed.connect(func(): _show_settings(false))

	visible = false
	GameManager.state_changed.connect(func(s):
		visible = s == GameManager.State.PAUSED
		if visible:
			_show_settings(false))


func _show_settings(on: bool) -> void:
	_box.visible = not on
	_title.visible = not on
	if on:
		_settings.open()
	else:
		_settings.visible = false


func resume() -> void:
	Sfx.play("ui_select", -6.0, 0.0)
	GameManager.resume()


func _on_settings() -> void:
	Sfx.play("ui_select", -6.0, 0.0, 0.9)
	_show_settings(true)


func _on_quit_to_menu() -> void:
	Sfx.play("ui_select", -4.0, 0.0, 0.8)
	GameManager.to_title()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _settings.visible:
			_settings.close()
		else:
			resume()
		get_viewport().set_input_as_handled()
