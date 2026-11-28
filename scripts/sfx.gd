extends Node
## Autoload: einfacher SFX-Pool mit Drosselung für sehr häufige Sounds.

const NAMES := ["shoot", "hit", "explode_small", "explode_big", "player_hit", "pickup", "emp",
	"overdrive", "shield", "ui_hover", "ui_select", "wave_clear", "game_over", "telegraph"]
const MIN_INTERVAL := {"shoot": 0.06, "hit": 0.035, "explode_small": 0.03, "telegraph": 0.1}
const POOL_SIZE := 24

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}
var _beam: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_beam = AudioStreamPlayer.new()
	var beam: AudioStreamWAV = load("res://assets/audio/beam.wav")
	beam.loop_mode = AudioStreamWAV.LOOP_FORWARD
	beam.loop_end = int(beam.get_length() * beam.mix_rate)
	_beam.stream = beam
	_beam.volume_db = -10.0
	_beam.bus = &"SFX"
	add_child(_beam)


func play(sound: String, volume_db := 0.0, pitch_jitter := 0.05, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if MIN_INTERVAL.has(sound) and now - _last_play.get(sound, -1.0) < MIN_INTERVAL[sound]:
		return
	_last_play[sound] = now
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


## Pause: Dauer-Sounds (Laser) anhalten, danach fortsetzen.
func set_paused(on: bool) -> void:
	_beam.stream_paused = on


func set_beam(on: bool) -> void:
	if on and not _beam.playing:
		_beam.play()
	elif not on and _beam.playing:
		_beam.stop()
