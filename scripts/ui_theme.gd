class_name UiTheme
## Gemeinsamer Look für alle UI-Elemente: Monospace-Arcade-Font mit Outline, Neon-Buttons & -Slider.

const CYAN := Color(0.2, 0.9, 1.0)
const MAGENTA := Color(1.0, 0.2, 0.85)
const DIM := Color(0.55, 0.6, 0.75)

static var _theme: Theme
static var _font: Font


static func font() -> Font:
	if _font == null:
		# Eingebettete Schrift (DejaVu, freie Lizenz) – im Browser gibt es keine System-Schriften.
		# DejaVu Sans Bold als Fallback für Symbole, die der Mono-Schnitt nicht hat (⋔ ⟲ ≫).
		var f: FontFile = load("res://assets/fonts/DejaVuSansMono-Bold.ttf")
		f.fallbacks = [load("res://assets/fonts/DejaVuSans-Bold.ttf")]
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = f
	return _font


static func _box(bg: Color, border: Color, width: int, glow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	if glow > 0:
		s.shadow_color = Color(border.r, border.g, border.b, 0.3)
		s.shadow_size = glow
	return s


static func theme() -> Theme:
	if _theme == null:
		var t := Theme.new()
		t.default_font = font()
		t.default_font_size = 26
		t.set_color("font_color", "Label", Color(0.92, 0.95, 1.0))
		t.set_color("font_outline_color", "Label", Color(0.0, 0.0, 0.04))
		t.set_constant("outline_size", "Label", 8)

		# Buttons
		t.set_stylebox("normal", "Button", _box(Color(0.035, 0.035, 0.09, 0.9), Color(0.32, 0.36, 0.55), 2))
		t.set_stylebox("hover", "Button", _box(Color(0.06, 0.08, 0.16, 0.95), CYAN, 3, 12))
		t.set_stylebox("pressed", "Button", _box(Color(0.1, 0.04, 0.12, 0.95), MAGENTA, 3, 12))
		t.set_stylebox("disabled", "Button", _box(Color(0.03, 0.03, 0.06, 0.7), Color(0.2, 0.22, 0.3), 2))
		var focus := _box(Color(0, 0, 0, 0), Color(CYAN.r, CYAN.g, CYAN.b, 0.6), 2)
		focus.draw_center = false
		t.set_stylebox("focus", "Button", focus)
		t.set_color("font_color", "Button", Color(0.85, 0.9, 1.0))
		t.set_color("font_hover_color", "Button", Color(0.75, 1.0, 1.0))
		t.set_color("font_pressed_color", "Button", MAGENTA)
		t.set_color("font_focus_color", "Button", Color(0.85, 0.9, 1.0))
		t.set_color("font_disabled_color", "Button", Color(0.38, 0.4, 0.5))
		t.set_font_size("font_size", "Button", 34)

		# Slider
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.13, 0.15, 0.26)
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		track.set_corner_radius_all(3)
		var fill := track.duplicate()
		fill.bg_color = CYAN
		var fill_hi := track.duplicate()
		fill_hi.bg_color = Color(0.6, 1.0, 1.0)
		t.set_stylebox("slider", "HSlider", track)
		t.set_stylebox("grabber_area", "HSlider", fill)
		t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
		_theme = t
	return _theme
