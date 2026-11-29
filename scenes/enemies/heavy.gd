extends HeavyBase
## Heavy "Dreadnought" (orange).
## Phase 1: Kern geschützt, 4 zerstörbare Geschütztürme + langsame Ringe.
## Phase 2: Schild bricht, Kern verwundbar – Doppel-Spirale + gezielte Fächer.
## Phase 3 (< 40 % HP): Kern instabil – Ring auf jeden 2. Beat, schneller, rot pulsierend.

const TURRET := preload("res://scenes/enemies/heavy_turret.tscn")
const MOUNTS := [Vector3(1.5, 0.15, 0.5), Vector3(-1.5, 0.15, 0.5), Vector3(2.7, 0.15, -0.3), Vector3(-2.7, 0.15, -0.3)]
const ORANGE := Color(1.0, 0.45, 0.1)
const RED := Color(1.0, 0.18, 0.25)
const GOLD := Color(1.0, 0.8, 0.2)


func _configure() -> void:
	boss_name = "DREADNOUGHT"
	part_name = "GESCHÜTZE"
	main_color = ORANGE
	hot_color = RED
	accent_color = GOLD


func _build_parts() -> void:
	for i in MOUNTS.size():
		var t: Node3D = TURRET.instantiate()
		t.index = i
		t.position = MOUNTS[i]
		turrets_root.add_child(t)
	turrets_alive = MOUNTS.size()


func _pattern(b: int) -> void:
	match phase:
		1:
			if b % 4 == 3:
				_tele(ORANGE)
			elif b % 4 == 0:
				_ring(18, 2.6, _angle, ORANGE)
				_angle += PI / 18.0
				_fire_fx(ORANGE)
		2:
			if b % 2 == 1:
				_tele(RED)
			else:
				_double_spiral(3, 3.3)
				if b % 4 == 0:
					_fan(7, 4.0, deg_to_rad(60.0), GOLD)
				_fire_fx(RED)
		3:
			if b % 2 == 0:
				_ring(14, 3.3, _angle, RED)
				_angle += 0.27
			if b % 4 == 1:
				_fan(9, 4.2, deg_to_rad(70.0), GOLD)
			if b % 8 == 4:
				_double_spiral(3, 3.0)
			_fire_fx(RED)


func _double_spiral(arms: int, speed: float) -> void:
	arms = GameManager.dense(arms, 2)
	var steps := 6
	for s in steps:
		_burst.append([s * BeatSync.BEAT_LEN / steps, func():
			for k in arms:
				_shoot(_angle + k * TAU / arms, speed, RED)
				_shoot(-_angle + k * TAU / arms + PI / arms, speed * 0.85, ORANGE)
			_angle += 0.19])
