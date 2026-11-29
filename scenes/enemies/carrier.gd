extends HeavyBase
## Heavy "Brutmutter" (pink): Träger mit zwei Hangars, die Mini-Swarmer ausspucken.
## Phase 1: Kern geschützt, solange ein Hangar lebt – Lückenvorhang (breiter Fächer mit Lücke
##          beim Spieler) auf jeden 4. Beat.
## Phase 2: Hangars zerstört – Blüten-Spirale (5 Arme) + Lückenvorhang.
## Phase 3 (< 40 % HP): schneller; Kern startet selbst Swarmer, Ringe dazwischen.

const BAY := preload("res://scenes/enemies/carrier_bay.tscn")
const BAYS := [Vector3(2.45, 0.2, 0.1), Vector3(-2.45, 0.2, 0.1)]
const PINK := Color(1.0, 0.3, 0.6)
const HOT := Color(1.0, 0.15, 0.35)
const LILAC := Color(0.75, 0.35, 1.0)
const GAP := 0.26   ## halbe Lückenbreite im Vorhang (rad)


func _configure() -> void:
	boss_name = "BRUTMUTTER"
	part_name = "HANGARS"
	main_color = PINK
	hot_color = HOT
	accent_color = LILAC
	shield_radius = 1.35
	home_z = -5.2
	break_subtitle = "Hangars zerstört – Ziel: der Kern"


func _build_parts() -> void:
	for i in BAYS.size():
		var bay: Node3D = BAY.instantiate()
		bay.index = i
		bay.position = BAYS[i]
		turrets_root.add_child(bay)
	turrets_alive = BAYS.size()


## Träge und breit: langsames Pendeln über fast die ganze Arena-Breite.
func _move(delta: float) -> void:
	var speed := 1.4 if phase == 3 else 1.0
	var target := Vector3(sin(_t * 0.22 * speed) * 8.5, global_position.y, home_z + sin(_t * 0.41 * speed) * 0.9)
	var prev := global_position
	global_position = global_position.lerp(target, 1.0 - exp(-1.2 * delta))
	var vx := (global_position.x - prev.x) / maxf(delta, 0.0001)
	model.rotation.z = lerpf(model.rotation.z, clampf(-vx * 0.03, -0.15, 0.15), 1.0 - exp(-3.0 * delta))


func _pattern(b: int) -> void:
	match phase:
		1:
			if b % 4 == 3:
				_tele(PINK)
			elif b % 4 == 0:
				_curtain(26, 2.7, PINK)
				_fire_fx(PINK)
		2:
			if b % 8 == 0:
				_flower(5, 3.0)
				_fire_fx(PINK)
			elif b % 8 == 3:
				_tele(LILAC)
			elif b % 8 == 4:
				_curtain(22, 3.0, LILAC)
				_fire_fx(LILAC)
		3:
			if b % 4 == 0:
				_flower(5, 3.4)
			if b % 4 == 2:
				_curtain(24, 3.2, LILAC)
			if b % 8 == 5:
				_ring(12, 2.6, _angle, HOT)
			if b % 16 == 7:
				_spawn_brood()
			_fire_fx(HOT)


## Breiter Fächer nach unten mit einer Lücke dort, wo der Spieler gerade ist.
func _curtain(n: int, speed: float, c: Color) -> void:
	n = GameManager.dense(n, 10)
	var aim := _aim_angle()
	var spread := deg_to_rad(160.0)
	for i in n:
		var a := spread * (float(i) / (n - 1) - 0.5)  # 0 = gerade nach unten (+Z)
		if absf(angle_difference(a, aim)) < GAP:
			continue
		_shoot(a, speed, c, 0.0, 1.6)


## Fünf Arme drehen sich über einen Beat auf – sieht aus wie eine aufgehende Blüte.
func _flower(arms: int, speed: float) -> void:
	arms = GameManager.dense(arms, 3)
	var steps := 5
	var start := _angle
	for s in steps:
		_burst.append([s * BeatSync.BEAT_LEN / steps, func():
			for k in arms:
				var a := start + k * TAU / arms + s * 0.09
				_shoot(a, speed + s * 0.15, PINK if s % 2 == 0 else LILAC)])
	_angle += 0.4


func _spawn_brood() -> void:
	if arena.get_enemies().size() >= 12:
		return
	for k in GameManager.dense(4, 2):
		var heading := Vector3(0, 0, 1).rotated(Vector3.UP, (k - 1.5) * 0.5)
		arena.spawn_mini(global_position + Vector3(0, 0, 2.0) + heading * 0.4, heading)
	arena.fx.ring(global_position + Vector3(0, 0, 2.0), HOT, 2.5, 0.5, 2.5, 0.3, 0.08)
