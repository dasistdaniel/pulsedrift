extends PanelContainer
class_name HighscorePanel
## Highscore-Liste fürs Hauptmenü (Top 10) mit Zurück-Button.

signal closed

var _table: HighscoreTable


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
	_table.highlight = Highscores.last_rank
	_table.refresh()
	visible = true


func close() -> void:
	if not visible:
		return
	Sfx.play("ui_select", -6.0, 0.0, 0.8)
	visible = false
	closed.emit()
