extends Node3D
## Echo-Drohne (legendär): umkreist das Spielerschiff und feuert mit halber Feuerrate
## auf den nächsten Gegner.

const SHIP_MODEL := preload("res://assets/models/player_ship.glb")
const ORBIT_RADIUS := 1.5
const ORBIT_SPEED := 2.2
const BULLET_SPEED := 24.0

var ship: Node3D
var arena: Node3D
var _angle := 0.0
var _yaw := 0.0
var _cd := 0.0
var _pivot: Node3D


func _ready() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	var m: Node3D = SHIP_MODEL.instantiate()
	m.scale = Vector3.ONE * 0.45
	_pivot.add_child(m)
	var trail: GPUParticles3D = arena.fx.make_trail(Color(1.0, 0.8, 0.2))
	trail.amount = 16
	_pivot.add_child(trail)
	trail.position = Vector3(0, 0.1, 0.3)
	global_position = ship.global_position
	arena.fx.ring(global_position, Color(1.0, 0.8, 0.2), 3.0, 0.2, 1.6, 0.3, 0.1)


func _process(delta: float) -> void:
	visible = ship.alive
	if not ship.alive:
		return
	_angle += ORBIT_SPEED * delta
	var target: Vector3 = ship.global_position + Vector3(cos(_angle), 0, sin(_angle)) * ORBIT_RADIUS
	global_position = global_position.lerp(target, 1.0 - exp(-12.0 * delta))

	var enemy: Node3D = arena.nearest_enemy(global_position)
	var target_yaw := _angle + PI  # ohne Ziel tangential zur Umlaufbahn
	if enemy:
		var d := enemy.global_position - global_position
		target_yaw = atan2(-d.x, -d.z)
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-12.0 * delta))
	_pivot.rotation.y = _yaw

	_cd -= delta
	if enemy and _cd <= 0.0 and GameManager.state == GameManager.State.PLAYING:
		_cd = 1.0 / (GameManager.stat("fire_rate") * 0.5)
		var dir := Vector3(-sin(_yaw), 0, -cos(_yaw))
		arena.bullets.spawn_player(global_position + dir * 0.4, dir * BULLET_SPEED,
			GameManager.stat("damage") * 0.75, 0, 0)
	elif not enemy:
		_cd = maxf(_cd, 0.0)
