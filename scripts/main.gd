extends Node
## Wurzel: Pixel-Viewport, Maus→Welt-Projektion und Eingaben (nur Maus im Gameplay).

@onready var view: SubViewportContainer = $GameView
@onready var hud: Control = $UI/HUD


var _autotest := false

func _ready() -> void:
	GameManager.set_state(GameManager.State.TITLE)
	# Handy-Steuerung über dem HUD, unter Menüs/Draft/Pause (wird erst bei Touch sichtbar)
	var touch := TouchControls.new()
	$UI.add_child(touch)
	$UI.move_child(touch, 1)
	# Web/Compatibility: Shader einmal vorab übersetzen, sonst ruckelt es bei jedem neuen Effekt
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		var warm: Node = preload("res://scripts/shader_warmup.gd").new()
		add_child(warm)
		warm.finished.connect(warm.queue_free)
		warm.run.call_deferred($GameView/SubViewport/Arena, self)
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("debug"):
		add_child(preload("res://scripts/perf_monitor.gd").new())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autotest="):
			var t: Node = load("res://tools/autotest.gd").new()
			t.out_dir = arg.get_slice("=", 1)
			if "--boss" in OS.get_cmdline_user_args():
				t.use_boss_steps()
			if "--enemies" in OS.get_cmdline_user_args():
				t.use_enemy_steps()
			if "--menu" in OS.get_cmdline_user_args():
				t.use_menu_steps()
			if "--pause" in OS.get_cmdline_user_args():
				t.use_pause_steps()
			if "--ship" in OS.get_cmdline_user_args():
				t.use_ship_steps()
			if "--legend" in OS.get_cmdline_user_args():
				t.use_legend_steps()
			if "--beamdraft" in OS.get_cmdline_user_args():
				t.use_beam_draft_steps()
			if "--scores" in OS.get_cmdline_user_args():
				t.use_scores_steps()
			if "--difficulty" in OS.get_cmdline_user_args():
				t.use_difficulty_steps()
			if "--stats" in OS.get_cmdline_user_args():
				t.use_stats_steps()
			if "--stack" in OS.get_cmdline_user_args():
				t.use_stack_steps()
			if "--share" in OS.get_cmdline_user_args():
				t.use_share_steps()
			add_child(t)
			_autotest = true


func _process(_delta: float) -> void:
	if _autotest or GameManager.touch_mode:
		return  # Touch: touch_controls.gd setzt das Ziel relativ zum Finger
	# Projektion auf die Spielfläche (Y = 0). Bei orthografischer Top-Down-Kamera ist der Raycast
	# eine lineare Abbildung; wir rechnen mit der unverwackelten Basis-Kamera, damit Screen-Shake
	# und Beat-Zoom das Schiff nicht zittern lassen.
	var n := view.get_local_mouse_position() / view.size
	GameManager.mouse_world = Vector3((n.x - 0.5) * 32.0, 0.0, (n.y - 0.5) * 18.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return  # aus Fingertipps erzeugte Klicks zünden keine Powerups (dafür gibt es Buttons)
		match GameManager.state:
			GameManager.State.PLAYING:
				if event.button_index == MOUSE_BUTTON_LEFT:
					GameManager.use_offense()
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					GameManager.use_defense()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if GameManager.state == GameManager.State.PLAYING:
				GameManager.pause()
				get_viewport().set_input_as_handled()


## Fenster verliert den Fokus (Alt+Tab o. Ä.) → automatisch pausieren.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _autotest:
		GameManager.pause()
