extends EnemyBase
## Satellit des Prisma. Kreist (über den rotierenden Turrets-Knoten) um den Kern, dreht sich
## selbst und feuert alle 4 Beats (versetzt) eine gezielte 3er-Salve – mit Telegraph vorher.

const COLOR := Color(0.55, 0.38, 1.0)

var index := 0
var boss: Node3D
var _telegraph := 0.0
var _burst: Array = []

@onready var model: Node3D = $Model


func _setup() -> void:
	boss = get_parent().get_parent()
	BeatSync.beat_hit.connect(_on_beat)


func _tick(delta: float) -> void:
	model.rotation.y += delta * 1.5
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
	var d: Vector3 = GameManager.player.global_position - global_position
	d.y = 0.0
	var dir := d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)
	arena.bullets.spawn_enemy(global_position + dir * 0.7, dir * 4.4, COLOR, 0.16)
	Sfx.play("shoot", -16.0, 0.05, 0.9)


func die() -> void:
	if dead:
		return
	super.die()
	boss.on_turret_destroyed(self)
