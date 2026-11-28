extends Node
## Diagnose (nur Web, mit ?debug in der URL): schreibt alle 2 s Bildrate, längsten Frame,
## Ruckler (> 50 ms), CPU-Zeit und Audio-Zustand in die Browser-Konsole.
## Zum Eingrenzen lassen sich Effekte abschalten: ?debug&noglow&noparticles&nogrid&nohud

var _t := 0.0
var _frames := 0
var _max_ms := 0.0
var _hitches := 0
var _proc_ms := 0.0
var _last_pos := -1.0
var _last_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var q := str(JavaScriptBridge.eval("location.search"))
	var arena = GameManager.arena
	if q.contains("noglow"):
		arena.get_node("WorldEnvironment").environment.glow_enabled = false
	if q.contains("noparticles"):
		arena.fx.set_meta("disabled", true)
		arena.player._trail.emitting = false
	if q.contains("nogrid"):
		arena.floor_mesh.visible = false
	if q.contains("nohud"):
		get_tree().root.get_node("Main/UI/HUD").visible = false
	print("[perf] Diagnose aktiv (", q, "). Renderer=", RenderingServer.get_current_rendering_method(),
		" Audio=", AudioServer.get_driver_name(),
		" Playback-Typ=", ProjectSettings.get_setting("audio/general/default_playback_type.web", "?"),
		" Busse=", AudioServer.bus_count)
	print("[perf] Anzeige: ", JavaScriptBridge.eval("(() => { const c = document.querySelector('#canvas'); return 'devicePixelRatio=' + window.devicePixelRatio + ' canvas=' + c.width + 'x' + c.height + ' css=' + c.clientWidth + 'x' + c.clientHeight + ' image-rendering=' + getComputedStyle(c).imageRendering; })()"))


func _process(delta: float) -> void:
	# Echte Wanduhrzeit (delta ist bei Hitstop/time_scale verzerrt)
	var now_us := Time.get_ticks_usec()
	var real := (now_us - _last_us) / 1000000.0 if _last_us > 0 else delta
	_last_us = now_us
	var ms := real * 1000.0
	_frames += 1
	_max_ms = maxf(_max_ms, ms)
	_proc_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if ms > 50.0:
		_hitches += 1
	if ms > 90.0:
		var now := Time.get_ticks_msec()
		var ev: Array[String] = []
		for e in GameManager.recent_events:
			if now - e[0] < 400:
				ev.append("%s (vor %d ms)" % [e[1], now - e[0]])
		print("[hitch] %.0f ms  state=%s  ereignisse: %s" % [ms, GameManager.State.keys()[GameManager.state], ", ".join(ev) if ev else "-"])
	_t += real
	if _t >= 2.0:
		var p: AudioStreamPlayer = BeatSync._player
		var pos := p.get_playback_position()
		print("[perf] fps=%.0f max=%.0fms ruckler=%d cpu_process=%.1fms drawcalls=%d nodes=%d bullets=%d | musik pos=%.2f %s" % [
			_frames / _t, _max_ms, _hitches, _proc_ms / _frames,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			GameManager.arena.bullets.enemy_bullets.size(),
			pos, "läuft" if absf(pos - _last_pos) > 0.01 else "STEHT"])
		_last_pos = pos
		_t = 0.0
		_frames = 0
		_max_ms = 0.0
		_hitches = 0
		_proc_ms = 0.0
