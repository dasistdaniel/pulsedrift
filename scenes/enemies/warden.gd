extends HeavyBase
## Heavy "Prisma" (violett): Kristallkern mit vier Laser-Emittern und kreisenden Satelliten.
## Die Laser kommen aus den Emittern des sich drehenden Modells: zwei Beats dünne Ziellinie
## (Telegraph), dann acht Beats ein breiter Strahl, der weiter mitdreht – umkreisen statt fliehen.
## Phase 1: Schild, solange Satelliten leben; 2 Strahlen, langsame Ringe.
## Phase 2: Satelliten weg – 2 Strahlen schneller, Doppelringe + gezielte Fächer.
## Phase 3 (< 40 % HP): 4 Strahlen (Leicht: 2), Ringe auf jeden 2. Beat.

const NODE := preload("res://scenes/enemies/warden_node.tscn")
const VIOLET := Color(0.5, 0.32, 1.0)
const HOT := Color(1.0, 0.35, 0.85)
const WHITE := Color(0.85, 0.85, 1.0)
const ORBIT := 3.4
const NODES := 3
const EMITTER := 2.0          ## Abstand Kern → Emitter-Spitze
const BEAM_HALF := 0.13       ## halbe Trefferbreite des Strahls
const BEAM_CYCLE := 16        ## Beats pro Laser-Zyklus
const TELE_BEATS := 2
const FIRE_BEATS := 8

var _spin := 0.0              ## aktuelle Drehgeschwindigkeit des Modells (rad/s)
var _beam_state := 0          ## 0 aus, 1 Ziellinie, 2 Strahl
var _beams: Array = []        ## MeshInstance3D-Linien, eine pro Emitter
var _beam_count := 2


func _configure() -> void:
	boss_name = "PRISMA"
	part_name = "SATELLITEN"
	main_color = VIOLET
	hot_color = HOT
	accent_color = WHITE
	shield_radius = 1.7
	home_z = -2.8
	break_subtitle = "Satelliten zerstört – Ziel: der Kristall"


func _build_parts() -> void:
	for i in NODES:
		var n: Node3D = NODE.instantiate()
		n.index = i
		var a := i * TAU / NODES
		n.position = Vector3(cos(a) * ORBIT, 0.15, sin(a) * ORBIT)
		turrets_root.add_child(n)
	turrets_alive = NODES
	for k in 4:
		var line: MeshInstance3D = arena.fx.make_line(VIOLET, 3.0)
		line.visible = false
		_beams.append(line)


func _on_part_lost(_part: Node3D) -> void:
	pass  # Satelliten kreisen – kein fester Sockel, der Funken sprühen könnte


func _exit_tree() -> void:
	for l in _beams:
		if is_instance_valid(l):
			l.queue_free()


## Fast stationär nahe der Mitte – die Strahlen decken ohnehin die ganze Arena ab.
func _move(delta: float) -> void:
	var target := Vector3(sin(_t * 0.18) * 4.0, global_position.y, home_z + sin(_t * 0.27) * 0.8)
	global_position = global_position.lerp(target, 1.0 - exp(-1.0 * delta))


func _update(delta: float) -> void:
	# Satelliten kreisen, Modell dreht sich – im Strahl langsamer und gleichmäßig
	turrets_root.rotation.y += delta * (0.55 if phase <= 1 else 0.8)
	var want := 0.3
	if _beam_state == 2:
		want = 0.42 if phase == 1 else (0.55 if phase == 2 else 0.5)
	elif _beam_state == 1:
		want = 0.25
	_spin = lerpf(_spin, want, 1.0 - exp(-2.0 * delta))
	model.rotation.y += _spin * delta
	_update_beams()


## Richtung des Emitters k (0..3) in Weltkoordinaten.
func _emitter_dir(k: int) -> Vector3:
	var local := Vector3(1, 0, 0).rotated(Vector3.UP, k * PI / 2.0)
	var d := model.global_transform.basis * local
	d.y = 0.0
	return d.normalized()


func _active_emitters() -> Array:
	# 2 Strahlen = gegenüberliegende Emitter, 4 = alle
	return [0, 2] if _beam_count <= 2 else [0, 1, 2, 3]


func _update_beams() -> void:
	var on := _active_emitters()
	var hb: float = GameManager.stat("hitbox")
	var player: Node3D = GameManager.player
	for k in 4:
		var line: MeshInstance3D = _beams[k]
		var vis := _beam_state > 0 and k in on and not dead
		line.visible = vis
		if not vis:
			continue
		var dir := _emitter_dir(k)
		var from := global_position + dir * EMITTER
		var to := Fx.ray_to_wall(from, dir)
		if _beam_state == 1:
			arena.fx.set_line(line, from, to, 0.07)
			line.set_instance_shader_parameter("alpha", 0.35 + 0.35 * float(int(_t * 14.0) % 2))
		else:
			arena.fx.set_line(line, from, to, 0.42 + 0.08 * BeatSync.pulse)
			line.set_instance_shader_parameter("alpha", 1.0)
			# Treffer: Abstand Spieler ↔ Strahlsegment
			var p := Vector2(player.global_position.x, player.global_position.z)
			var a := Vector2(from.x, from.z)
			var b := Vector2(to.x, to.z)
			var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_to(closest) < BEAM_HALF + hb and player.can_be_hit():
				player.on_bullet_hit()
			if randf() < 0.3:
				arena.fx.spark(to, VIOLET, 1)


func _pattern(b: int) -> void:
	# Laser-Zyklus
	var c := b % BEAM_CYCLE
	if c == 0:
		_beam_count = GameManager.dense(4, 2) if phase == 3 else 2
		_beam_state = 1
		Sfx.play("telegraph", -6.0, 0.0, 0.5)
	elif c == TELE_BEATS:
		_beam_state = 2
		Sfx.play("emp", -6.0, 0.0, 1.5)
		arena.shake(0.3)
	elif c == TELE_BEATS + FIRE_BEATS:
		_beam_state = 0
	# Kugelmuster
	match phase:
		1:
			if b % 4 == 2:
				_ring(12, 2.2, _angle, VIOLET)
				_angle += PI / 12.0
				_fire_fx(VIOLET)
		2:
			if b % 4 == 1:
				_tele(WHITE)
			elif b % 4 == 2:
				_ring(14, 2.6, _angle, VIOLET)
				_ring(14, 2.0, _angle + PI / 14.0, WHITE)
				_angle += 0.21
				_fire_fx(VIOLET)
			elif b % 8 == 0:
				_fan(5, 4.0, deg_to_rad(40.0), WHITE)
		3:
			if b % 2 == 0:
				_ring(10, 3.0, _angle, HOT)
				_angle += 0.3
				_fire_fx(HOT)
			if b % 8 == 3:
				_fan(7, 4.3, deg_to_rad(55.0), WHITE)


func _on_dying() -> void:
	_beam_state = 0
	for l in _beams:
		l.visible = false
