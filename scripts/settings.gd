extends Node
## Autoload: Spieler-Einstellungen (Vollbild, Lautstärken, Screen-Shake), gespeichert in
## user://settings.cfg. Legt die Audio-Busse "Music" und "SFX" an. Muss vor BeatSync/Sfx laden.

signal changed

const PATH := "user://settings.cfg"

var fullscreen := false
var music_volume := 0.8   ## 0..1
var sfx_volume := 0.8     ## 0..1
var shake := 1.0          ## 0..1, Faktor für Screen-Shake
var difficulty := 1       ## 0 leicht, 1 normal, 2 schwer (zuletzt gewählt)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
		shake = cfg.get_value("game", "shake", shake)
		difficulty = cfg.get_value("game", "difficulty", difficulty)
	_apply_audio()
	if fullscreen and not Engine.is_embedded_in_editor():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## F11 oder Alt+Enter (falls der Desktop F11 abfängt) – überall im Spiel.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key == KEY_F11 or ((key == KEY_ENTER or key == KEY_KP_ENTER) and event.alt_pressed):
			set_fullscreen(not is_fullscreen())
			get_viewport().set_input_as_handled()


func can_fullscreen() -> bool:
	return not Engine.is_embedded_in_editor()  # eingebettetes Spiel kann nur Fenstermodus


func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	if not can_fullscreen():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	fullscreen = on
	save()


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_audio()
	save()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_audio()
	save()


func set_difficulty(d: int) -> void:
	difficulty = clampi(d, 0, 2)
	save()


func set_shake(v: float) -> void:
	shake = clampf(v, 0.0, 1.0)
	save()


func _apply_audio() -> void:
	for pair in [["Music", music_volume], ["SFX", sfx_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.0001)))
		AudioServer.set_bus_mute(i, pair[1] <= 0.001)
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("game", "shake", shake)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.save(PATH)
	changed.emit()
