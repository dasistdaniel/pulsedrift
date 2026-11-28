extends Node3D
class_name EnemyBase
## Basis-Logik aller Gegner: HP, Hit-Flash, Telegraph-Tint, Tod-Explosion, Drops, Hitstop.

@export var base_hp := 3.0
@export var radius := 0.4
@export var score_value := 50
@export var big := false
@export var kill_on_contact := true
@export var fx_color := Color(1.0, 0.3, 0.2)

var hp := 1.0
var dead := false
var tint := Color(0, 0, 0, 0)   ## additiver Overlay-Tint (z. B. Telegraph), Alpha = Stärke
var shielded := false            ## nimmt keinen Schaden; Auto-Aim bevorzugt andere Ziele

var _flash := 0.0
var _meshes: Array[MeshInstance3D] = []
var _overlay: StandardMaterial3D
var _overlay_on := false
var arena: Node3D


func _ready() -> void:
	add_to_group("enemies")
	arena = GameManager.arena
	hp = base_hp * GameManager.enemy_hp_mult()
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_collect(_flash_root())
	_setup()


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			_meshes.append(c)
		_collect(c)


func _flash_root() -> Node:
	return self


func _setup() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if dead:
		return
	_tick(delta)
	_flash = maxf(0.0, _flash - delta)
	var c := Color(0, 0, 0, 0)
	if _flash > 0.0:
		c = Color(1, 1, 1, 0.3 if big else 0.95)  # Bosse nicht komplett weiß blitzen
	elif tint.a > 0.01:
		c = tint
	var on := c.a > 0.0
	if on:
		_overlay.albedo_color = c
	if on != _overlay_on:
		_overlay_on = on
		for m in _meshes:
			m.material_overlay = _overlay if on else null


func take_damage(amount: float, feedback := true) -> void:
	if dead:
		return
	if shielded:
		if feedback:
			Sfx.play("hit", -18.0, 0.05, 2.2)
		return
	hp -= amount
	if feedback:
		_flash = 0.05
		Sfx.play("hit", -16.0, 0.15)
	else:
		_flash = maxf(_flash, 0.02)
	if hp <= 0.0:
		die()


func die() -> void:
	if dead:
		return
	dead = true
	GameManager.log_event("tod " + name + (" (groß)" if big else ""))
	remove_from_group("enemies")
	arena.fx.explosion(global_position, fx_color, big)
	GameManager.add_score(score_value)
	GameManager.count_kill()
	GameManager.roll_drop(global_position)
	if big:
		Sfx.play("explode_big", -2.0, 0.1)
		arena.shake(0.65)
		GameManager.hitstop(0.03, 0.05)
	else:
		Sfx.play("explode_small", -8.0, 0.15)
		arena.shake(0.12)
	queue_free()
