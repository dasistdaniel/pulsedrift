extends Node3D
## Alle Projektile in einem System: Daten in Arrays, Darstellung über zwei MultiMeshes.
## Ersetzt einzelne player_bullet/enemy_bullet-Szenen – hält hunderte Bullets flüssig.

const MAX_ENEMY := 2048
const MAX_PLAYER := 768
const BOUNDS := Vector2(17.5, 10.5)   # außerhalb davon wird gelöscht
const WALL := Vector2(16.0, 9.0)      # sichtbarer Arena-Rand (Ricochet)
const ENEMY_VISUAL_R := 0.16          # Radius, für den das Mesh gebaut ist
const PLAYER_BULLET_R := 0.14
const PLAYER_COLOR := Color(0.25, 0.95, 1.0)
const BULLET_Y := 0.15


class EBullet:
	var pos: Vector3
	var vel: Vector3
	var color: Color
	var radius: float
	var accel: float
	var grazed: bool


class PBullet:
	var pos: Vector3
	var vel: Vector3
	var damage: float
	var pierce: int
	var bounces: int
	var age: float
	var hit: Array


var enemy_bullets: Array = []
var spawned_total := 0   ## Statistik (Tests): insgesamt abgefeuerte Gegner-Bullets
var player_bullets: Array = []
var _emm: MultiMesh
var _pmm: MultiMesh


func _ready() -> void:
	var em := PlaneMesh.new()
	em.size = Vector2(ENEMY_VISUAL_R * 2.6, ENEMY_VISUAL_R * 2.6)
	var emat := ShaderMaterial.new()
	emat.shader = preload("res://shaders/bullet_enemy.gdshader")
	em.material = emat
	_emm = _make_mm(em, MAX_ENEMY)

	var pm := PlaneMesh.new()
	pm.size = Vector2(0.16, 0.62)
	var pmat := ShaderMaterial.new()
	pmat.shader = preload("res://shaders/bullet_player.gdshader")
	pm.material = pmat
	_pmm = _make_mm(pm, MAX_PLAYER)


func _make_mm(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 10, 80))
	add_child(mmi)
	return mm


func spawn_enemy(pos: Vector3, vel: Vector3, color: Color, radius := 0.16, accel := 0.0) -> void:
	if enemy_bullets.size() >= MAX_ENEMY:
		return
	spawned_total += 1
	var b := EBullet.new()
	b.pos = Vector3(pos.x, BULLET_Y, pos.z)
	b.vel = vel
	b.color = color
	b.radius = radius
	b.accel = accel
	b.grazed = false
	enemy_bullets.append(b)


func spawn_player(pos: Vector3, vel: Vector3, damage: float, pierce: int, bounces: int) -> void:
	if player_bullets.size() >= MAX_PLAYER:
		return
	var b := PBullet.new()
	b.pos = Vector3(pos.x, BULLET_Y + 0.05, pos.z)
	b.vel = vel
	b.damage = damage
	b.pierce = pierce
	b.bounces = bounces
	b.age = 0.0
	b.hit = []
	player_bullets.append(b)


## Löscht Gegner-Bullets im Radius. Mit `to_score` gibt es Funken als Feedback. Gibt die Anzahl zurück.
func clear_enemy_bullets(center: Vector3, radius: float, to_score := false) -> int:
	var fx = get_parent().fx
	var n := 0
	var r2 := radius * radius
	var i := enemy_bullets.size() - 1
	while i >= 0:
		var b: EBullet = enemy_bullets[i]
		var dx := b.pos.x - center.x
		var dz := b.pos.z - center.z
		if dx * dx + dz * dz <= r2:
			if to_score and n % 3 == 0 and n < 24:  # max. 8 Funken – viele Partikelsysteme pro Frame ruckeln im Browser
				fx.spark(b.pos, b.color, 3)
			enemy_bullets[i] = enemy_bullets[enemy_bullets.size() - 1]
			enemy_bullets.pop_back()
			n += 1
		i -= 1
	return n


func clear_all() -> void:
	enemy_bullets.clear()
	player_bullets.clear()
	_emm.visible_instance_count = 0
	_pmm.visible_instance_count = 0


func _process(delta: float) -> void:
	_update_enemy(delta)
	_update_player(delta)
	_render()


func _update_enemy(delta: float) -> void:
	var player = GameManager.player
	var can_hit: bool = player != null and player.can_be_hit()
	var ppos: Vector3 = player.global_position if player else Vector3.ZERO
	var hb: float = GameManager.stat("hitbox")
	var graze_on: bool = can_hit and GameManager.stat("graze") > 0
	var i := enemy_bullets.size() - 1
	while i >= 0:
		var b: EBullet = enemy_bullets[i]
		if b.accel != 0.0:
			var sp := maxf(1.2, b.vel.length() + b.accel * delta)
			b.vel = b.vel.normalized() * sp
		b.pos += b.vel * delta
		var remove := absf(b.pos.x) > BOUNDS.x or absf(b.pos.z) > BOUNDS.y
		if not remove and can_hit:
			var dx := b.pos.x - ppos.x
			var dz := b.pos.z - ppos.z
			var rr := b.radius + hb
			var d2 := dx * dx + dz * dz
			if d2 < rr * rr:
				remove = true
				player.on_bullet_hit()
				can_hit = player.can_be_hit()
			elif graze_on and not b.grazed:
				var gr := rr + GameManager.GRAZE_RADIUS
				if d2 < gr * gr:
					b.grazed = true
					GameManager.on_graze(b.pos)
		if remove and i < enemy_bullets.size():
			enemy_bullets[i] = enemy_bullets[enemy_bullets.size() - 1]
			enemy_bullets.pop_back()
		i -= 1


func _update_player(delta: float) -> void:
	var arena = get_parent()
	var enemies: Array = arena.get_enemies()
	var i := player_bullets.size() - 1
	while i >= 0:
		var b: PBullet = player_bullets[i]
		b.pos += b.vel * delta
		b.age += delta
		if b.bounces > 0:
			if absf(b.pos.x) > WALL.x:
				b.vel.x = -b.vel.x
				b.pos.x = clampf(b.pos.x, -WALL.x, WALL.x)
				b.bounces -= 1
				b.hit.clear()
			elif absf(b.pos.z) > WALL.y:
				b.vel.z = -b.vel.z
				b.pos.z = clampf(b.pos.z, -WALL.y, WALL.y)
				b.bounces -= 1
				b.hit.clear()
		var remove := b.age > 3.0 or absf(b.pos.x) > BOUNDS.x or absf(b.pos.z) > BOUNDS.y
		if not remove:
			for e in enemies:
				if e.dead:
					continue
				var dx: float = b.pos.x - e.global_position.x
				var dz: float = b.pos.z - e.global_position.z
				var rr: float = e.radius + PLAYER_BULLET_R
				if dx * dx + dz * dz < rr * rr:
					var id: int = e.get_instance_id()
					if b.hit.has(id):
						continue
					e.take_damage(b.damage)
					arena.fx.spark(b.pos, PLAYER_COLOR)
					if b.pierce > 0:
						b.pierce -= 1
						b.hit.append(id)
					else:
						remove = true
						break
		if remove:
			player_bullets[i] = player_bullets[player_bullets.size() - 1]
			player_bullets.pop_back()
		i -= 1


func _render() -> void:
	var ne := mini(enemy_bullets.size(), MAX_ENEMY)
	_emm.visible_instance_count = ne
	var s := 1.0 + BeatSync.pulse * 0.22
	for k in ne:
		var b: EBullet = enemy_bullets[k]
		var sc := s * b.radius / ENEMY_VISUAL_R
		_emm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(sc, 1, sc)), b.pos))
		_emm.set_instance_color(k, b.color)
	var np := mini(player_bullets.size(), MAX_PLAYER)
	_pmm.visible_instance_count = np
	for k in np:
		var b: PBullet = player_bullets[k]
		var basis := Basis(Vector3.UP, atan2(-b.vel.x, -b.vel.z))
		_pmm.set_instance_transform(k, Transform3D(basis, b.pos))
		_pmm.set_instance_color(k, PLAYER_COLOR)
