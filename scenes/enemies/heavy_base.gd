extends EnemyBase
class_name HeavyBase
## Gemeinsame Basis aller Heavies (Boss jeder 5. Welle): Anflug von oben, Schild solange
## Teile (Geschütze, Hangars, Satelliten) leben, Phase 2 = Kern verwundbar, Phase 3 unter 40 % HP,
## Telegraph-Tint, Muster-Helfer und die große Todessequenz. Unterklassen setzen in _configure()
## Namen/Farben, bauen in _build_parts() ihre Teile unter $Turrets und feuern in _pattern(beat).

const SHIELD_SHADER := preload("res://shaders/shield.gdshader")

var boss_name := "HEAVY"
var part_name := "GESCHÜTZE"
var main_color := Color(1.0, 0.45, 0.1)   ## Phase 1/2, Schild, HUD
var hot_color := Color(1.0, 0.18, 0.25)   ## Phase 3
var accent_color := Color(1.0, 0.8, 0.2)  ## gezielte Schüsse, Todesring
var shield_radius := 1.45
var home_z := -4.5
var break_subtitle := "Ziel: der Kern"

var phase := 0            ## 0 = Anflug
var active := false
var turrets_alive := 0
var turret_count := 0
var max_hp := 1.0
var _t := 0.0
var _angle := 0.0
var _telegraph := 0.0
var _telegraph_color := Color.WHITE
var _burst: Array = []
var _dead_mounts: Array = []
var _spark_t := 0.0
var _shield: MeshInstance3D

@onready var model: Node3D = $Model
@onready var turrets_root: Node3D = $Turrets


func _flash_root() -> Node:
	return model


func _setup() -> void:
	_configure()
	max_hp = hp
	shielded = true
	GameManager.boss = self
	_build_parts()
	turret_count = turrets_alive

	_shield = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = shield_radius
	sm.height = shield_radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	var mat := ShaderMaterial.new()
	mat.shader = SHIELD_SHADER
	mat.set_shader_parameter("col", Vector3(main_color.r, main_color.g, main_color.b))
	mat.set_shader_parameter("energy", 0.9)
	sm.material = mat
	_shield.mesh = sm
	_shield.position.y = 0.4
	add_child(_shield)

	BeatSync.beat_hit.connect(_on_beat)
	# Anflug von oben
	var tw := create_tween()
	tw.tween_property(self, "global_position:z", home_z, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		active = true
		phase = 1
		_on_arrived())
	arena.shake(0.4)
	Sfx.play("explode_big", -6.0, 0.0, 0.45)


# ------------------------------------------------------------------ Hooks
func _configure() -> void:
	pass


func _build_parts() -> void:
	pass


func _on_arrived() -> void:
	pass


func _pattern(_b: int) -> void:
	pass


func _update(_delta: float) -> void:
	pass


## Standard: weites Pendeln oben in der Arena mit leichter Schräglage.
func _move(delta: float) -> void:
	var speed := 1.6 if phase == 3 else 1.0
	var target := Vector3(sin(_t * 0.33 * speed) * 7.5, global_position.y, home_z + sin(_t * 0.6 * speed) * 1.3)
	var prev := global_position
	global_position = global_position.lerp(target, 1.0 - exp(-1.5 * delta))
	var vx := (global_position.x - prev.x) / maxf(delta, 0.0001)
	model.rotation.z = lerpf(model.rotation.z, clampf(-vx * 0.04, -0.2, 0.2), 1.0 - exp(-4.0 * delta))


func _on_part_lost(part: Node3D) -> void:
	_dead_mounts.append(part.position)  # zerstörter Sockel sprüht Funken


func hp_fraction() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


# ------------------------------------------------------------------ Update
func _tick(delta: float) -> void:
	_t += delta
	if active:
		_move(delta)

	_shield.visible = shielded and not dead
	if _shield.visible:
		_shield.scale = Vector3.ONE * (1.0 + 0.08 * BeatSync.pulse)

	if _telegraph > 0.0:
		_telegraph -= delta
		var k := 1.0 - clampf(_telegraph / BeatSync.BEAT_LEN, 0.0, 1.0)
		tint = Color(_telegraph_color.r, _telegraph_color.g, _telegraph_color.b, 0.12 + 0.45 * k)
	elif phase == 3:
		tint = Color(hot_color.r, hot_color.g, hot_color.b, 0.1 + 0.35 * BeatSync.pulse)
	else:
		tint.a = 0.0

	for i in range(_burst.size() - 1, -1, -1):
		_burst[i][0] -= delta
		if _burst[i][0] <= 0.0:
			_burst[i][1].call()
			_burst.remove_at(i)

	_spark_t -= delta
	if _spark_t <= 0.0 and not _dead_mounts.is_empty():
		_spark_t = 0.2
		for m in _dead_mounts:
			arena.fx.spark(global_position + m, main_color, 2)
	_update(delta)


func _on_beat(b: int) -> void:
	if dead or not active or get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		return
	_pattern(b)


# ------------------------------------------------------------------ Muster-Helfer
func _tele(c: Color) -> void:
	_telegraph = BeatSync.BEAT_LEN
	_telegraph_color = c
	Sfx.play("telegraph", -12.0, 0.0, 0.7)


func _fire_fx(c: Color) -> void:
	Sfx.play("shoot", -12.0, 0.05, 0.35)
	arena.fx.ring(global_position, c, 2.5, 1.0, 2.2, 0.2, 0.08)


func _shoot(angle: float, speed: float, c: Color, accel := 0.0, offset := 1.1) -> void:
	var dir := Vector3(sin(angle), 0, cos(angle))
	arena.bullets.spawn_enemy(global_position + dir * offset, dir * speed, c, 0.17, accel)


func _aim_angle(from := Vector3.INF) -> float:
	if from == Vector3.INF:
		from = global_position
	var to: Vector3 = GameManager.player.global_position - from
	return atan2(to.x, to.z)


func _ring(n: int, speed: float, offset: float, c: Color) -> void:
	n = GameManager.dense(n, 4)
	for i in n:
		_shoot(offset + i * TAU / n, speed, c)


func _fan(n: int, speed: float, spread: float, c: Color) -> void:
	var base := _aim_angle()
	n = GameManager.dense(n, 3)
	for i in n:
		_shoot(base + spread * (float(i) / (n - 1) - 0.5), speed, c)


# ------------------------------------------------------------------ Phasen
func on_turret_destroyed(t: Node3D) -> void:
	turrets_alive -= 1
	_on_part_lost(t)
	if turrets_alive <= 0 and not dead:
		_break_shield()


func _break_shield() -> void:
	shielded = false
	phase = 2
	_flash = 0.15
	Sfx.play("emp", -2.0, 0.0, 0.6)
	arena.fx.ring(global_position, main_color, 3.0, 0.5, 5.5, 0.5, 0.05)
	arena.fx.explosion(global_position, main_color, false)
	arena.shake(0.8)
	GameManager.hitstop(0.1, 0.05)
	GameManager.banner.emit("SCHILD DURCHBROCHEN", break_subtitle)


func _enter_phase3() -> void:
	phase = 3
	Sfx.play("overdrive", -2.0, 0.0, 0.6)
	arena.fx.ring(global_position, hot_color, 3.0, 0.5, 6.0, 0.45, 0.05)
	arena.shake(0.6)
	GameManager.banner.emit("KERN INSTABIL", "")


func take_damage(amount: float, feedback := true) -> void:
	if amount > 1000.0:
		amount = 0.5  # Phase-Shield-Kontakt: Dauerschaden statt Sofort-Kill
	super.take_damage(amount, feedback)
	if not dead and phase == 2 and hp < max_hp * 0.4:
		_enter_phase3()


## Eigene Todessequenz: Kettenexplosionen, dann der große Knall. Bleibt bis dahin in der
## Gruppe "enemies" (als dead markiert), damit die Welle erst danach als geschafft gilt.
func die() -> void:
	if dead:
		return
	dead = true
	active = false
	_burst.clear()
	_on_dying()
	tint = Color(1, 1, 1, 0.0)
	GameManager.boss = null
	var n: int = arena.bullets.clear_enemy_bullets(Vector3.ZERO, INF, true)
	GameManager.add_score(n * 10)
	GameManager.hitstop(0.15, 0.05)
	for i in 9:
		get_tree().create_timer(0.14 * i, false).timeout.connect(func():
			var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-1.5, 1.5))
			arena.fx.explosion(global_position + off, main_color if i % 2 else hot_color, i % 3 == 0)
			arena.shake(0.3)
			Sfx.play("explode_small", -4.0, 0.2))
	get_tree().create_timer(1.35, false).timeout.connect(_final_blast)


## Unterklassen räumen hier Laser, Linien usw. auf.
func _on_dying() -> void:
	pass


func _final_blast() -> void:
	for c in [main_color, hot_color, Color(1, 1, 1)]:
		arena.fx.explosion(global_position, c, true)
	arena.fx.ring(global_position, accent_color, 3.0, 0.5, 14.0, 0.8, 0.03)
	arena.shake(1.0)
	GameManager.hitstop(0.12, 0.05)
	Sfx.play("explode_big", 0.0, 0.0, 0.7)
	GameManager.add_score(score_value)
	GameManager.count_kill(true)
	arena.spawn_pickup(global_position + Vector3(-1, 0, 0), "offense", GameManager.OFFENSE_POWERS.pick_random())
	arena.spawn_pickup(global_position + Vector3(1, 0, 0), "defense", GameManager.DEFENSE_POWERS.pick_random())
	remove_from_group("enemies")
	queue_free()
