extends Node3D
## Rotierende Powerup-Kapsel. Wird im Magnet-Radius zum Spieler gezogen.

const LIFETIME := 12.0
const COLLECT_RADIUS := 0.75
const MODELS := {
	"offense": preload("res://assets/models/capsule_offense.glb"),
	"defense": preload("res://assets/models/capsule_defense.glb"),
}

var kind := "offense"
var power := "hyper_beam"
var _age := 0.0
var _speed := 0.0
var _forced := false
var _model: Node3D
var _ring: MeshInstance3D


func _ready() -> void:
	_model = MODELS[kind].instantiate()
	add_child(_model)
	_model.scale = Vector3.ONE * 1.6
	var c: Color = GameManager.POWER_COLORS[power]
	_ring = GameManager.arena.fx.make_ring(c, 2.0, 0.12, 0.5)
	add_child(_ring)
	_ring.position.y = 0.02
	_ring.scale = Vector3.ONE * 0.55


func force_magnet() -> void:
	_forced = true


func _process(delta: float) -> void:
	_age += delta
	_model.rotation.y += delta * 2.5
	_model.rotation.x = sin(_age * 2.0) * 0.4
	_model.position.y = 0.3 + sin(_age * 4.0) * 0.08
	_ring.scale = Vector3.ONE * (0.55 + BeatSync.pulse * 0.15)

	var player: Node3D = GameManager.player
	if player.alive:
		var to := player.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < COLLECT_RADIUS:
			GameManager.collect(kind, power)
			GameManager.arena.fx.ring(global_position, GameManager.POWER_COLORS[power], 3.0, 0.3, 1.8, 0.25, 0.1)
			queue_free()
			return
		if _forced or d < GameManager.stat("magnet"):
			_speed = minf(_speed + delta * 40.0, 22.0)
			global_position += to / d * minf(_speed * delta, d)
		else:
			_speed = 0.0

	if _age > LIFETIME - 3.0:
		visible = fmod(_age, 0.2) < 0.13
	if _age > LIFETIME and not _forced:
		queue_free()
