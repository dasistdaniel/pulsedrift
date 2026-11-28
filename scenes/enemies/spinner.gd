extends EnemyBase
## Spinner: langsamer Muster-Generator. Feuert auf den Beat (jeden 2./4.), mit Telegraph einen Beat vorher.

const PATTERNS := {
	# Name: [Feuer alle n Beats, Farbe]
	"ring": [2, Color(1.0, 0.2, 0.75)],
	"fan": [2, Color(1.0, 0.55, 0.12)],
	"spiral": [2, Color(1.0, 0.3, 0.3)],
	"flower": [4, Color(0.75, 0.35, 1.0)],
}

var pattern := "ring"
var every := 2
var color := Color.WHITE
var _target := Vector3.ZERO
var _move_speed := 1.3
var _spin := 0.6
var _angle := 0.0
var _beats_alive := 0
var _telegraph := 0.0
var _burst: Array = []     # [[restzeit, callable]]
var _ring: MeshInstance3D

@onready var model: Node3D = $Model


func _setup() -> void:
	pattern = GameManager.available_patterns().pick_random()
	every = PATTERNS[pattern][0]
	color = PATTERNS[pattern][1]
	_spin = randf_range(0.4, 0.8) * (1 if randf() < 0.5 else -1)
	_angle = randf() * TAU
	_pick_target()
	_ring = arena.fx.make_ring(color, 2.5, 0.06)
	add_child(_ring)
	_ring.position.y = 0.05
	_ring.visible = false
	BeatSync.beat_hit.connect(_on_beat)
	# Kurzer Spawn-Pop
	model.scale = Vector3.ONE * 0.2
	create_tween().tween_property(model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pick_target() -> void:
	_target = Vector3(randf_range(-12.0, 12.0), 0, randf_range(-6.0, 6.0))


func _tick(delta: float) -> void:
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 0.3:
		_pick_target()
	else:
		global_position += to.normalized() * minf(_move_speed * delta, to.length())
	model.rotation.y += _spin * delta

	# Telegraph: Ring zieht sich zusammen, Gegner leuchtet auf
	if _telegraph > 0.0:
		_telegraph -= delta
		var k := 1.0 - clampf(_telegraph / BeatSync.BEAT_LEN, 0.0, 1.0)
		_ring.visible = true
		_ring.scale = Vector3.ONE * lerpf(3.0, 1.1, k)
		_ring.set_instance_shader_parameter("alpha", 0.3 + 0.7 * k)
		tint = Color(color.r, color.g, color.b, 0.15 + 0.5 * k)
	else:
		_ring.visible = false
		tint.a = 0.0

	for i in range(_burst.size() - 1, -1, -1):
		_burst[i][0] -= delta
		if _burst[i][0] <= 0.0:
			_burst[i][1].call()
			_burst.remove_at(i)


func _on_beat(_b: int) -> void:
	if dead or get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		return
	_beats_alive += 1
	if _beats_alive < 3:
		return
	var phase := BeatSync.beat_count % every
	if phase == every - 1:
		_telegraph = BeatSync.BEAT_LEN
		Sfx.play("telegraph", -14.0, 0.05)
	elif phase == 0:
		_fire()


func _fire() -> void:
	var w := GameManager.wave
	match pattern:
		"ring":
			var n := mini(10 + w, 22)
			_ring_shot(n, 3.0 + 0.06 * w, _angle)
			_angle += PI / n
		"fan":
			var to: Vector3 = GameManager.player.global_position - global_position
			var base := atan2(to.x, to.z)
			var n := 5 + mini(w / 3, 4)
			var spread := deg_to_rad(56.0)
			n = GameManager.dense(n, 3)
			var rows := 1 if GameManager.difficulty == GameManager.Difficulty.EASY else 2
			for row in rows:
				for i in n:
					var a := base + spread * (float(i) / (n - 1) - 0.5)
					_shoot(a, 4.3 - row * 0.9)
		"spiral":
			var arms := GameManager.dense(3 if w < 6 else 4, 2)
			var steps := 6
			for s in steps:
				var t := s * BeatSync.BEAT_LEN / steps
				_burst.append([t, func():
					for k in arms:
						_shoot(_angle + k * TAU / arms, 3.4)
					_angle += 0.21])
		"flower":
			var n := mini(14 + w / 2, 24)
			_ring_shot(n, 2.4, _angle, 0.0)
			_ring_shot(n, 3.6, _angle + PI / n, -0.6)
			_angle += 0.3
	Sfx.play("shoot", -14.0, 0.05, 0.45)
	arena.fx.ring(global_position, color, 2.5, 0.8, 1.6, 0.18, 0.12)


func _ring_shot(n: int, speed: float, offset: float, accel := 0.0) -> void:
	n = GameManager.dense(n, 4)
	for i in n:
		_shoot(offset + i * TAU / n, speed, accel)


func _shoot(angle: float, speed: float, accel := 0.0) -> void:
	var dir := Vector3(sin(angle), 0, cos(angle))
	arena.bullets.spawn_enemy(global_position + dir * 1.0, dir * speed, color, 0.16, accel)
