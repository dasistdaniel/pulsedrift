extends Node
## Autoload: Musik-Director + 135-BPM-Uhr.
## Feuert `beat_hit` exakt im Takt. Die Zeit kommt aus der Audio-Wiedergabe (inkl. Mix-Offset und
## Latenz), damit Grafik und Kick deckungsgleich sind. Läuft die Audio-Uhr nicht (z. B.
## Dummy-Treiber), springt eine interne Uhr ein.
##
## Tracks wechseln immer auf einem Taktanfang, die Beat-Zählung läuft dabei ungebrochen weiter.
## Sets: "menu" (Titel), "game" (rotiert alle 2 Durchläufe ≈ 57 s), "boss".

signal beat_hit(beat_count: int)

const BPM := 135.0
const BEAT_LEN := 60.0 / BPM          # 0.444 s
const BAR_LEN := BEAT_LEN * 4.0
const TRACK_BEATS := 64               # alle Tracks: 16 Takte
const TRACK_LEN := TRACK_BEATS * BEAT_LEN
const PLAYS_PER_TRACK := 2
const SETS := {
	"menu": ["music_menu"],
	"game": ["music_drive_a", "music_drive_b", "music_drive_c"],
	"boss": ["music_boss"],
}

var beat_count := -1
var pulse := 0.0        ## 1.0 auf dem Beat, klingt schnell ab – für Shader & Kamera
var beat_phase := 0.0   ## 0..1 innerhalb des aktuellen Beats
var song_time := 0.0
var current_track := ""

var _player: AudioStreamPlayer
var _streams := {}
var _set := ""
var _set_index := 0
var _track_offset := 0.0   # song_time, bei der der aktuelle Durchlauf des Tracks begann
var _plays := 0
var _last_pos := 0.0
var _wrapped_pos := 0.0
var _clock := 0.0
var _audio_stalled := 0.0
var _pending := ""
var _switch_at := INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for list in SETS.values():
		for n in list:
			var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
			s.loop = true
			s.loop_offset = 0.0
			_streams[n] = s
	_player = AudioStreamPlayer.new()
	_player.volume_db = -6.0
	_player.bus = &"Music"
	add_child(_player)
	_set = "menu"
	current_track = SETS.menu[0]
	_player.stream = _streams[current_track]
	_player.play()


## Wechselt das Musik-Set; der Track springt am nächsten Taktanfang um.
func play_set(set_name: String) -> void:
	if set_name == _set or not SETS.has(set_name):
		return
	_set = set_name
	var list: Array = SETS[set_name]
	_set_index = randi() % list.size()
	_queue(list[_set_index], ceilf((song_time + 0.05) / BAR_LEN) * BAR_LEN)


func _queue(track: String, at: float) -> void:
	_pending = track
	_switch_at = at


func _process(delta: float) -> void:
	_clock += delta
	var pos := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	if pos < _last_pos - 1.0:
		_track_offset += TRACK_LEN
		_plays += 1
	if absf(pos - _last_pos) < 0.000001:
		_audio_stalled += delta
	else:
		_audio_stalled = 0.0
	_last_pos = pos

	# Im Browser (Sample-Modus) springt die Position beim Loop nicht auf 0 zurück, sondern
	# zählt weiter – Durchläufe dann aus der Position selbst ableiten.
	while pos >= TRACK_LEN + 0.05:
		pos -= TRACK_LEN
	if pos < _wrapped_pos - 1.0 and _audio_stalled <= 0.25 and _player.get_playback_position() >= TRACK_LEN:
		_track_offset += TRACK_LEN
		_plays += 1
	_wrapped_pos = pos

	var t := _track_offset + pos
	if _audio_stalled > 0.25:
		t = _clock  # Fallback ohne funktionierende Audio-Uhr
	else:
		_clock = t
	song_time = t

	# Rotation innerhalb eines Sets: nach N Durchläufen zum Ende des Durchlaufs wechseln
	var list: Array = SETS[_set]
	if _pending == "" and list.size() > 1 and _plays >= PLAYS_PER_TRACK - 1:
		_set_index = (_set_index + 1) % list.size()
		_queue(list[_set_index], _track_offset + TRACK_LEN)

	if _pending != "" and t >= _switch_at:
		_switch(t)

	var b := int(floor(song_time / BEAT_LEN))
	beat_phase = fposmod(song_time, BEAT_LEN) / BEAT_LEN
	if b > beat_count:
		beat_count = b
		pulse = 1.0
		beat_hit.emit(b)
	pulse = maxf(0.0, pulse - delta * 5.0)


func _switch(t: float) -> void:
	var into := clampf(t - _switch_at, 0.0, BAR_LEN)
	current_track = _pending
	_pending = ""
	_track_offset = _switch_at
	_switch_at = INF
	_plays = 0
	_player.stream = _streams[current_track]
	_player.play(into)
	_last_pos = into
	_wrapped_pos = into


func time_to_next_beat() -> float:
	return (1.0 - beat_phase) * BEAT_LEN
