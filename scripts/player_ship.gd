extends Node3D
## Spielerschiff: folgt der Maus (gedämpft), neigt sich in Kurven, zielt und feuert automatisch,
## zündet die Powerups aus den LMB/RMB-Slots. Treffer nur über die winzige Core-Hitbox.

const BULLET_SPEED := 26.0
const SPREAD_DEG := 7.0
const BEAM_DPS := 32.0
const BEAM_HALF_WIDTH := 0.35
const OVERDRIVE_TIME := 5.0
const BEAM_TIME := 2.5
const PHASE_TIME := 3.0
const PHASE_RADIUS := 1.0
const CYAN := Color(0.2, 0.9, 1.0)
const GLOW_SHADER := preload("res://shaders/glow.gdshader")
const SHIELD_SHADER := preload("res://shaders/shield.gdshader")
const ECHO_DRONE := preload("res://scripts/echo_drone.gd")
const GOLD := Color(1.0, 0.8, 0.2)

@onready var pivot: Node3D = $Pivot
@onready var model: Node3D = $Pivot/Model
@onready var fx: Node3D = get_node("../FX")
@onready var arena: Node3D = get_parent()

var alive := true
var invuln := 0.0
var beam_time := 0.0
var overdrive_time := 0.0
var phase_time := 0.0
var _beam_total := 1.0
var _overdrive_total := 1.0
var vel := Vector3.ZERO

var _yaw := 0.0
var _roll := 0.0
var _smooth_vel := Vector3.ZERO   ## geglättete Geschwindigkeit für die Flugrichtung ohne Ziel
var _fire_cd := 0.0
var _hit_pending := false
var _t := 0.0
var _core: MeshInstance3D
var _beam: Node3D
var _beam_outer: MeshInstance3D
var _beam_inner: MeshInstance3D
var _shield: MeshInstance3D
var _shield_mat: ShaderMaterial
var _trail: GPUParticles3D
var _drone: Node3D


func _ready() -> void:
	var glow := ShaderMaterial.new()
	glow.shader = GLOW_SHADER

	# Leuchtender Pixel-Kern = sichtbare Hitbox
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = glow
	_core.mesh = sm
	_core.position.y = 0.45
	_core.set_instance_shader_parameter("glow_color", Color(1, 1, 1, 5))
	add_child(_core)

	# Hyper-Beam
	_beam = Node3D.new()
	pivot.add_child(_beam)
	_beam_outer = _make_box(Vector3(0.7, 0.1, 40), Color(1.0, 0.45, 0.1, 3.0), glow)
	_beam_inner = _make_box(Vector3(0.24, 0.12, 40), Color(1, 0.95, 0.85, 4.0), glow)
	_beam_outer.position = Vector3(0, 0.25, -20.6)
	_beam_inner.position = Vector3(0, 0.3, -20.6)
	_beam.add_child(_beam_outer)
	_beam.add_child(_beam_inner)
	_beam.visible = false

	# Phase-Shield-Blase
	_shield = MeshInstance3D.new()
	var shm := SphereMesh.new()
	shm.radius = PHASE_RADIUS
	shm.height = PHASE_RADIUS * 2.0
	shm.radial_segments = 16
	shm.rings = 8
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = SHIELD_SHADER
	shm.material = _shield_mat
	_shield.mesh = shm
	_shield.visible = false
	add_child(_shield)

	_trail = fx.make_trail(CYAN)
	pivot.add_child(_trail)
	_trail.position = Vector3(0, 0.1, 0.62)
	BeatSync.beat_hit.connect(_on_beat)
	reset()


func _make_box(size: Vector3, color: Color, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("glow_color", color)
	return mi


func reset() -> void:
	alive = true
	visible = true
	pivot.visible = true
	global_position = Vector3(0, 0, 3)
	vel = Vector3.ZERO
	_smooth_vel = Vector3.ZERO
	invuln = 0.0
	beam_time = 0.0
	overdrive_time = 0.0
	phase_time = 0.0
	_hit_pending = false
	_beam.visible = false
	_shield.visible = false
	Sfx.set_beam(false)
	if is_instance_valid(_drone):
		_drone.queue_free()
	_drone = null


func can_be_hit() -> bool:
	return alive and not _hit_pending and invuln <= 0.0 and phase_time <= 0.0 and GameManager.state == GameManager.State.PLAYING


func on_bullet_hit() -> void:
	if not can_be_hit():
		return
	_hit_pending = true
	call_deferred("_apply_hit")


func _apply_hit() -> void:
	_hit_pending = false
	GameManager.damage_player()


func on_damaged() -> void:
	invuln = 1.6
	fx.explosion(global_position, CYAN, false)


## Beendet alle laufenden Powerups sofort (Wellenende). Volle Slots bleiben erhalten.
func end_active_powers() -> void:
	beam_time = 0.0
	overdrive_time = 0.0
	phase_time = 0.0
	_beam.visible = false
	_shield.visible = false
	Sfx.set_beam(false)


## Phönix-Kern: Wiederbelebung nach tödlichem Treffer.
func revive() -> void:
	invuln = 3.0
	_fire_emp()
	fx.explosion(global_position, GOLD, true)
	fx.ring(global_position, GOLD, 3.0, 0.3, 5.0, 0.5, 0.05)
	arena.shake(0.8)
	GameManager.hitstop(0.15, 0.05)


## Echo-Drohne anlegen (legendäre Karte).
func ensure_drone() -> void:
	if is_instance_valid(_drone):
		return
	_drone = Node3D.new()
	_drone.set_script(ECHO_DRONE)
	_drone.ship = self
	_drone.arena = arena
	arena.add_child(_drone)


## Beat Drop: auf jeden 4. Beat ein Projektil-Ring.
func _on_beat(b: int) -> void:
	if not alive or get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		return
	if GameManager.stat("beat_drop") <= 0 or b % 4 != 0 or arena.get_enemies().is_empty():
		return
	var n := 16
	for i in n:
		var a := i * TAU / n + b * 0.1
		var dir := Vector3(-sin(a), 0, -cos(a))
		arena.bullets.spawn_player(global_position + dir * 0.6, dir * BULLET_SPEED * 0.75,
			GameManager.stat("damage"), GameManager.stat("pierce") + 1, GameManager.stat("ricochet"))
	fx.ring(global_position, CYAN, 3.0, 0.3, 2.4, 0.25, 0.08)
	Sfx.play("shoot", -10.0, 0.0, 0.7)


func explode() -> void:
	alive = false
	visible = false
	beam_time = 0.0
	Sfx.set_beam(false)
	fx.explosion(global_position, CYAN, true)
	fx.explosion(global_position, Color(1, 1, 1), true)
	arena.shake(1.0)
	Sfx.play("explode_big", 0.0, 0.0, 0.8)


# ------------------------------------------------------------------ Update
func _process(delta: float) -> void:
	if not alive:
		return
	visible = GameManager.state != GameManager.State.TITLE  # im Hauptmenü fliegt die Patrouille
	_t += delta
	_move(delta)
	var enemy: Node3D = arena.nearest_enemy(global_position)
	_aim(delta, enemy)
	_fire_logic(delta, enemy)
	_powers(delta)
	_contacts()
	if invuln > 0.0:
		invuln -= delta
		pivot.visible = invuln <= 0.0 or fmod(invuln, 0.14) > 0.06
	_core.scale = Vector3.ONE * (GameManager.stat("hitbox") / 0.15) * (1.0 + 0.3 * BeatSync.pulse)


func _move(delta: float) -> void:
	var target := GameManager.mouse_world
	target.x = clampf(target.x, -arena.PLAY_AREA.x, arena.PLAY_AREA.x)
	target.z = clampf(target.z, -arena.PLAY_AREA.y, arena.PLAY_AREA.y)
	target.y = 0.0
	var agility: float = GameManager.stat("agility")
	var new_pos := global_position.lerp(target, 1.0 - exp(-agility * delta))
	vel = (new_pos - global_position) / maxf(delta, 0.0001)
	global_position = new_pos


func _aim(delta: float, enemy: Node3D) -> void:
	# Mit Ziel: schnell auf den nächsten Gegner drehen (Auto-Aim).
	# Ohne Ziel (Menü, Wellenstart): in Flugrichtung drehen – aber nur nach der geglätteten
	# Geschwindigkeit und erst ab einer Mindestgeschwindigkeit, damit kleine Mauszuckungen das
	# Schiff nicht herumwerfen. Steht die Maus, bleibt die letzte Richtung erhalten.
	_smooth_vel = _smooth_vel.lerp(vel, 1.0 - exp(-10.0 * delta))
	var target_yaw := _yaw
	var turn := 7.0
	if enemy:
		var d := enemy.global_position - global_position
		target_yaw = atan2(-d.x, -d.z)
		turn = 14.0
	elif _smooth_vel.length() > 2.5:
		target_yaw = atan2(-_smooth_vel.x, -_smooth_vel.z)
		turn = clampf(_smooth_vel.length() * 1.2, 6.0, 14.0)  # schneller Flug = schnellere Drehung
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-turn * delta))
	pivot.rotation.y = _yaw
	# Banking: Querbewegung relativ zur Blickrichtung kippt das Mesh um seine Längsachse
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var lat := vel.dot(right)
	_roll = lerpf(_roll, clampf(-lat * 0.05, -0.75, 0.75), 1.0 - exp(-10.0 * delta))
	model.rotation.z = _roll


func _fire_logic(delta: float, enemy: Node3D) -> void:
	_fire_cd -= delta
	if enemy == null or GameManager.state != GameManager.State.PLAYING:
		_fire_cd = maxf(_fire_cd, 0.0)
		return
	if _fire_cd > 0.0:
		return
	var rate: float = GameManager.stat("fire_rate") * (3.0 if overdrive_time > 0.0 else 1.0)
	_fire_cd = maxf(_fire_cd + 1.0 / rate, 0.0)
	var n: int = GameManager.stat("projectiles") + (2 if overdrive_time > 0.0 else 0)
	for i in n:
		var ang := _yaw + deg_to_rad(SPREAD_DEG * (i - (n - 1) / 2.0))
		var dir := Vector3(-sin(ang), 0, -cos(ang))
		arena.bullets.spawn_player(global_position + dir * 0.7, dir * BULLET_SPEED,
			GameManager.stat("damage"), GameManager.stat("pierce"), GameManager.stat("ricochet"))
	Sfx.play("shoot", -20.0, 0.08)


func _powers(delta: float) -> void:
	if beam_time > 0.0:
		beam_time -= delta
		_update_beam(delta)
		if beam_time <= 0.0:
			_beam.visible = false
			Sfx.set_beam(false)
	if overdrive_time > 0.0:
		overdrive_time -= delta
		_trail.amount_ratio = 1.0
		_trail.speed_scale = 1.8
	else:
		_trail.speed_scale = 1.0
	if phase_time > 0.0:
		phase_time -= delta
		_shield.visible = phase_time > 0.6 or fmod(phase_time, 0.16) > 0.07
		_shield.scale = Vector3.ONE * (1.0 + BeatSync.pulse * 0.12)
		if phase_time <= 0.0:
			_shield.visible = false


func _update_beam(delta: float) -> void:
	var w := 1.0 + BeatSync.pulse * 0.5 + sin(_t * 50.0) * 0.12
	_beam_outer.scale.x = w
	_beam_inner.scale.x = 1.0 + sin(_t * 70.0) * 0.2
	arena.shake(delta * 1.2)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	for e in arena.get_enemies():
		if e.dead:
			continue
		var rel: Vector3 = e.global_position - global_position
		rel.y = 0.0
		var along := rel.dot(fwd)
		if along < 0.0:
			continue
		var perp := (rel - fwd * along).length()
		if perp < e.radius + BEAM_HALF_WIDTH * w:
			e.take_damage(BEAM_DPS * delta, false)
			if randf() < 0.3:
				fx.spark(e.global_position, Color(1.0, 0.55, 0.1), 3)


func _contacts() -> void:
	if GameManager.state != GameManager.State.PLAYING:
		return
	var hb: float = GameManager.stat("hitbox")
	for e in arena.get_enemies():
		if e.dead:
			continue
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if phase_time > 0.0:
			if d < e.radius + PHASE_RADIUS:
				e.take_damage(99999.0)
		elif d < e.radius + hb:
			if can_be_hit():
				on_bullet_hit()
				if e.kill_on_contact:
					e.take_damage(99999.0)


# ------------------------------------------------------------------ Powerups
func activate_power(power: String) -> void:
	var bonus: float = GameManager.stat("offense_bonus")
	match power:
		"hyper_beam":
			_beam_total = BEAM_TIME + bonus
			beam_time = _beam_total
			_beam.visible = true
			Sfx.set_beam(true)
			arena.shake(0.35)
		"overdrive":
			_overdrive_total = OVERDRIVE_TIME + bonus
			overdrive_time = _overdrive_total
			Sfx.play("overdrive", -4.0, 0.0)
			fx.ring(global_position, Color(1.0, 0.85, 0.2), 3.0, 0.3, 3.0, 0.4, 0.08)
		"emp":
			_fire_emp()
		"phase_shield":
			phase_time = PHASE_TIME
			_shield.visible = true
			Sfx.play("shield", -3.0, 0.0)


func _fire_emp() -> void:
	var radius: float = GameManager.stat("emp_radius")
	var center := global_position
	Sfx.play("emp", -2.0, 0.0)
	arena.shake(0.55)
	fx.ring(center, CYAN, 3.5, 0.3, radius, 0.5, 0.035, 0.35)
	fx.ring(center, Color(1, 1, 1), 2.0, 0.2, radius * 0.7, 0.35, 0.06)
	var tw := create_tween()
	tw.tween_method(func(r: float):
		var n: int = arena.bullets.clear_enemy_bullets(center, r, true)
		GameManager.add_score(n * 10), 0.3, radius, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var regen: int = GameManager.stat("emp_shield")
	if regen > 0:
		GameManager.add_shield(regen)


## Für das HUD: [Name, Restanteil 0..1, Farbe] aller aktiven Powerups.
func active_powers() -> Array:
	var out: Array = []
	if beam_time > 0.0:
		out.append(["hyper_beam", beam_time / _beam_total])
	if overdrive_time > 0.0:
		out.append(["overdrive", overdrive_time / _overdrive_total])
	if phase_time > 0.0:
		out.append(["phase_shield", phase_time / PHASE_TIME])
	return out
