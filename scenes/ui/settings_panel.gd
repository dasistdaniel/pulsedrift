extends PanelContainer
class_name SettingsPanel
## Einstellungs-Panel (Vollbild, Musik, Effekte, Screen-Shake) – genutzt von Haupt- und Pausenmenü.
## Werte gelten sofort und werden über den Settings-Autoload gespeichert.

signal closed

const DIM := UiTheme.DIM

var _fs_button: Button
var _sliders := {}


func _ready() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.025, 0.07, 0.95)
	bg.border_color = Color(0.32, 0.36, 0.55)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(36)
	add_theme_stylebox_override("panel", bg)
	size = Vector2(820, 0)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	add_child(v)
	var title := Label.new()
	title.text = "EINSTELLUNGEN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	v.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 22)
	v.add_child(grid)

	_fs_button = Button.new()
	_fs_button.custom_minimum_size = Vector2(380, 60)
	_fs_button.add_theme_font_size_override("font_size", 26)
	_fs_button.pressed.connect(func():
		Sfx.play("ui_select", -6.0, 0.0)
		Settings.set_fullscreen(not Settings.is_fullscreen()))
	_row(grid, "VOLLBILD", _fs_button, null)
	_slider_row(grid, "music", "MUSIK", Settings.set_music_volume, false)
	_slider_row(grid, "sfx", "EFFEKTE", Settings.set_sfx_volume, true)
	_slider_row(grid, "shake", "SCREEN-SHAKE", Settings.set_shake, false)

	var back := Button.new()
	back.text = "ZURÜCK"
	back.custom_minimum_size = Vector2(480, 78)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
	back.pressed.connect(close)
	v.add_child(back)
	visible = false


func open() -> void:
	# Regler auf die aktuellen Werte setzen, ohne erneut zu speichern
	for key in _sliders:
		_sliders[key].set_value_no_signal(Settings.get(key + "_volume") if key != "shake" else Settings.shake)
		_sliders[key].value_changed.emit(_sliders[key].value)
	visible = true


func close() -> void:
	if not visible:
		return
	Sfx.play("ui_select", -6.0, 0.0, 0.8)
	visible = false
	closed.emit()


func _row(grid: GridContainer, text: String, control: Control, value_label: Label) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(260, 0)
	l.add_theme_color_override("font_color", DIM)
	grid.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(control)
	grid.add_child(value_label if value_label else Control.new())


func _slider_row(grid: GridContainer, key: String, text: String, setter: Callable, preview_sfx: bool) -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(380, 32)
	var val := Label.new()
	val.custom_minimum_size = Vector2(90, 0)
	s.value_changed.connect(func(v: float): val.text = "%d %%" % roundi(v * 100))
	s.value_changed.connect(func(v: float):
		if not visible:
			return
		setter.call(v)
		if preview_sfx:
			Sfx.play("pickup", -6.0, 0.0))
	_sliders[key] = s
	_row(grid, text, s, val)


func _process(_delta: float) -> void:
	if not visible:
		return
	if Settings.can_fullscreen():
		_fs_button.disabled = false
		_fs_button.text = ("AN" if Settings.is_fullscreen() else "AUS") + "   [F11]"
	else:
		_fs_button.disabled = true
		_fs_button.text = "IM EDITOR NICHT MÖGLICH"
