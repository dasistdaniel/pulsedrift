extends Node
## Autoload: Spielzustand, Wellen-Steuerung, Upgrade-Stats, Powerup-Slots, Hitstop.

signal state_changed(state: int)
signal hp_changed
signal score_changed
signal slots_changed
signal touch_mode_changed
signal banner_small(text: String, color: Color)   ## kurzer Hinweis über den Slots
signal wave_started(wave: int)
signal banner(title: String, subtitle: String)
signal draft_requested(cards: Array)

enum State { TITLE, PLAYING, DRAFT, GAME_OVER, PAUSED }
enum Difficulty { EASY, NORMAL, HARD }

## Leicht: wie Normal, aber weniger Gegner-Bullets. Normal: Hülle nach jeder Welle voll.
## Schwer: keine Reparatur, volle Bullet-Dichte.
const DIFFICULTY_KEYS := ["easy", "normal", "hard"]
const DIFFICULTY_NAMES := ["LEICHT", "NORMAL", "SCHWER"]
const DIFFICULTY_COLORS := [Color(0.35, 1.0, 0.5), Color(0.2, 0.9, 1.0), Color(1.0, 0.3, 0.45)]
const DIFFICULTY_DESC := [
	"Weniger Gegner-Bullets · Hülle wird nach jeder Welle repariert",
	"Volle Bullet-Dichte · Hülle wird nach jeder Welle repariert",
	"Volle Bullet-Dichte · keine Reparatur – jeder Treffer zählt",
]
const EASY_BULLET_FACTOR := 0.55

const BASE_STATS := {
	"fire_rate": 6.0,       # Schuss/s
	"projectiles": 1,
	"pierce": 0,
	"ricochet": 0,
	"damage": 1.0,
	"agility": 14.0,        # Folge-Geschwindigkeit der Maus
	"hitbox": 0.15,         # Radius der Core-Hitbox (m)
	"magnet": 3.0,
	"emp_radius": 7.0,
	"emp_shield": 0,
	"offense_bonus": 0.0,
	# Legendäre Effekte
	"beat_drop": 0,
	"phoenix": 0,           # verbleibende Wiederbelebungen
	"graze": 0,
	"drone": 0,
}
const GRAZE_RADIUS := 0.75      ## zusätzlicher Abstand zur Hitbox, der als "knapp verfehlt" zählt
const BASE_STORAGE := 2       ## Powerups pro Slot ohne „Speicherbank“-Karte
const OVERFLOW_SCORE := 250    ## Punkte für ein Powerup, das nicht mehr in den Speicher passt
const GRAZE_FULL := 40          ## Streifer bis zum Gratis-Offensiv-Powerup
const MAX_SHIELD := 3
const BOSS_EVERY := 5   ## jede 5. Welle endet die Stage mit einem Heavy
const BOSS_ORDER := ["heavy", "carrier", "warden"]
const BOSS_NAMES := {"heavy": "DREADNOUGHT", "carrier": "BRUTMUTTER", "warden": "PRISMA"}
const DROP_CHANCE := 0.15
const OFFENSE_POWERS := ["hyper_beam", "overdrive"]
const DEFENSE_POWERS := ["emp", "phase_shield"]
const POWER_NAMES := {"hyper_beam": "Hyper-Beam", "overdrive": "Overdrive", "emp": "EMP-Schockwelle", "phase_shield": "Phase-Shield"}
const POWER_SHORT := {"hyper_beam": "BEAM", "overdrive": "OVERDR.", "emp": "EMP", "phase_shield": "PHASE"}
const POWER_COLORS := {"hyper_beam": Color(1.0, 0.55, 0.1), "overdrive": Color(1.0, 0.85, 0.2), "emp": Color(0.2, 0.85, 1.0), "phase_shield": Color(0.5, 0.6, 1.0)}

var state := State.TITLE
var difficulty := Difficulty.NORMAL
var arena: Node3D
var player: Node3D
var boss: Node3D       ## aktiver Heavy (für die HUD-Bossleiste)
var mouse_world := Vector3.ZERO
var touch_mode := false   ## Handy-Steuerung aktiv (erster Fingertipp), siehe touch_controls.gd

var wave := 0
var score := 0
var best_score := 0
var last_wave := 0
var last_score := 0
var hp := 3
var max_hp := 3
var shield := 0
var stats := {}
var challenge := {}       ## Herausforderung aus einem geteilten Link: name, score, wave, difficulty
var run := {}            ## Run-Statistik für den Game-Over-Screen (siehe reset_run)
var taken_cards := {}
var offense_queue: Array = []   ## gesammelte Offensiv-Powerups, [0] = nächstes (LMB)
var graze_charge := 0
var defense_queue: Array = []   ## gesammelte Defensiv-Powerups, [0] = nächstes (RMB)

var _spawn_queue: Array = []
var _wave_time := 0.0
var _wave_active := false
var _hitstop_depth := 0
var _run_id := 0
var recent_events: Array = []   ## nur für die Web-Diagnose: [ms, text]


func log_event(text: String) -> void:
	recent_events.append([Time.get_ticks_msec(), text])
	if recent_events.size() > 8:
		recent_events.pop_front()


func _ready() -> void:
	challenge = Share.read_challenge()
	if not challenge.is_empty():
		Settings.difficulty = challenge.difficulty  # Herausforderung vorauswählen (nicht speichern)
	difficulty = Settings.difficulty
	best_score = Highscores.best(difficulty_key())
	reset_run()


func stat(key: String) -> Variant:
	return stats[key]


func reset_run() -> void:
	_run_id += 1
	stats = BASE_STATS.duplicate()
	taken_cards = {}
	run = {"time": 0.0, "kills": 0, "bosses": 0, "hits": 0, "blocked": 0, "grazes": 0,
		"pickups": 0, "powers": 0, "cleared": 0, "phoenix": 0, "cards": []}
	wave = 0
	score = 0
	max_hp = 3
	hp = max_hp
	shield = 0
	offense_queue = []
	defense_queue = []
	graze_charge = 0
	boss = null
	_spawn_queue.clear()
	_wave_active = false
	hp_changed.emit()
	score_changed.emit()
	slots_changed.emit()


func set_touch_mode(on: bool) -> void:
	if touch_mode != on:
		touch_mode = on
		touch_mode_changed.emit()


func set_state(s: int) -> void:
	state = s
	var halted := s == State.DRAFT or s == State.PAUSED
	get_tree().paused = halted
	Sfx.set_paused(halted)  # Dauer-Sounds (Hyper-Beam) bei jeder Spielpause anhalten, auch im Karten-Draft
	if s == State.TITLE:
		BeatSync.play_set("menu")
	match s:
		State.PLAYING:
			# Im Browser gibt es kein "Confined" – dort nur ausblenden
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if OS.has_feature("web") else Input.MOUSE_MODE_CONFINED_HIDDEN
		_:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state_changed.emit(s)


func pause() -> void:
	if state == State.PLAYING:
		set_state(State.PAUSED)


func resume() -> void:
	if state == State.PAUSED:
		set_state(State.PLAYING)


func to_title() -> void:
	if state == State.PAUSED and wave > 0:  # abgebrochener Run zählt trotzdem
		best_score = maxi(best_score, score)
		last_wave = wave
		last_score = score
	reset_run()
	if arena:
		arena.reset_arena()
	set_state(State.TITLE)


func start_run(diff := -1) -> void:
	if diff >= 0:
		difficulty = diff
		Settings.set_difficulty(diff)
	best_score = Highscores.best(difficulty_key())
	reset_run()
	if arena:
		arena.reset_arena()
	set_state(State.PLAYING)
	start_wave(1)


# ------------------------------------------------------------------ Wellen
func start_wave(n: int) -> void:
	wave = n
	_wave_time = 0.0
	_spawn_queue = _build_wave(n)
	_wave_active = true
	BeatSync.play_set("boss" if is_boss_wave(n) else "game")
	if is_boss_wave(n):
		banner.emit("WARNUNG", "%s NÄHERT SICH · WELLE %d" % [BOSS_NAMES[boss_type(n)], n])
		Sfx.play("telegraph", 0.0, 0.0, 0.5)
	else:
		banner.emit("WELLE %d" % n, "")
	wave_started.emit(n)


func is_boss_wave(n: int) -> bool:
	return n % BOSS_EVERY == 0


## Welcher Heavy kommt? Abwechselnd Dreadnought → Brutmutter → Prisma → wieder von vorn.
func boss_type(n: int) -> String:
	return BOSS_ORDER[(n / BOSS_EVERY - 1) % BOSS_ORDER.size()]


func _build_wave(n: int) -> Array:
	var q: Array = []
	if is_boss_wave(n):
		q.append({"t": 1.5, "type": boss_type(n)})
		var groups: int = 2 + n / BOSS_EVERY
		if boss_type(n) == "carrier":
			groups = 1  # die Brutmutter bringt ihre Swarmer selbst mit
		for g in groups:
			var edge := randi() % 4
			var along := randf_range(-0.7, 0.7)
			for k in 4:
				q.append({"t": 9.0 + g * 7.0 + k * 0.2, "type": "swarmer", "edge": edge, "along": along})
			if n >= 10:
				q.append({"t": 11.0 + g * 7.0, "type": "dasher", "edge": randi() % 4, "along": randf_range(-0.7, 0.7)})
		q.sort_custom(func(a, b): return a.t < b.t)
		return q
	var spinners := clampi(1 + (n - 1) / 2, 1, 5)
	for i in spinners:
		q.append({"t": 1.2 + i * randf_range(5.0, 8.0), "type": "spinner"})
	# Neue Archetypen werden nach und nach freigeschaltet
	var extra := {
		"dasher": clampi(1 + (n - 2) / 2, 0, 5) if n >= 2 else 0,
		"splitter": clampi(1 + (n - 3) / 3, 0, 4) if n >= 3 else 0,
		"sniper": clampi(1 + (n - 4) / 3, 0, 3) if n >= 4 else 0,
	}
	for type in extra:
		for i in extra[type]:
			q.append({"t": randf_range(3.0, 6.0 + n * 2.2), "type": type, "edge": randi() % 4, "along": randf_range(-0.8, 0.8)})
	var groups := 2 + n
	var gap := maxf(1.6, 3.6 - n * 0.22)
	for g in groups:
		var start := 2.5 + g * gap + randf_range(-0.4, 0.4)
		var count := 3 + randi() % (2 + n / 2)
		var edge := randi() % 4
		var along := randf_range(-0.7, 0.7)
		for k in count:
			q.append({"t": start + k * 0.2, "type": "swarmer", "edge": edge, "along": clampf(along + randf_range(-0.12, 0.12), -0.9, 0.9)})
	q.sort_custom(func(a, b): return a.t < b.t)
	return q


func enemy_hp_mult() -> float:
	return 1.0 + 0.12 * maxf(0, wave - 1)


func available_patterns() -> Array:
	var p := ["ring"]
	if wave >= 2: p.append("fan")
	if wave >= 3: p.append("spiral")
	if wave >= 5: p.append("flower")
	return p


func _process(delta: float) -> void:
	if state != State.PLAYING or arena == null:
		return
	run.time += delta
	if _wave_active:
		_wave_time += delta
		while not _spawn_queue.is_empty() and _spawn_queue[0].t <= _wave_time:
			arena.queue_spawn(_spawn_queue.pop_front())
		if _spawn_queue.is_empty() and not arena.has_pending_spawns() and arena.get_enemies().is_empty():
			_wave_active = false
			_on_wave_cleared()


func _on_wave_cleared() -> void:
	player.end_active_powers()  # Beam & Co. nicht in die nächste Welle mitnehmen
	var repaired := difficulty != Difficulty.HARD and hp < max_hp
	if repaired:
		hp = max_hp
		hp_changed.emit()
		Sfx.play("shield", -6.0, 0.0, 1.2)
	var bonus := 250 * wave
	add_score(bonus)
	Sfx.play("wave_clear", -4.0, 0.0)
	var sub := "+%d" % bonus
	if repaired:
		sub += "   ·   HÜLLE REPARIERT"
	banner.emit("WELLE %d GESCHAFFT" % wave, sub)
	var converted: int = arena.bullets.clear_enemy_bullets(Vector3.ZERO, INF, true)
	run.cleared += converted
	add_score(converted * 10)
	arena.collect_all_pickups()
	var run := _run_id
	await get_tree().create_timer(1.6).timeout
	if state != State.PLAYING or run != _run_id:
		return
	var cards := Cards.draw(3, taken_cards, wave + 1)
	if cards.is_empty():
		start_wave(wave + 1)
		return
	set_state(State.DRAFT)
	draft_requested.emit(cards)


func pick_card(card: Dictionary) -> void:
	apply_card(card)
	set_state(State.PLAYING)
	start_wave(wave + 1)


func apply_card(card: Dictionary) -> void:
	taken_cards[card.id] = taken_cards.get(card.id, 0) + 1
	run.cards.append(card)
	match card.id:
		"split_core": stats.projectiles += 1
		"rapid_cycling": stats.fire_rate *= 1.2
		"ricochet": stats.ricochet += 1
		"piercing": stats.pierce += 1
		"thrusters":
			stats.agility *= 1.2
			stats.hitbox *= 0.9
		"gravity": stats.magnet *= 1.5
		"hull":
			max_hp += 1
			hp = max_hp
		"bass_emp":
			stats.emp_radius *= 1.35
			stats.emp_shield += 1
		"capacitor": stats.offense_bonus += 1.5
		"storage": slots_changed.emit()
		"beat_drop": stats.beat_drop = 1
		"phoenix": stats.phoenix = 1
		"graze": stats.graze = 1
		"drone":
			stats.drone = 1
			player.ensure_drone()
	hp_changed.emit()


# ------------------------------------------------------------------ Spieler
func damage_player() -> void:
	if state != State.PLAYING:
		return
	if shield > 0:
		shield -= 1
		run.blocked += 1
		Sfx.play("shield", -6.0, 0.0, 0.7)
	else:
		hp -= 1
		run.hits += 1
	hp_changed.emit()
	Sfx.play("player_hit", -2.0, 0.0)
	arena.shake(0.7)
	arena.bullets.clear_enemy_bullets(player.global_position, 2.6, false)
	hitstop(0.08)
	if hp <= 0 and stats.phoenix > 0:
		_phoenix()
	elif hp <= 0:
		_game_over()
	else:
		player.on_damaged()


## Phönix-Kern: tödlicher Treffer wird einmal abgefangen.
func _phoenix() -> void:
	stats.phoenix -= 1
	run.phoenix += 1
	hp = 1
	hp_changed.emit()
	player.revive()
	banner.emit("PHÖNIX-KERN", "Zweite Chance")
	Sfx.play("wave_clear", 0.0, 0.0, 1.3)


## Streif-Reaktor: eine Gegner-Bullet ist knapp an der Hitbox vorbeigeflogen.
func on_graze(pos: Vector3) -> void:
	add_score(5)
	run.grazes += 1
	arena.fx.spark(pos, Color(1, 1, 1), 2)
	if graze_charge < GRAZE_FULL:
		graze_charge += 1
	if graze_charge >= GRAZE_FULL and offense_queue.size() < storage():
		graze_charge = 0
		collect("offense", OFFENSE_POWERS.pick_random())
		banner.emit("STREIF-REAKTOR", "Powerup geladen")
	slots_changed.emit()


func _game_over() -> void:
	best_score = maxi(best_score, score)
	last_wave = wave
	last_score = score
	player.explode()
	Sfx.play("game_over", -2.0, 0.0)
	set_state(State.GAME_OVER)


## Gegner zerstört (big = Heavy/Boss-Klasse).
func count_kill(boss_kill := false) -> void:
	run.kills += 1
	if boss_kill:
		run.bosses += 1


func add_score(v: int) -> void:
	score += v
	score_changed.emit()


func add_shield(n: int) -> void:
	shield = mini(MAX_SHIELD, shield + n)
	hp_changed.emit()


func roll_drop(pos: Vector3) -> void:
	if randf() > DROP_CHANCE:
		return
	var offense := randf() < 0.5
	var power: String = (OFFENSE_POWERS if offense else DEFENSE_POWERS).pick_random()
	arena.spawn_pickup(pos, "offense" if offense else "defense", power)


## Speicherplätze pro Slot (LMB und RMB getrennt): Basis + Karte „Speicherbank“.
func storage() -> int:
	return BASE_STORAGE + taken_cards.get("storage", 0)


func queue_of(kind: String) -> Array:
	return offense_queue if kind == "offense" else defense_queue


## Reiht ein Powerup hinten ein. Ist der Speicher voll, gibt es stattdessen Punkte.
## Rückgabe: true, wenn es eingereiht wurde.
func collect(kind: String, power: String) -> bool:
	var q := queue_of(kind)
	if q.size() >= storage():
		add_score(OVERFLOW_SCORE)
		Sfx.play("pickup", -10.0, 0.0, 1.5)
		banner_small.emit("+%d · SPEICHER VOLL" % OVERFLOW_SCORE, POWER_COLORS[power])
		return false
	q.append(power)
	run.pickups += 1
	Sfx.play("pickup", -4.0, 0.0, 1.0 + 0.08 * (q.size() - 1))
	slots_changed.emit()
	return true


func use_offense() -> void:
	_use("offense")


func use_defense() -> void:
	_use("defense")


func _use(kind: String) -> void:
	if state != State.PLAYING:
		return
	var q := queue_of(kind)
	if q.is_empty():
		Sfx.play("ui_hover", -10.0, 0.0, 0.5)
		return
	player.activate_power(q.pop_front())
	run.powers += 1
	slots_changed.emit()


# ------------------------------------------------------------------ Juice
func hitstop(duration := 0.03, time_scale := 0.05) -> void:
	_hitstop_depth += 1
	Engine.time_scale = time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	_hitstop_depth -= 1
	if _hitstop_depth == 0:
		Engine.time_scale = 1.0


# ------------------------------------------------------------------ Schwierigkeit
func difficulty_key() -> String:
	return DIFFICULTY_KEYS[difficulty]


## Skaliert eine Bullet-Anzahl je nach Schwierigkeit (Leicht: ~55 %).
func dense(n: int, minimum := 1) -> int:
	if difficulty == Difficulty.EASY:
		return maxi(minimum, roundi(n * EASY_BULLET_FACTOR))
	return n
