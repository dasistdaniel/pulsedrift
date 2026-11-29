extends Control
## 3-Karten-Auswahl nach jeder Welle. Läuft während der Pause (process_mode ALWAYS).

const CARD_SIZE := Vector2(400, 520)

var _cards_box: HBoxContainer
var _title: Label
var _locked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.0, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_title = Label.new()
	_title.text = "UPGRADE WÄHLEN"
	_title.add_theme_font_size_override("font_size", 56)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 150)
	_title.size = Vector2(1920, 80)
	add_child(_title)

	_cards_box = HBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 48)
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.position = Vector2(0, 290)
	_cards_box.size = Vector2(1920, CARD_SIZE.y)
	add_child(_cards_box)
	GameManager.draft_requested.connect(open)


func open(cards: Array) -> void:
	_locked = false
	for c in _cards_box.get_children():
		c.queue_free()
	visible = true
	modulate.a = 0.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	Sfx.play("ui_select", -8.0, 0.0, 0.8)
	if cards.any(func(c): return c.rarity == Cards.Rarity.LEGENDARY):
		Sfx.play("wave_clear", -4.0, 0.0, 1.4)  # Fanfare für legendäre Karten
	for i in cards.size():
		var btn := _make_card(cards[i])
		_cards_box.add_child(btn)
		var inner: Control = btn.get_child(0)
		inner.modulate.a = 0.0
		inner.position.y = 80
		var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		t.tween_property(inner, "position:y", 0.0, 0.35).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(inner, "modulate:a", 1.0, 0.25).set_delay(0.08 * i)


func _style(color: Color, bg: Color, border: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = color
	s.set_border_width_all(border)
	s.set_corner_radius_all(4)
	s.shadow_color = Color(color.r, color.g, color.b, 0.25)
	s.shadow_size = 12 if border > 3 else 0
	return s


func _make_card(card: Dictionary) -> Button:
	var rc: Color = Cards.RARITY_COLORS[card.rarity]
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(s, empty)

	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = CARD_SIZE
	panel.pivot_offset = CARD_SIZE / 2
	var legendary: bool = card.rarity == Cards.Rarity.LEGENDARY
	var normal := _style(rc, Color(0.07, 0.05, 0.02, 0.97) if legendary else Color(0.035, 0.035, 0.08, 0.96), 5 if legendary else 3)
	var hover := _style(rc, Color(0.12, 0.09, 0.03, 0.98) if legendary else Color(0.07, 0.07, 0.14, 0.98), 7 if legendary else 6)
	if legendary:
		normal.shadow_size = 22
		normal.shadow_color = Color(rc.r, rc.g, rc.b, 0.35)
		hover.shadow_size = 30
		hover.shadow_color = Color(rc.r, rc.g, rc.b, 0.5)
	panel.add_theme_stylebox_override("panel", normal)
	btn.add_child(panel)
	if legendary:
		# sanftes goldenes Pulsieren
		var pulse := panel.create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		pulse.tween_property(panel, "self_modulate", Color(1.25, 1.15, 0.9), 0.7).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(panel, "self_modulate", Color(1, 1, 1), 0.7).set_trans(Tween.TRANS_SINE)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.position = Vector2(28, 28)
	vb.size = CARD_SIZE - Vector2(56, 56)
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	vb.add_child(_label(card.cat.to_upper(), 20, Color(0.55, 0.6, 0.75)))
	var glyph := _label(_glyph(card.id), 96, rc)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.custom_minimum_size.y = 150
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vb.add_child(glyph)
	var name_l := _label(card.name, 34, rc)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(name_l)
	var desc := _label(card.desc, 24, Color(0.9, 0.93, 1.0))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(desc)
	var lvl: int = GameManager.taken_cards.get(card.id, 0)
	var footer := "%s   ·   Stufe %d/%d" % [Cards.RARITY_NAMES[card.rarity].to_upper(), lvl + 1, card.max]
	vb.add_child(_label(footer, 18, rc))

	btn.mouse_entered.connect(func():
		if _locked: return
		panel.add_theme_stylebox_override("panel", hover)
		var t := panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t.tween_property(panel, "scale", Vector2.ONE * 1.05, 0.1)
		Sfx.play("ui_hover", -10.0, 0.05))
	btn.mouse_exited.connect(func():
		panel.add_theme_stylebox_override("panel", normal)
		var t := panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t.tween_property(panel, "scale", Vector2.ONE, 0.1))
	btn.pressed.connect(func(): _choose(card, panel))
	return btn


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _glyph(id: String) -> String:
	return {"split_core": "⋔", "rapid_cycling": "≫", "ricochet": "⟲", "piercing": "➶",
		"thrusters": "▲", "gravity": "◎", "hull": "✚", "bass_emp": "◉", "capacitor": "⚡", "storage": "☰",
		"beat_drop": "✺", "phoenix": "♛", "graze": "≈", "drone": "◈"}.get(id, "◆")


func _choose(card: Dictionary, panel: Control) -> void:
	if _locked:
		return
	_locked = true
	Sfx.play("ui_select", -4.0, 0.0)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "scale", Vector2.ONE * 1.15, 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func():
		visible = false
		GameManager.pick_card(card))
