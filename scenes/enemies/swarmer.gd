extends EnemyBase
## Swarmer: kleine, schnelle Kamikaze-Drohne mit begrenztem Wendekreis – testet die Ausweich-Agilität.

var mini := false                  ## Splitter-Fragment: kleiner, schneller, 1 HP
var start_heading := Vector3.ZERO
var speed := 5.0
var turn_rate := 2.6
var heading := Vector3.FORWARD
var _bank := 0.0
var _wobble := 0.0

@onready var model: Node3D = $Model


func _setup() -> void:
	speed = minf(5.0 + GameManager.wave * 0.18, 8.5) * randf_range(0.9, 1.1)
	turn_rate = randf_range(2.2, 3.0)
	_wobble = randf() * TAU
	heading = (GameManager.player.global_position - global_position).normalized()
	heading.y = 0.0
	if mini:
		hp = 1.0
		radius = 0.3
		score_value = 20
		speed *= 1.3
		turn_rate *= 1.3
		model.scale *= 0.7
		if start_heading != Vector3.ZERO:
			heading = start_heading


func _tick(delta: float) -> void:
	_wobble += delta * 5.0
	var to: Vector3 = GameManager.player.global_position - global_position
	to.y = 0.0
	if GameManager.player.alive and to.length() > 0.01:
		var ang := heading.signed_angle_to(to.normalized(), Vector3.UP)
		ang += sin(_wobble) * 0.25
		var step := clampf(ang, -turn_rate * delta, turn_rate * delta)
		heading = heading.rotated(Vector3.UP, step).normalized()
		_bank = lerpf(_bank, -step / maxf(delta, 0.001) * 0.35, 1.0 - exp(-8.0 * delta))
	global_position += heading * speed * delta
	rotation.y = atan2(-heading.x, -heading.z)
	model.rotation.z = clampf(_bank, -0.8, 0.8)
	# Weit außerhalb verloren? Wieder auf die Arena ausrichten.
	if absf(global_position.x) > 22.0 or absf(global_position.z) > 15.0:
		heading = (-global_position).normalized()
