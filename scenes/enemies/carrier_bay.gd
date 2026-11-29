extends EnemyBase
## Hangar der Brutmutter. Glüht zwei Beats vor (Telegraph), dann starten 3 Mini-Swarmer aus dem
## Tor; dazwischen ein kurzer gezielter Fächer. Zerstörbar – beide weg = Schild der Brutmutter fällt.

const COLOR := Color(1.0, 0.3, 0.6)
const MAX_SWARM := 14   ## nicht mehr Gegner gleichzeitig, sonst wird's unfair

var index := 0
var boss: Node3D
var _telegraph := 0.0

@onready var model: Node3D = $Model


func _setup() -> void:
	boss = get_parent().get_parent()
	BeatSync.beat_hit.connect(_on_beat)


func _tick(delta: float) -> void:
	if _telegraph > 0.0:
		_telegraph -= delta
		var k := 1.0 - clampf(_telegraph / (BeatSync.BEAT_LEN * 2.0), 0.0, 1.0)
		tint = Color(COLOR.r, COLOR.g, COLOR.b, 0.15 + 0.6 * k)
	else:
		tint.a = 0.0


func _on_beat(b: int) -> void:
	if dead or get_tree().paused or GameManager.state != GameManager.State.PLAYING or not boss.active:
		return
	var ph := (b + index * 4) % 8
	if ph == 6:
		_telegraph = BeatSync.BEAT_LEN * 2.0
		Sfx.play("telegraph", -12.0, 0.0, 1.1)
	elif ph == 0:
		_launch()
	elif ph == 4:
		_fan()


func _launch() -> void:
	if arena.get_enemies().size() >= MAX_SWARM:
		return
	var gate := global_position + Vector3(0, 0, 1.0)
	for k in GameManager.dense(3, 2):
		var heading := Vector3(0, 0, 1).rotated(Vector3.UP, (k - 1) * 0.45 + randf_range(-0.1, 0.1))
		arena.spawn_mini(gate + heading * 0.3, heading)
	arena.fx.ring(gate, COLOR, 2.5, 0.5, 2.0, 0.25, 0.08)
	Sfx.play("shoot", -10.0, 0.05, 0.5)


func _fan() -> void:
	var to: Vector3 = GameManager.player.global_position - global_position
	var base := atan2(to.x, to.z)
	var n := GameManager.dense(3, 2)
	for i in n:
		var a := base + 0.25 * (float(i) / maxf(n - 1, 1) - 0.5)
		var dir := Vector3(sin(a), 0, cos(a))
		arena.bullets.spawn_enemy(global_position + dir * 0.9, dir * 4.2, COLOR, 0.15)
	Sfx.play("shoot", -16.0, 0.05, 0.8)


func die() -> void:
	if dead:
		return
	super.die()
	boss.on_turret_destroyed(self)
