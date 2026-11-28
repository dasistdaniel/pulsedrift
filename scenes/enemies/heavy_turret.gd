extends EnemyBase
## Zerstörbarer Geschützturm des Heavy. Dreht sich zum Spieler und feuert gezielte 3er-Salven
## auf jeden 4. Beat (versetzt pro Turm), mit Telegraph einen Beat vorher.

const COLOR := Color(1.0, 0.75, 0.15)

var index := 0
var boss: Node3D
var _yaw := 0.0
var _telegraph := 0.0
var _burst: Array = []

@onready var model: Node3D = $Model


func _setup() -> void:
	boss = get_parent().get_parent()
	_yaw = PI  # Rohre zeigen anfangs nach unten (+Z)
	BeatSync.beat_hit.connect(_on_beat)


func _tick(delta: float) -> void:
	var d: Vector3 = GameManager.player.global_position - global_position
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), 1.0 - exp(-4.0 * delta))
	model.rotation.y = _yaw
	if _telegraph > 0.0:
		_telegraph -= delta
		var k := 1.0 - clampf(_telegraph / BeatSync.BEAT_LEN, 0.0, 1.0)
		tint = Color(COLOR.r, COLOR.g, COLOR.b, 0.2 + 0.6 * k)
	else:
		tint.a = 0.0
	for i in range(_burst.size() - 1, -1, -1):
		_burst[i] -= delta
		if _burst[i] <= 0.0:
			_shoot()
			_burst.remove_at(i)


func _on_beat(b: int) -> void:
	if dead or get_tree().paused or GameManager.state != GameManager.State.PLAYING or not boss.active:
		return
	var ph := (b + index) % 4
	if ph == 3:
		_telegraph = BeatSync.BEAT_LEN
	elif ph == 0:
		for k in GameManager.dense(3, 2):
			_burst.append(k * BeatSync.BEAT_LEN / 6.0)


func _shoot() -> void:
	var dir := Vector3(-sin(_yaw), 0, -cos(_yaw))
	arena.bullets.spawn_enemy(global_position + dir * 0.9, dir * 4.6, COLOR, 0.17)
	Sfx.play("shoot", -16.0, 0.05, 0.6)


func die() -> void:
	if dead:
		return
	super.die()
	boss.on_turret_destroyed(self)
