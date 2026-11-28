extends Control
## HUD: HP/Schild, Welle, Punkte, LMB/RMB-Slots, aktive Powerups, Banner, Fadenkreuz,
## Titel- und Game-Over-Bildschirm. Komplett über _draw gezeichnet, damit es scharf skaliert.

const CYAN := Color(0.2, 0.9, 1.0)
const MAGENTA := Color(1.0, 0.2, 0.85)
const DIM := Color(0.55, 0.6, 0.75)
const PANEL_BG := Color(0.02, 0.02, 0.06, 0.82)

var _font: Font
var _banner_title := ""
var _banner_sub := ""
var _banner_t := 0.0
var _slot_flash := {"offense": 0.0, "defense": 0.0}
var _state_time := 0.0
var _last_offense := ""
var _last_defense := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.theme()
	_font = UiTheme.font()
	GameManager.banner.connect(_on_banner)
	GameManager.slots_changed.connect(_on_slots)
	GameManager.state_changed.connect(func(_s): _state_time = 0.0)


func can_restart() -> bool:
	return GameManager.state == GameManager.State.GAME_OVER and _state_time > 1.0


func _on_banner(title: String, sub: String) -> void:
	_banner_title = title
	_banner_sub = sub
	_banner_t = 2.2


func _on_slots() -> void:
	if GameManager.offense_slot != "" and GameManager.offense_slot != _last_offense:
		_slot_flash.offense = 0.5
	if GameManager.defense_slot != "" and GameManager.defense_slot != _last_defense:
		_slot_flash.defense = 0.5
	_last_offense = GameManager.offense_slot
	_last_defense = GameManager.defense_slot


func _process(delta: float) -> void:
	_state_time += delta
	_banner_t = maxf(0.0, _banner_t - delta)
	for k in _slot_flash:
		_slot_flash[k] = maxf(0.0, _slot_flash[k] - delta)
	queue_redraw()


# ------------------------------------------------------------------ Zeichnen
func _text(pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 8) -> void:
	if outline > 0:
		draw_string_outline(_font, pos, text, align, width, size, outline, Color(0, 0, 0.04, color.a))
	draw_string(_font, pos, text, align, width, size, color)


func _ctext(y: float, text: String, font_size: int, color: Color, outline := 8) -> void:
	_text(Vector2(0, y), text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER, 1920.0, outline)


func _draw() -> void:
	match GameManager.state:
		GameManager.State.TITLE:
			return  # Hauptmenü ist eine eigene Szene (main_menu.tscn)
		GameManager.State.GAME_OVER:
			_draw_game_over()
			return
	_draw_status()
	_draw_slots()
	_draw_boss()
	_draw_banner()


func _draw_status() -> void:
	# HP- und Schild-Pips
	_text(Vector2(40, 52), "HULL", 20, DIM)
	var x := 40.0
	for i in GameManager.max_hp:
		var r := Rect2(x, 64, 26, 26)
		if i < GameManager.hp:
			draw_rect(r, Color(0.95, 0.97, 1.0))
			draw_rect(r.grow(-7), CYAN)
		else:
			draw_rect(r, Color(0.4, 0.45, 0.6, 0.8), false, 3.0)
		x += 34
	for i in GameManager.shield:
		var c := Vector2(x + 13, 77)
		var pts := PackedVector2Array([c + Vector2(0, -15), c + Vector2(13, 0), c + Vector2(0, 15), c + Vector2(-13, 0)])
		draw_colored_polygon(pts, Color(0.35, 0.65, 1.0))
		x += 32
	# Phönix-Kern bereit
	if GameManager.stat("phoenix") > 0:
		var gold := Color(1.0, 0.8, 0.2, 0.75 + 0.25 * BeatSync.pulse)
		var c := Vector2(x + 18, 77)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(9, 0), c + Vector2(0, 16), c + Vector2(-9, 0)]), gold)
		_text(Vector2(x + 34, 86), "PHÖNIX", 18, gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	# Welle
	_ctext(60, "WELLE %d" % GameManager.wave, 34, Color(1, 1, 1))
	# Punkte
	_text(Vector2(1880 - 600, 62), "%08d" % GameManager.score, 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT, 600)
	_text(Vector2(1880 - 600, 96), "BEST %08d" % maxi(GameManager.best_score, GameManager.score), 20, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 600)


func _draw_boss() -> void:
	var b = GameManager.boss
	if b == null or not is_instance_valid(b):
		return
	var r := Rect2(960 - 380, 112, 760, 18)
	var orange := Color(1.0, 0.45, 0.1)
	_text(Vector2(r.position.x, r.position.y - 8), "HEAVY · " + b.BOSS_NAME, 20, orange, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	draw_rect(r.grow(3), Color(0, 0, 0, 0.7))
	if b.phase <= 1:
		# Schildphase: ein Segment pro Geschützturm
		var seg := (r.size.x - 3 * 6) / 4.0
		for i in 4:
			var sr := Rect2(r.position.x + i * (seg + 6), r.position.y, seg, r.size.y)
			if i < b.turrets_alive:
				draw_rect(sr, Color(1.0, 0.75, 0.15))
			else:
				draw_rect(sr, Color(0.4, 0.3, 0.2, 0.6), false, 2.0)
		_text(Vector2(r.position.x, r.position.y + 44), "GESCHÜTZE %d/4 · KERN GESCHÜTZT" % b.turrets_alive, 18, DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 6)
	else:
		var c := Color(1.0, 0.2, 0.25) if b.phase == 3 else orange
		draw_rect(Rect2(r.position, Vector2(r.size.x * b.hp_fraction(), r.size.y)), c)
		draw_line(Vector2(r.position.x + r.size.x * 0.4, r.position.y - 3), Vector2(r.position.x + r.size.x * 0.4, r.end.y + 3), Color(1, 1, 1, 0.6), 2.0)
		var label := "KERN INSTABIL" if b.phase == 3 else "KERN VERWUNDBAR"
		var a := 0.6 + 0.4 * BeatSync.pulse if b.phase == 3 else 1.0
		_text(Vector2(r.position.x, r.position.y + 44), label, 18, Color(c.r, c.g, c.b, a), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 6)


func _draw_slots() -> void:
	_slot(Rect2(960 - 330, 960, 310, 84), "LMB · OFFENSIV", GameManager.offense_slot, _slot_flash.offense)
	_slot(Rect2(960 + 20, 960, 310, 84), "RMB · DEFENSIV", GameManager.defense_slot, _slot_flash.defense)
	# Streif-Reaktor: Ladeleiste unter dem Offensiv-Slot
	if GameManager.stat("graze") > 0:
		var r := Rect2(960 - 330, 1052, 310, 8)
		var k := float(GameManager.graze_charge) / GameManager.GRAZE_FULL
		draw_rect(r, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color(1.0, 0.8, 0.2) if k < 1.0 else Color(1, 1, 1))
		_text(Vector2(r.position.x - 92, r.end.y + 2), "STREIF", 16, Color(1.0, 0.8, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	# aktive Powerups als Leisten über den Slots
	var player = GameManager.player
	if player == null:
		return
	var y := 930.0
	for p in player.active_powers():
		var c: Color = GameManager.POWER_COLORS[p[0]]
		var r := Rect2(960 - 200, y, 400, 12)
		draw_rect(r, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position, Vector2(r.size.x * p[1], r.size.y)), c)
		_text(Vector2(960 - 200, y - 6), GameManager.POWER_NAMES[p[0]].to_upper(), 18, c, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		y -= 40


func _slot(r: Rect2, label: String, power: String, flash: float) -> void:
	var c: Color = GameManager.POWER_COLORS.get(power, Color(0.35, 0.38, 0.5))
	draw_rect(r, PANEL_BG)
	if flash > 0.0:
		draw_rect(r, Color(c.r, c.g, c.b, flash * 0.8))
	var bw := 3.0 if power == "" else 4.0 + BeatSync.pulse * 2.0
	draw_rect(r, c, false, bw)
	_text(r.position + Vector2(16, 28), label, 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	if power == "":
		_text(r.position + Vector2(16, 66), "— leer —", 26, Color(0.4, 0.43, 0.55), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	else:
		_text(r.position + Vector2(16, 66), GameManager.POWER_NAMES[power], 28, c, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


func _draw_banner() -> void:
	if _banner_t <= 0.0:
		return
	var a := clampf(_banner_t / 0.4, 0.0, 1.0) * clampf((2.2 - _banner_t) / 0.15, 0.0, 1.0)
	var size := int(72 + 10 * clampf((2.2 - _banner_t) / 0.2, 0.0, 1.0))
	_ctext(420, _banner_title, size, Color(1, 1, 1, a), 12)
	if _banner_sub != "":
		_ctext(480, _banner_sub, 34, Color(1.0, 0.8, 0.2, a))


func _draw_game_over() -> void:
	var a := clampf(_state_time / 0.6, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.03, 0, 0.04, 0.6 * a))
	_ctext(400, "SCHIFF ZERSTÖRT", 110, Color(1.0, 0.25, 0.4, a), 14)
	_ctext(500, "PUNKTE  %d" % GameManager.score, 44, Color(1, 1, 1, a))
	_ctext(556, "WELLE  %d" % GameManager.wave, 32, Color(CYAN.r, CYAN.g, CYAN.b, a))
	if GameManager.score >= GameManager.best_score and GameManager.score > 0:
		_ctext(610, "NEUER BESTWERT!", 30, Color(1.0, 0.8, 0.2, a))
	else:
		_ctext(610, "BESTWERT  %d" % GameManager.best_score, 26, Color(DIM.r, DIM.g, DIM.b, a))
	if can_restart():
		_ctext(780, "KLICKEN FÜR HAUPTMENÜ", 38, Color(1, 1, 1, 0.75 + 0.25 * sin(_state_time * 2.5)))
