extends EnemyBase
## Splitter: träge, zäh, rotiert. Zerfällt beim Tod in drei Mini-Swarmer, die auseinanderstieben.

var _heading := Vector3.FORWARD
var _wobble := 0.0

@onready var model: Node3D = $Model


func _setup() -> void:
	_heading = (GameManager.player.global_position - global_position)
	_heading.y = 0.0
	_heading = _heading.normalized()
	_wobble = randf() * TAU


func _tick(delta: float) -> void:
	_wobble += delta * 3.0
	var to: Vector3 = GameManager.player.global_position - global_position
	to.y = 0.0
	if to.length() > 0.1:
		var ang := _heading.signed_angle_to(to.normalized(), Vector3.UP) + sin(_wobble) * 0.4
		_heading = _heading.rotated(Vector3.UP, clampf(ang, -1.2 * delta, 1.2 * delta)).normalized()
	global_position += _heading * 2.3 * delta
	model.rotation.y += delta * 1.8
	model.scale = Vector3.ONE * (1.25 + 0.08 * BeatSync.pulse)


func die() -> void:
	if dead:
		return
	var pos := global_position
	var base := randf() * TAU
	super.die()
	for k in 3:
		var a := base + k * TAU / 3.0
		arena.spawn_mini(pos + Vector3(sin(a), 0, cos(a)) * 0.5, Vector3(sin(a), 0, cos(a)))
