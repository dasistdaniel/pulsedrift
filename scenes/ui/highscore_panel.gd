extends PanelContainer
class_name HighscorePanel
## Highscore-Liste fürs Hauptmenü (Top 10) mit Zurück-Button.

signal closed

var _table: HighscoreTable
var _tabs: Array = []


func _ready() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.025, 0.07, 0.95)
	bg.border_color = Color(1.0, 0.8, 0.2, 0.7)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(32)
	add_theme_stylebox_override("panel", bg)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	add_child(v)
	var title := Label.new()
	title.text = "HIGHSCORES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	v.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	v.add_child(tabs)
	var group := ButtonGroup.new()
	for d in 3:
		var t := Button.new()
		t.text = GameManager.DIFFICULTY_NAMES[d]
		t.toggle_mode = true
		t.button_group = group
		t.custom_minimum_size = Vector2(180, 48)
		t.add_theme_font_size_override("font_size", 22)
		t.add_theme_color_override("font_pressed_color", GameManager.DIFFICULTY_COLORS[d])
		t.add_theme_color_override("font_hover_pressed_color", GameManager.DIFFICULTY_COLORS[d])
		t.focus_mode = Control.FOCUS_NONE
		t.pressed.connect(func(): _show(d))
		tabs.add_child(t)
		_tabs.append(t)
	_table = HighscoreTable.new()
	_table.font_size = 26
	v.add_child(_table)
	var back := Button.new()
	back.text = "ZURÜCK"
	back.custom_minimum_size = Vector2(480, 72)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.mouse_entered.connect(func(): Sfx.play("ui_hover", -10.0, 0.05))
	back.pressed.connect(close)
	v.add_child(back)
	visible = false


func open() -> void:
	_show(GameManager.difficulty)
	visible = true


func _show(d: int) -> void:
	_tabs[d].set_pressed_no_signal(true)
	_table.key = GameManager.DIFFICULTY_KEYS[d]
	_table.highlight = Highscores.last_rank if Highscores.last_key == _table.key else -1
	_table.refresh()
	_shrink.call_deferred()


## Panel an die (ggf. kürzere) Liste anpassen – Container schrumpfen sonst nicht von selbst.
func _shrink() -> void:
	await get_tree().process_frame
	size = Vector2(size.x, 0)


func close() -> void:
	if not visible:
		return
	Sfx.play("ui_select", -6.0, 0.0, 0.8)
	visible = false
	closed.emit()
