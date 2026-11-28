extends EnemyBase
## Dasher: fliegt ein, peilt den Spieler an, zeigt 2 Beats lang eine gestrichelte Ziellinie und
## sticht dann auf dem Beat geradlinig bis zur Wand. Die Richtung ist ab Telegraph-Beginn fix (fair).

enum Mode { ENTER, AIM, TELEGRAPH, DASH, REST }

const COLOR := Color(1.0, 0.82, 0.15)
const DASH_SPEED := 20.0
const WALL := Vector2(15.6, 8.6)

var mode := Mode.ENTER
var _dir := Vector3.FORWARD
var _entry := Vector3.ZERO
var _tele_beats := 0
var _rest := 0.0
var _trail_t := 0.0
var _line: MeshInstance3D

@onready var model: Node3D = $Model


func _setup() -> void:
	_entry = Vector3(clampf(global_position.x, -12.5, 12.5), 0, clampf(global_position.z, -6.0, 6.0))
	_line = arena.fx.make_line(COLOR, 2.2, true)
	_line.visible = false
	BeatSync.beat_hit.connect(_on_beat)


func _exit_tree() -> void:
	if is_instance_valid(_line):
		_line.queue_free()


func _face(d: Vector3, delta: float, rate: float) -> void:
	if d.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-rate * delta))


func _tick(delta: float) -> void:
	var to_player: Vector3 = GameManager.player.global_position - global_position
	to_player.y = 0.0
	match mode:
		Mode.ENTER:
			var to := _entry - global_position
			global_position += to.normalized() * minf(6.0 * delta, to.length())
			_face(to, delta, 8.0)
			if to.length() < 0.2:
				mode = Mode.AIM
		Mode.AIM, Mode.REST:
			_face(to_player, delta, 6.0)
			if mode == Mode.REST:
				_rest -= delta
				if _rest <= 0.0:
					mode = Mode.AIM
		Mode.TELEGRAPH:
			_face(_dir, delta, 20.0)
			arena.fx.set_line(_line, global_position, Fx.ray_to_wall(global_position, _dir), 0.22)
			var k := 1.0 - _tele_beats / 2.0 + BeatSync.beat_phase / 2.0
			_line.set_instance_shader_parameter("alpha", 0.35 + 0.65 * k)
			tint = Color(COLOR.r, COLOR.g, COLOR.b, 0.15 + 0.5 * k)
			model.position = Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04)) * k  # zittert vor dem Stoß
		Mode.DASH:
			global_position += _dir * DASH_SPEED * delta
			_trail_t -= delta
			if _trail_t <= 0.0:
				_trail_t = 0.03
				arena.fx.spark(global_position - _dir * 0.4, COLOR, 2)
			if absf(global_position.x) > WALL.x or absf(global_position.z) > WALL.y:
				global_position.x = clampf(global_position.x, -WALL.x, WALL.x)
				global_position.z = clampf(global_position.z, -WALL.y, WALL.y)
				arena.fx.ring(global_position, COLOR, 2.0, 0.3, 1.4, 0.2, 0.1)
				arena.shake(0.08)
				mode = Mode.REST
				_rest = randf_range(0.8, 1.5)


func _on_beat(b: int) -> void:
	if dead or get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		return
	match mode:
		Mode.AIM:
			if b % 2 == 0:
				_dir = GameManager.player.global_position - global_position
				_dir.y = 0.0
				_dir = _dir.normalized()
				mode = Mode.TELEGRAPH
				_tele_beats = 2
				_line.visible = true
				Sfx.play("telegraph", -12.0, 0.05, 1.3)
		Mode.TELEGRAPH:
			_tele_beats -= 1
			if _tele_beats <= 0:
				mode = Mode.DASH
				_line.visible = false
				tint.a = 0.0
				model.position = Vector3.ZERO
				Sfx.play("overdrive", -16.0, 0.05, 1.6)
