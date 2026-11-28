extends Node3D
## Telegraph für Gegner-Spawns: blinkender, sich zusammenziehender Ring, danach Spawn.

var _arena: Node3D
var _type := ""
var _enemy_pos := Vector3.ZERO
var _time := 1.0
var _total := 1.0
var _size := 1.0
var _ring: MeshInstance3D


func setup(arena: Node3D, type: String, enemy_pos: Vector3, color: Color, duration: float, size: float) -> void:
	_arena = arena
	_type = type
	_enemy_pos = enemy_pos
	_time = duration
	_total = duration
	_size = size
	_ring = arena.fx.make_ring(color, 2.5, 0.1, 0.6)
	add_child(_ring)
	_ring.position.y = 0.05


func _process(delta: float) -> void:
	_time -= delta
	var k := 1.0 - _time / _total
	_ring.scale = Vector3.ONE * _size * lerpf(1.8, 0.8, k)
	_ring.set_instance_shader_parameter("alpha", 0.35 + 0.65 * float(int(k * 10.0 + k * k * 12.0) % 2))
	if _time <= 0.0:
		_arena.spawn_enemy_now(_type, _enemy_pos)
		queue_free()
