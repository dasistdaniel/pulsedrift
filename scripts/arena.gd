extends Node3D
## 3D-Spielfeld: Kamera-Rig, pulsierendes Gitter, Spawning, Gegner-/Pickup-Verwaltung.

const SWARMER := preload("res://scenes/enemies/swarmer.tscn")
const SPINNER := preload("res://scenes/enemies/spinner.tscn")
const HEAVY := preload("res://scenes/enemies/heavy.tscn")
const CARRIER := preload("res://scenes/enemies/carrier.tscn")
const WARDEN := preload("res://scenes/enemies/warden.tscn")
const BOSS_COLORS := {"heavy": Color(1.0, 0.45, 0.1), "carrier": Color(1.0, 0.3, 0.6), "warden": Color(0.5, 0.32, 1.0)}
const DASHER := preload("res://scenes/enemies/dasher.tscn")
const SNIPER := preload("res://scenes/enemies/sniper.tscn")
const SPLITTER := preload("res://scenes/enemies/splitter.tscn")
const MARKER_COLORS := {"swarmer": Color(1.0, 0.25, 0.15), "dasher": Color(1.0, 0.82, 0.15), "splitter": Color(0.75, 0.3, 1.0)}
const PICKUP := preload("res://scenes/pickup.tscn")
const SPAWN_MARKER := preload("res://scripts/spawn_marker.gd")

const VIEW_SIZE := Vector2(32.0, 18.0)   # sichtbare Welt bei Ortho-Größe 18 und 16:9
const PLAY_AREA := Vector2(15.3, 8.4)    # Bewegungsgrenze des Spielers

@onready var camera_rig: Node3D = $CameraRig
@onready var bullets: Node3D = $Bullets
@onready var fx: Node3D = $FX
@onready var enemies_root: Node3D = $Enemies
@onready var pickups_root: Node3D = $Pickups
@onready var markers_root: Node3D = $Markers
@onready var player: Node3D = $PlayerShip
@onready var floor_mesh: MeshInstance3D = $Floor
@onready var sun: DirectionalLight3D = $Sun

var _floor_mat: ShaderMaterial
var _enemies_cache: Array = []
var _cache_frame := -1


func _ready() -> void:
	GameManager.arena = self
	GameManager.player = player
	_floor_mat = floor_mesh.get_active_material(0)
	sun.rotation_degrees = Vector3(-60, 30, 0)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_tune_for_compatibility()
	GameManager.state_changed.connect(_on_state)


## Hauptmenü: dekorative Patrouille an, sonst aus.
var _patrol: Node3D


func _on_state(s: int) -> void:
	var title: bool = s == GameManager.State.TITLE
	if title and not is_instance_valid(_patrol):
		_patrol = Node3D.new()
		_patrol.set_script(preload("res://scripts/menu_patrol.gd"))
		_patrol.fx = fx
		add_child(_patrol)
	elif not title and is_instance_valid(_patrol):
		_patrol.queue_free()
		_patrol = null


## Web/Compatibility-Renderer (WebGL 2): Glow fällt dort schwächer aus und dunkle Farben
## werden anders umgesetzt – hier angleichen, damit der Look dem Desktop (Forward+) nahekommt.
func _tune_for_compatibility() -> void:
	var env: Environment = $WorldEnvironment.environment
	env.glow_intensity = 1.4
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	_floor_mat.set_shader_parameter("base_col", Vector3(0.05, 0.035, 0.1))
	_floor_mat.set_shader_parameter("line_col", Vector3(0.11, 0.17, 0.44))


func _process(_delta: float) -> void:
	_floor_mat.set_shader_parameter("pulse", BeatSync.pulse)
	_floor_mat.set_shader_parameter("beat_phase", BeatSync.beat_phase)
	_floor_mat.set_shader_parameter("player_pos", player.global_position)


func get_enemies() -> Array:
	var f := Engine.get_process_frames()
	if f != _cache_frame:
		_cache_frame = f
		_enemies_cache = get_tree().get_nodes_in_group("enemies")
	return _enemies_cache


func nearest_enemy(pos: Vector3) -> Node3D:
	# Ungeschützte Ziele haben Vorrang (z. B. Geschütztürme vor dem geschilderten Heavy-Kern)
	var best: Node3D = null
	var bd := INF
	var best_s: Node3D = null
	var bd_s := INF
	for e in get_enemies():
		if e.dead:
			continue
		# Gegner außerhalb des Sichtfelds ignorieren (Swarmer fliegen von außen ein)
		if absf(e.global_position.x) > 16.5 or absf(e.global_position.z) > 9.5:
			continue
		var d := pos.distance_squared_to(e.global_position)
		if e.shielded:
			if d < bd_s:
				bd_s = d
				best_s = e
		elif d < bd:
			bd = d
			best = e
	return best if best else best_s


func has_pending_spawns() -> bool:
	return markers_root.get_child_count() > 0


## Spawn mit Vorwarnung: ein blinkender Marker zeigt, wo gleich etwas erscheint.
func queue_spawn(info: Dictionary) -> void:
	var marker := Node3D.new()
	marker.set_script(SPAWN_MARKER)
	var pos: Vector3
	var enemy_pos: Vector3
	if info.type in BOSS_COLORS:
		pos = Vector3(0, 0, -6.0)
		enemy_pos = Vector3(0, 0, -13.0)
		marker.setup(self, info.type, enemy_pos, BOSS_COLORS[info.type], 2.2, 3.4)
	elif info.type == "sniper":
		pos = _edge_spot(6.0)
		enemy_pos = pos
		marker.setup(self, "sniper", enemy_pos, Color(0.3, 1.0, 0.45), 1.2, 1.0)
	elif info.type == "spinner":
		pos = _free_spot(5.0)
		enemy_pos = pos
		marker.setup(self, "spinner", enemy_pos, Color(1.0, 0.2, 0.8), 1.3, 1.4)
	else:
		var e: int = info.edge
		var a: float = info.along
		match e:
			0: enemy_pos = Vector3(a * 15.0, 0, -10.5)
			1: enemy_pos = Vector3(a * 15.0, 0, 10.5)
			2: enemy_pos = Vector3(-17.5, 0, a * 8.0)
			_: enemy_pos = Vector3(17.5, 0, a * 8.0)
		pos = Vector3(clampf(enemy_pos.x, -15.4, 15.4), 0, clampf(enemy_pos.z, -8.5, 8.5))
		marker.setup(self, info.type, enemy_pos, MARKER_COLORS.get(info.type, Color.WHITE), 0.8, 0.45 if info.type == "swarmer" else 0.7)
	markers_root.add_child(marker)
	marker.global_position = pos


func spawn_enemy_now(type: String, pos: Vector3) -> void:
	var scene: PackedScene = {"spinner": SPINNER, "heavy": HEAVY, "carrier": CARRIER, "warden": WARDEN, "dasher": DASHER, "sniper": SNIPER, "splitter": SPLITTER}.get(type, SWARMER)
	var e: Node3D = scene.instantiate()
	GameManager.log_event("spawn " + type)
	e.position = pos  # vor add_child, damit _ready schon die Spawn-Position kennt
	enemies_root.add_child(e)


func spawn_mini(pos: Vector3, heading: Vector3) -> void:
	var e: Node3D = SWARMER.instantiate()
	e.mini = true
	e.start_heading = heading
	e.position = pos
	enemies_root.add_child(e)  # sofort, damit die Welle nicht vorzeitig als geschafft gilt


## Punkt knapp innerhalb eines zufälligen Arena-Rands, weit genug vom Spieler weg.
func _edge_spot(min_dist: float) -> Vector3:
	var p := Vector3.ZERO
	for i in 30:
		match randi() % 4:
			0: p = Vector3(randf_range(-12.0, 12.0), 0, -7.2)
			1: p = Vector3(randf_range(-12.0, 12.0), 0, 7.2)
			2: p = Vector3(-14.0, 0, randf_range(-5.5, 5.5))
			_: p = Vector3(14.0, 0, randf_range(-5.5, 5.5))
		if p.distance_to(player.global_position) >= min_dist:
			return p
	return p


func _free_spot(min_dist: float) -> Vector3:
	var p := Vector3.ZERO
	for i in 30:
		p = Vector3(randf_range(-12.0, 12.0), 0, randf_range(-6.0, 6.0))
		if p.distance_to(player.global_position) < min_dist:
			continue
		var ok := true
		for e in get_enemies():
			if e.big and e.global_position.distance_to(p) < 4.0:
				ok = false
				break
		if ok:
			return p
	return p


func spawn_pickup(pos: Vector3, kind: String, power: String) -> void:
	GameManager.log_event("drop " + power)
	var p: Node3D = PICKUP.instantiate()
	p.kind = kind
	p.power = power
	pickups_root.add_child(p)
	p.global_position = Vector3(pos.x, 0, pos.z)


func collect_all_pickups() -> void:
	for p in pickups_root.get_children():
		p.force_magnet()


func shake(amount: float) -> void:
	camera_rig.add_trauma(amount)


func reset_arena() -> void:
	for n in [enemies_root, pickups_root, markers_root]:
		for c in n.get_children():
			c.remove_from_group("enemies")
			c.queue_free()
	_cache_frame = -1
	bullets.clear_all()
	player.reset()
