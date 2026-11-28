extends EnemyBase
## Sniper: sitzt nahe am Rand. Verfolgt den Spieler träge mit einem dünnen Laser (4 Beats),
## rastet einen Beat vor dem Schuss ein (Laser wird dick und blinkt) und feuert dann eine
## schnelle 5er-Salve entlang der eingerasteten Linie.

const COLOR := Color(0.3, 1.0, 0.45)
const TRACK_RATE := 1.6     # rad/s – langsamer als ein ausweichender Spieler
const BULLET_SPEED := 10.0

var _home := Vector3.ZERO
var _t := 0.0
var _offset := 0
var _dir := Vector3.FORWARD
var _aiming := false
var _locked := false
var _burst: Array = []
var _line: MeshInstance3D

@onready var model: Node3D = $Model


func _setup() -> void:
	_home = global_position
	_t = randf() * TAU
	_offset = randi() % 8
	_dir = (GameManager.player.global_position - global_position)
	_dir.y = 0.0
	_dir = _dir.normalized()
	_line = arena.fx.make_line(COLOR, 2.0)
	_line.visible = false
	BeatSync.beat_hit.connect(_on_beat)
	model.scale = Vector3.ONE * 0.2
	create_tween().tween_property(model, "scale", Vector3.ONE * 1.2, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _exit_tree() -> void:
	if is_instance_valid(_line):
		_line.queue_free()


func _tick(delta: float) -> void:
	_t += delta
	global_position = _home + Vector3(sin(_t * 0.4) * 1.2, 0, cos(_t * 0.31) * 0.8)
	if not _locked:
		var want: Vector3 = GameManager.player.global_position - global_position
		want.y = 0.0
		if want.length() > 0.1:
			var ang := _dir.signed_angle_to(want.normalized(), Vector3.UP)
			_dir = _dir.rotated(Vector3.UP, clampf(ang, -TRACK_RATE * delta, TRACK_RATE * delta)).normalized()
	rotation.y = atan2(-_dir.x, -_dir.z)

	if _aiming:
		var muzzle := global_position + _dir * 1.2
		arena.fx.set_line(_line, muzzle, Fx.ray_to_wall(muzzle, _dir), 0.2 if _locked else 0.07)
		var a := (0.55 + 0.45 * float(int(_t * 16.0) % 2)) if _locked else 0.3
		_line.set_instance_shader_parameter("alpha", a)
		tint = Color(COLOR.r, COLOR.g, COLOR.b, 0.45 if _locked else 0.0)
	for i in range(_burst.size() - 1, -1, -1):
		_burst[i] -= delta
		if _burst[i] <= 0.0:
			_shoot()
			_burst.remove_at(i)
	if _burst.is_empty() and not _aiming:
		tint.a = 0.0


func _on_beat(b: int) -> void:
	if dead or get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		return
	var ph := (b + _offset) % 8
	if ph == 4:
		_aiming = true
		_locked = false
		_line.visible = true
	elif ph == 7 and _aiming:
		_locked = true
		Sfx.play("telegraph", -10.0, 0.0, 1.6)
	elif ph == 0 and _locked:
		for k in GameManager.dense(5, 3):
			_burst.append(k * BeatSync.BEAT_LEN / 10.0)
		_aiming = false
		_line.visible = false


func _shoot() -> void:
	arena.bullets.spawn_enemy(global_position + _dir * 1.2, _dir * BULLET_SPEED, COLOR, 0.15)
	Sfx.play("shoot", -14.0, 0.05, 1.4)
	if _burst.size() <= 1:
		_locked = false
