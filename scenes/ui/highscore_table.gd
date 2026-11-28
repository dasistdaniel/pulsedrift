extends VBoxContainer
class_name HighscoreTable
## Arcade-Tabelle: Platz, Initialen, Punkte, Welle. Top 3 in Gold/Silber/Bronze,
## der eigene neue Eintrag blinkt.

const RANK_COLORS := [Color(1.0, 0.8, 0.2), Color(0.85, 0.88, 0.95), Color(0.9, 0.55, 0.3)]
const ROW_COLOR := Color(0.75, 0.8, 0.95)
const HIGHLIGHT := Color(0.2, 0.9, 1.0)

var highlight := -1
var key := "normal"         ## welche Liste angezeigt wird
var font_size := 30
var _rows: Array = []
var _t := 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	refresh()


func refresh() -> void:
	for c in get_children():
		remove_child(c)  # sofort raus, damit umgebende Container korrekt neu messen
		c.queue_free()
	_rows.clear()
	add_child(_row("PLATZ", "NAME", "PUNKTE", "WELLE", UiTheme.DIM, int(font_size * 0.65)))
	var entries := Highscores.list(key)
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "NOCH KEINE EINTRÄGE\nSPIEL EINEN RUN!"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", font_size)
		empty.add_theme_color_override("font_color", UiTheme.DIM)
		empty.custom_minimum_size = Vector2(0, 160)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(empty)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var c: Color = RANK_COLORS[i] if i < 3 else ROW_COLOR
		var r := _row("%2d." % (i + 1), e.name, "%08d" % e.score, "%d" % e.wave, c, font_size)
		_rows.append(r)
		add_child(r)


func _row(a: String, b: String, c: String, d: String, color: Color, size: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	for spec in [[a, 110, HORIZONTAL_ALIGNMENT_RIGHT], [b, 120, HORIZONTAL_ALIGNMENT_CENTER],
			[c, 230, HORIZONTAL_ALIGNMENT_RIGHT], [d, 110, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var l := Label.new()
		l.text = spec[0]
		l.custom_minimum_size = Vector2(spec[1], 0)
		l.horizontal_alignment = spec[2]
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", color)
		l.add_theme_constant_override("outline_size", 6)
		h.add_child(l)
	return h


func _process(delta: float) -> void:
	_t += delta
	if highlight >= 0 and highlight < _rows.size():
		# eigener Eintrag blinkt cyan/weiß (Farbe direkt setzen, nicht mit Rangfarbe mischen)
		var c := HIGHLIGHT if fmod(_t, 0.5) < 0.3 else Color(1, 1, 1)
		for l in _rows[highlight].get_children():
			l.add_theme_color_override("font_color", c)
