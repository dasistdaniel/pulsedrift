extends Control
class_name TouchControls
## Handy-Steuerung. Schaltet sich beim ersten Fingertipp ein (und bei echter Mausbewegung
## wieder aus), am PC ändert sich also nichts.
## - Steuern: irgendwo wischen – das Schiff bewegt sich relativ mit (Finger verdeckt es nicht).
## - Zwei runde Buttons unten rechts zünden Offensiv-/Defensiv-Powerup, oben links Pause.
## - Hochformat: laufende Runde pausiert; den Hinweis "Handy quer halten" zeigt die Webseite
##   selbst (HTML-Overlay aus export_presets.cfg), weil das Spielbild dann winzig ist.
## - Im Browser beim ersten Tipp Vollbild + Querformat-Sperre (wo der Browser das erlaubt).

const SENSITIVITY := 1.25          ## Weg des Schiffs pro Fingerweg
const BTN_R := 92.0
const BTN := {"offense": Vector2(1600, 930), "defense": Vector2(1800, 800)}
const PAUSE_RECT := Rect2(40, 112, 84, 72)

var _steer_index := -1
var _target := Vector3.ZERO
var _start_pos := Vector2.ZERO      ## Fingerposition beim Aufsetzen
var _start_target := Vector3.ZERO   ## Schiffsziel beim Aufsetzen
var _pressed := {"offense": 0.0, "defense": 0.0}
var _font: Font
var _fullscreen_tried := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiTheme.font()
	GameManager.state_changed.connect(func(s):
		_steer_index = -1
		# neue Runde: Ziel = Schiff, damit es nicht zur letzten Fingerposition springt
		if s == GameManager.State.PLAYING and GameManager.touch_mode and GameManager.player:
			GameManager.mouse_world = GameManager.player.global_position)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not GameManager.touch_mode:
			GameManager.set_touch_mode(true)
		if event is InputEventScreenTouch and event.pressed:
			_try_fullscreen()
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if GameManager.touch_mode and event.relative.length() > 3.0:
			GameManager.set_touch_mode(false)  # echte Maus benutzt
		return
	else:
		return

	if GameManager.state != GameManager.State.PLAYING or _portrait():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var kind := _button_at(event.position)
			if kind != "":
				_pressed[kind] = 0.25
				if kind == "offense":
					GameManager.use_offense()
				else:
					GameManager.use_defense()
				get_viewport().set_input_as_handled()
			elif PAUSE_RECT.grow(16).has_point(event.position):
				GameManager.pause()
				get_viewport().set_input_as_handled()
			elif _steer_index == -1:
				_steer_index = event.index
				_start_pos = event.position
				_start_target = GameManager.player.global_position if GameManager.player else Vector3.ZERO
				_start_target.y = 0.0
		elif event.index == _steer_index:
			_steer_index = -1
	elif event is InputEventScreenDrag and event.index == _steer_index:
		# Fingerweg seit dem Aufsetzen (in UI-Koordinaten, 1920 breit) → Weltweg
		var d: Vector2 = (event.position - _start_pos) * (32.0 / 1920.0) * SENSITIVITY
		_target = Vector3(clampf(_start_target.x + d.x, -15.4, 15.4), 0.0, clampf(_start_target.z + d.y, -8.6, 8.6))
		GameManager.mouse_world = _target



func _button_at(p: Vector2) -> String:
	for kind in BTN:
		if p.distance_to(BTN[kind]) <= BTN_R + 18.0:
			return kind
	return ""


func _portrait() -> bool:
	var s := get_viewport().get_visible_rect().size
	var w := DisplayServer.window_get_size()
	return w.y > w.x or s.y > s.x


## Browser: Vollbild + Querformat. Klappt nur innerhalb einer Nutzer-Geste, also beim Tippen.
func _try_fullscreen() -> void:
	if _fullscreen_tried or not OS.has_feature("web"):
		return
	_fullscreen_tried = true
	JavaScriptBridge.eval("""
		(function(){
			var el = document.documentElement;
			var req = el.requestFullscreen || el.webkitRequestFullscreen;
			if (!req || document.fullscreenElement) return;
			try {
				var p = req.call(el, {navigationUI: 'hide'});
				if (p && p.then) p.then(function(){
					if (screen.orientation && screen.orientation.lock) screen.orientation.lock('landscape').catch(function(){});
				}).catch(function(){});
			} catch (e) {}
		})();
	""", true)


func _process(delta: float) -> void:
	for k in _pressed:
		_pressed[k] = maxf(0.0, _pressed[k] - delta)
	if GameManager.touch_mode and _portrait() and GameManager.state == GameManager.State.PLAYING:
		GameManager.pause()
	visible = GameManager.touch_mode and GameManager.state == GameManager.State.PLAYING
	if visible:
		queue_redraw()


func _draw() -> void:
	_draw_button("offense", "LMB")
	_draw_button("defense", "RMB")
	# Pause-Button
	draw_rect(PAUSE_RECT, Color(0.02, 0.02, 0.06, 0.6))
	draw_rect(PAUSE_RECT, Color(0.55, 0.6, 0.75, 0.8), false, 3.0)
	for dx in [28.0, 48.0]:
		draw_rect(Rect2(PAUSE_RECT.position + Vector2(dx, 18), Vector2(10, 36)), Color(0.9, 0.93, 1.0, 0.9))


func _draw_button(kind: String, _label: String) -> void:
	var c0: Vector2 = BTN[kind]
	var q: Array = GameManager.queue_of(kind)
	var power: String = q[0] if not q.is_empty() else ""
	var col: Color = GameManager.POWER_COLORS.get(power, Color(0.35, 0.38, 0.5))
	var press: float = _pressed[kind] / 0.25
	var r := BTN_R * (1.0 - 0.08 * press)
	draw_circle(c0, r, Color(0.02, 0.02, 0.06, 0.55 if power == "" else 0.7))
	if press > 0.0:
		draw_circle(c0, r, Color(col.r, col.g, col.b, 0.35 * press))
	var w := 4.0 if power == "" else 6.0 + 3.0 * BeatSync.pulse
	draw_arc(c0, r, 0, TAU, 48, Color(col.r, col.g, col.b, 0.9), w, true)
	var title := "ANGRIFF" if kind == "offense" else "SCHUTZ"
	_ctext(c0 + Vector2(0, -26), title, 18, Color(0.6, 0.65, 0.8, 0.9))
	var short: String = GameManager.POWER_SHORT[power] if power != "" else "—"
	_ctext(c0 + Vector2(0, 14), short, 26, col if power != "" else Color(0.45, 0.48, 0.6))
	_ctext(c0 + Vector2(0, 50), "%d/%d" % [q.size(), GameManager.storage()], 22, Color(0.6, 0.65, 0.8, 0.9))


func _ctext(center: Vector2, text: String, fsize: int, color: Color) -> void:
	var w := 300.0
	draw_string_outline(_font, center - Vector2(w / 2, -fsize * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, w, fsize, 6, Color(0, 0, 0.04, color.a))
	draw_string(_font, center - Vector2(w / 2, -fsize * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, w, fsize, color)

