extends Node
## Automatischer Spieltest: steuert die Maus per Autopilot, zündet Powerups, erzwingt Draft und
## Game Over und speichert Screenshots. Start:
##   godot --path . -- --autotest=<ausgabeordner>

var out_dir := ""
var t := 0.0
var _steps: Array = []
var _shot_i := 0
var _autopilot := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _steps.is_empty():
		return
	_steps = [
		[1.5, func(): _shot("title")],
		[2.0, func():
			GameManager.start_run()
			GameManager.max_hp = 99
			GameManager.hp = 99
			_autopilot = true],
		[7.0, func(): _shot("wave1_early")],
		[11.0, func(): _shot("wave1_bullets")],
		[11.5, func():
			GameManager.offense_queue = ["hyper_beam"]
			GameManager.use_offense()],
		[12.5, func(): _shot("hyper_beam")],
		[14.5, func():
			GameManager.defense_queue = ["emp"]
			GameManager.use_defense()],
		[14.7, func(): _shot("emp")],
		[16.0, func():
			GameManager.offense_queue = ["overdrive"]
			GameManager.use_offense()
			GameManager.defense_queue = ["phase_shield"]
			GameManager.use_defense()],
		[17.0, func(): _shot("overdrive_phase")],
		[18.0, func(): GameManager.arena.spawn_pickup(Vector3(4, 0, -3), "offense", "hyper_beam")],
		[18.3, func(): _shot("pickup")],
		[19.0, func(): _clear_wave()],
		[23.5, func(): _shot("draft")],
		[24.0, func(): _pick_first()],
		[30.0, func(): _shot("wave2")],
		[30.5, func():
			GameManager.wave = 6
			GameManager.start_wave(6)],
		[42.0, func(): _shot("wave6")],
		[43.0, func():
			GameManager.hp = 1
			GameManager.damage_player()],
		[45.0, func(): _shot("game_over")],
		[45.5, func(): get_tree().quit()],
	]


func use_enemy_steps() -> void:
	_steps = [
		[1.0, func(): _shot("title_calm")],
		[1.5, func():
			GameManager.start_run()
			GameManager.max_hp = 99
			GameManager.hp = 99
			_autopilot = true
			GameManager.wave = 6
			GameManager.start_wave(6)],
		[2.5, func():
			GameManager.arena.spawn_enemy_now("sniper", Vector3(-12, 0, -6))
			GameManager.arena.spawn_enemy_now("sniper", Vector3(12, 0, 6))],
		[7.0, func(): _shot("mix_a")],
		[9.0, func(): _shot("mix_b")],
		[11.0, func(): _shot("mix_c")],
		[13.0, func(): _shot("mix_d")],
		[15.0, func(): _shot("mix_e")],
		[15.5, func():
			for e in GameManager.arena.get_enemies():
				if e.has_method("_on_beat") == false and e.get_script().resource_path.ends_with("splitter.gd"):
					e.die()],
		[15.7, func(): _shot("splitter_split")],
		[16.0, func():
			GameManager.hp = 1
			GameManager.damage_player()],
		[18.0, func(): _shot("game_over")],
		[18.2, func():
			Input.parse_input_event(_click())
			],
		[18.5, func(): GameManager.to_title()],
		[19.5, func(): _shot("back_to_title")],
		[20.0, func(): get_tree().quit()],
	]


func _click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func use_menu_steps() -> void:
	_steps = [
		[1.5, func(): _shot("menu")],
		[2.0, func(): _menu()._on_settings()],
		[2.5, func():
			Settings.set_music_volume(0.5)
			Settings.set_shake(0.3)],
		[3.0, func(): _shot("settings")],
		[3.2, func():
			print("settings: music=", Settings.music_volume, " shake=", Settings.shake,
				" bus_db=", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))],
		[3.5, func(): _menu()._on_back()],
		[4.0, func(): _shot("menu_back")],
		[4.5, func(): _menu()._main_box.get_child(0).pressed.emit()],
		[5.5, func(): print("after SPIELEN: state=", GameManager.state, " menu_visible=", _menu().visible)],
		[6.0, func(): _shot("playing")],
		[6.5, func(): get_tree().quit()],
	]


func _menu() -> Node:
	return get_tree().root.get_node("Main/UI/MainMenu")


func use_pause_steps() -> void:
	_steps = [
		[1.0, func(): _menu()._main_box.get_child(0).pressed.emit()],
		[1.2, func(): _autopilot = true],
		[5.0, func(): _shot("playing_no_reticle")],
		[5.2, func(): _esc()],
		[5.6, func(): _log("nach Esc")],
		[6.0, func(): _shot("pause")],
		[6.2, func(): _pause_menu()._box.get_child(1).pressed.emit()],
		[6.6, func(): _shot("pause_settings")],
		[6.8, func(): _esc()],
		[7.0, func(): _log("Esc in Einstellungen (soll PAUSED bleiben)")],
		[7.2, func(): _esc()],
		[7.6, func(): _log("Esc in Pause (soll PLAYING sein)")],
		[8.0, func(): _esc()],
		[8.3, func(): _pause_menu()._box.get_child(2).pressed.emit()],
		[8.8, func(): _log("Hauptmenü (soll TITLE sein)")],
		[9.2, func(): _shot("back_in_menu")],
		[9.5, func(): get_tree().quit()],
	]


func _esc() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)


func _log(what: String) -> void:
	print("PAUSE ", what, ": state=", GameManager.State.keys()[GameManager.state], " tree_paused=", get_tree().paused,
		" pause_menu=", _pause_menu().visible, " settings=", _pause_menu()._settings.visible, " last_wave=", GameManager.last_wave)


func _pause_menu() -> Node:
	return get_tree().root.get_node("Main/UI/PauseMenu")


var _pattern := ""
var _yaw_min := INF
var _yaw_max := -INF
var _align_err := 0.0
var _align_n := 0


## Schiffsverhalten ohne Gegner: Kreisflug im Menü, Maus-Zittern, Spielstart.
func use_ship_steps() -> void:
	_steps = [
		[0.5, func(): _pattern = "circle"],
		[2.6, func(): _shot("menu_circle_a")],
		[3.4, func():
			_shot("menu_circle_b")
			print("SHIP Kreisflug: mittlere Abweichung Nase vs. Flugrichtung = %.1f°" % rad_to_deg(_align_err / maxi(_align_n, 1)))],
		[3.5, func():
			_pattern = "jitter"
			_yaw_min = INF
			_yaw_max = -INF],
		[4.0, func(): _yaw_min = INF; _yaw_max = -INF],
		[6.0, func(): print("SHIP Maus-Zittern: Drehbereich = %.1f°" % rad_to_deg(_yaw_max - _yaw_min))],
		[6.1, func():
			_menu()._main_box.get_child(0).pressed.emit()
			_pattern = "circle"],
		[7.6, func():
			_shot("ingame_no_enemy")
			print("SHIP Spielstart: Gegner=", GameManager.arena.get_enemies().size())],
		[8.0, func(): get_tree().quit()],
	]


func _ship_probe(delta: float) -> void:
	var p = GameManager.player
	if _pattern == "circle":
		GameManager.mouse_world = Vector3(sin(t * 1.6) * 6.0, 0, cos(t * 1.6) * 4.0)
		if t > 1.5 and p.vel.length() > 3.0:
			var fwd := Vector3(-sin(p._yaw), 0, -cos(p._yaw))
			_align_err += absf(fwd.signed_angle_to(p.vel.normalized(), Vector3.UP))
			_align_n += 1
	elif _pattern == "jitter":
		GameManager.mouse_world = Vector3(2.0 + randf_range(-0.15, 0.15), 0, 1.0 + randf_range(-0.15, 0.15))
		_yaw_min = minf(_yaw_min, p._yaw)
		_yaw_max = maxf(_yaw_max, p._yaw)


func _card(id: String) -> Dictionary:
	for c in Cards.POOL:
		if c.id == id:
			return c
	return {}


## Legendäre Karten: Draft-Look, Drohne, Beat Drop, Grazing, Phönix.
func use_legend_steps() -> void:
	_steps = [
		[1.0, func():
			GameManager.start_run()
			GameManager.set_state(GameManager.State.DRAFT)
			get_tree().root.get_node("Main/UI/CardDraft").open([_card("phoenix"), _card("beat_drop"), _card("rapid_cycling")])],
		[2.2, func(): _shot("legend_draft")],
		[2.4, func():
			get_tree().root.get_node("Main/UI/CardDraft").visible = false
			GameManager.set_state(GameManager.State.PLAYING)
			GameManager.max_hp = 99
			GameManager.hp = 99
			for id in ["beat_drop", "phoenix", "graze", "drone"]:
				GameManager.apply_card(_card(id))
			GameManager.wave = 4
			GameManager.start_wave(4)
			_autopilot = true],
		[8.0, func(): _shot("drone_beatdrop")],
		[12.0, func():
			print("LEGEND Grazing: charge=", GameManager.graze_charge, " offense_queue=", GameManager.offense_queue, " score=", GameManager.score)
			_shot("graze_hud")],
		[12.5, func():
			GameManager.max_hp = 3
			GameManager.hp = 1
			GameManager.damage_player()],
		[12.6, func(): print("LEGEND Phönix 1. Treffer: state=", GameManager.State.keys()[GameManager.state], " hp=", GameManager.hp, " phoenix=", GameManager.stat("phoenix"), " invuln=%.1f" % GameManager.player.invuln)],
		[12.9, func(): _shot("phoenix_revive")],
		[16.5, func():
			GameManager.hp = 1
			GameManager.damage_player()],
		[16.7, func(): print("LEGEND Phönix 2. Treffer: state=", GameManager.State.keys()[GameManager.state])],
		[17.0, func(): get_tree().quit()],
	]


## Regression: Hyper-Beam kurz vor Wellenende darf im Draft nicht weiterklingen.
func use_beam_draft_steps() -> void:
	_steps = [
		[1.0, func():
			GameManager.start_run()
			GameManager.max_hp = 99
			GameManager.hp = 99
			_autopilot = true],
		[4.0, func():
			GameManager.offense_queue = ["hyper_beam"]
			GameManager.use_offense()
			_clear_wave()],
		[4.05, func(): _beam_log("Beam aktiv, Welle geräumt")],
		[6.5, func(): _beam_log("Im Draft (Sound muss pausiert sein)")],
		[6.7, func(): _pick_first()],
		[7.3, func(): _beam_log("Nächste Welle (Beam muss aus sein)")],
		[10.0, func(): _beam_log("Beam abgelaufen")],
		[10.2, func(): get_tree().quit()],
	]


func _beam_log(what: String) -> void:
	print("BEAM ", what, ": state=", GameManager.State.keys()[GameManager.state],
		" beam_time=%.2f" % GameManager.player.beam_time,
		" sound_playing=", Sfx._beam.playing, " sound_paused=", Sfx._beam.stream_paused)


## Hauptmenü-Patrouille, Highscore-Liste, Namenseingabe nach Game Over.
func use_scores_steps() -> void:
	_steps = [
		[2.5, func(): _shot("menu_patrol")],
		[3.0, func(): _menu()._on_scores()],
		[3.6, func(): _shot("menu_highscores")],
		[4.0, func():
			_menu()._scores.close()
			_menu()._main_box.get_child(0).pressed.emit()],
		[5.0, func():
			GameManager.score = 20500
			GameManager.wave = 9
			GameManager.hp = 1
			GameManager.damage_player()],
		[7.0, func(): _shot("name_entry")],
		[7.2, func(): _key_char("D")],
		[7.4, func(): _key_char("A")],
		[7.6, func(): _key_char("N")],
		[7.9, func(): _shot("name_typed")],
		[8.1, func(): _key(KEY_ENTER)],
		[8.6, func():
			print("SCORES rank=", Highscores.last_rank, " eintrag=", Highscores.list(Highscores.last_key)[Highscores.last_rank])
			_shot("table")],
		[9.0, func(): get_tree().root.get_node("Main/UI/GameOverPanel")._menu_button.pressed.emit()],
		[9.6, func():
			print("SCORES state=", GameManager.State.keys()[GameManager.state])
			_shot("menu_after")],
		[10.0, func(): get_tree().quit()],
	]


func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)


func _key_char(c: String) -> void:
	var e := InputEventKey.new()
	e.keycode = OS.find_keycode_from_string(c)
	e.unicode = c.unicode_at(0)
	e.pressed = true
	Input.parse_input_event(e)


## Schwierigkeitsgrade: Bullet-Dichte (Leicht vs. Schwer), Hüllen-Reparatur, Highscore-Listen.
func use_difficulty_steps() -> void:
	_steps = [
		[1.0, func(): _menu()._on_play()],
		[1.6, func(): _shot("difficulty_picker")],
		[2.0, func(): _diff_run(0)],
		[12.0, func():
			print("DIFF Leicht: abgefeuerte Gegner-Bullets in 10 s = ", GameManager.arena.bullets.spawned_total)
			_shot("easy_wave6")],
		[12.2, func(): _diff_run(2)],
		[22.2, func():
			print("DIFF Schwer: abgefeuerte Gegner-Bullets in 10 s = ", GameManager.arena.bullets.spawned_total)
			_shot("hard_wave6")],
		[22.5, func():
			GameManager.start_run(1)
			GameManager.hp = 1
			_clear_wave()],
		[23.6, func():
			print("DIFF Normal: HP nach Wellenende = ", GameManager.hp, "/", GameManager.max_hp)
			_shot("normal_repaired")],
		[24.0, func():
			GameManager.start_run(2)
			GameManager.hp = 1
			_clear_wave()],
		[25.1, func(): print("DIFF Schwer: HP nach Wellenende = ", GameManager.hp, "/", GameManager.max_hp)],
		[25.5, func():
			GameManager.to_title()
			_menu()._on_scores()],
		[26.2, func():
			print("DIFF Listen: easy=", Highscores.list("easy").size(), " normal=", Highscores.list("normal").size(), " hard=", Highscores.list("hard").size())
			_shot("scores_tabs")],
		[26.5, func(): get_tree().quit()],
	]


## Run-Statistik auf dem Game-Over-Screen (mit Highscore-Eingabe und danach Tabelle).
func use_stats_steps() -> void:
	_steps = [
		[1.0, func():
			seed(77)
			GameManager.start_run(1)
			GameManager.max_hp = 99
			GameManager.hp = 99
			for id in ["rapid_cycling", "rapid_cycling", "split_core", "hull", "phoenix", "graze"]:
				GameManager.apply_card(Cards.POOL.filter(func(c): return c.id == id)[0])
			GameManager.hp = 99
			_autopilot = true],
		[30.0, func():
			_autopilot = false
			if GameManager.state == GameManager.State.DRAFT:
				_pick_first()],
		[31.0, func():
			GameManager.stats.phoenix = 0
			GameManager.hp = 1
			GameManager.damage_player()],
		[33.0, func():
			print("STATS run=", GameManager.run)
			_shot("stats_entry")],
		[33.3, func(): _key(KEY_ENTER)],
		[33.9, func(): _shot("stats_table")],
		[34.2, func(): get_tree().quit()],
	]
	# Karten-Draft unterwegs automatisch durchklicken
	for i in range(28):
		_steps.insert(1 + i, [2.0 + i, func():
			if GameManager.state == GameManager.State.DRAFT:
				_pick_first()])


## Powerup-Speicher: Einreihen, Abrufen der Reihe nach, Speicherbank-Karte, Überlauf.
func use_stack_steps() -> void:
	_steps = [
		[1.0, func():
			GameManager.start_run(1)
			GameManager.max_hp = 99
			GameManager.hp = 99
			_autopilot = true
			GameManager.collect("offense", "hyper_beam")
			GameManager.collect("offense", "overdrive")
			GameManager.collect("defense", "emp")
			print("STACK Basis: off=", GameManager.offense_queue, " def=", GameManager.defense_queue, " cap=", GameManager.storage())],
		[1.6, func(): _shot("stack_base")],
		[2.0, func():
			var ok: bool = GameManager.collect("offense", "hyper_beam")
			print("STACK Überlauf eingereiht=", ok, " score=", GameManager.score)],
		[2.3, func(): _shot("stack_overflow")],
		[2.6, func():
			for i in 3:
				GameManager.apply_card(Cards.POOL.filter(func(c): return c.id == "storage")[0])
			GameManager.collect("offense", "hyper_beam")
			GameManager.collect("offense", "overdrive")
			GameManager.collect("offense", "hyper_beam")
			GameManager.collect("defense", "phase_shield")
			GameManager.collect("defense", "emp")
			print("STACK +3 Speicherbank: off=", GameManager.offense_queue, " def=", GameManager.defense_queue, " cap=", GameManager.storage())],
		[3.2, func(): _shot("stack_full")],
		[3.5, func():
			GameManager.use_offense()
			print("STACK nach LMB: off=", GameManager.offense_queue)],
		[4.2, func(): _shot("stack_after_use")],
		[4.5, func(): get_tree().quit()],
	]


## Teilen: Herausforderung aus "--vs=…" im Menü, Game Over, Link kopieren (Zwischenablage
## wird danach wiederhergestellt).
func use_share_steps() -> void:
	var saved_clip := DisplayServer.clipboard_get()
	_steps = [
		[1.0, func():
			print("SHARE challenge=", GameManager.challenge, " parse(kaputt)=", Share.parse("x-1-2"), " fmt=", Share.fmt(1234567))
			_shot("menu_challenge")],
		[1.5, func():
			GameManager.start_run(GameManager.challenge.get("difficulty", 1))
			GameManager.score = 48230
			GameManager.wave = 12
			GameManager.hp = 1
			GameManager.damage_player()],
		[3.5, func(): _key(KEY_ENTER)],
		[4.2, func():
			get_tree().root.get_node("Main/UI/GameOverPanel")._share_button.pressed.emit()
			print("SHARE clipboard=<<", DisplayServer.clipboard_get(), ">>")
			_shot("share_copied")],
		[4.6, func():
			DisplayServer.clipboard_set(saved_clip)
			get_tree().quit()],
	]


func _diff_run(d: int) -> void:
	seed(1234)
	GameManager.start_run(d)
	GameManager.max_hp = 99
	GameManager.hp = 99
	GameManager.wave = 6
	GameManager.start_wave(6)
	GameManager.arena.bullets.spawned_total = 0
	_autopilot = true


func use_boss_steps() -> void:
	# --bosstype=carrier|warden testet die anderen Heavies (Welle 10 bzw. 15)
	var wave := 5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bosstype="):
			wave = 5 * (1 + GameManager.BOSS_ORDER.find(arg.get_slice("=", 1)))
	_steps = [
		[1.0, func():
			GameManager.start_run()
			GameManager.max_hp = 99
			GameManager.hp = 99
			_autopilot = true
			GameManager.start_wave(wave)],
		[5.5, func(): _shot("boss_entry")],
		[8.0, func(): _shot("boss_phase1a")],
		[10.0, func(): _shot("boss_phase1")],
		[10.5, func():
			for t in GameManager.boss.turrets_root.get_children():
				t.die()],
		[12.5, func(): _shot("boss_phase2")],
		[13.0, func(): GameManager.boss.take_damage(GameManager.boss.max_hp * 0.65)],
		[17.0, func(): _shot("boss_phase3")],
		[17.5, func(): GameManager.boss.take_damage(999.0)],
		[18.3, func(): _shot("boss_death")],
		[24.0, func(): _shot("after_boss")],
		[24.5, func(): get_tree().quit()],
	]


func _process(delta: float) -> void:
	t += delta
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # Maus des Nutzers nicht einfangen
	if _autopilot and GameManager.player and GameManager.player.alive:
		GameManager.mouse_world = Vector3(sin(t * 0.7) * 9.0, 0, cos(t * 1.1) * 5.0)
	if _pattern != "":
		_ship_probe(delta)
	while not _steps.is_empty() and t >= _steps[0][0]:
		_steps.pop_front()[1].call()


func _clear_wave() -> void:
	GameManager._spawn_queue.clear()
	for m in GameManager.arena.markers_root.get_children():
		m.queue_free()
	for e in GameManager.arena.get_enemies():
		e.die()


func _pick_first() -> void:
	var draft = get_tree().root.get_node("Main/UI/CardDraft")
	var btns = draft._cards_box.get_children()
	print("draft cards: ", btns.size())
	if btns.size() > 0:
		btns[0].pressed.emit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_shot_i += 1
	var path := "%s/%02d_%s.png" % [out_dir, _shot_i, name]
	img.save_png(path)
	print("track=", BeatSync.current_track, " beat=", BeatSync.beat_count, " state=", GameManager.state)
	print("shot: ", path, "  enemies=", GameManager.arena.get_enemies().size(),
		" ebullets=", GameManager.arena.bullets.enemy_bullets.size(), " fps=", Engine.get_frames_per_second())
