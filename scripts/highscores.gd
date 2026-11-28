extends Node
## Autoload: Arcade-Highscore-Listen (Top 10, 3 Zeichen) – eine Liste pro Schwierigkeit
## ("easy", "normal", "hard") in user://highscores.cfg. Starten leer.

signal changed

const PATH := "user://highscores.cfg"
const MAX_ENTRIES := 10
const NAME_LEN := 3
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const KEYS := ["easy", "normal", "hard"]
## Frühere Platzhalter – werden beim Laden aus alten Listen entfernt.
const OLD_PLACEHOLDERS := [
	["ACE", 30000, 12], ["NEO", 24000, 10], ["VEX", 19000, 9], ["ZAP", 15000, 8], ["BIT", 12000, 7],
	["RAY", 9000, 6], ["JET", 7000, 5], ["SYN", 5000, 4], ["KAI", 3000, 3], ["MAX", 1500, 2],
]

var lists := {"easy": [], "normal": [], "hard": []}   ## je [{"name", "score", "wave"}], absteigend
var last_name := "AAA"       ## zuletzt eingegebene Initialen als Vorschlag
var last_rank := -1          ## Platz des zuletzt eingetragenen Runs (0-basiert), -1 = keiner
var last_key := ""           ## Liste des zuletzt eingetragenen Runs


func _ready() -> void:
	var cfg := ConfigFile.new()
	var dirty := false
	if cfg.load(PATH) == OK:
		last_name = cfg.get_value("scores", "last_name", last_name)
		var stored: Dictionary = cfg.get_value("scores", "lists", {})
		for k in KEYS:
			lists[k] = stored.get(k, [])
		# Alte Ein-Listen-Datei: alles wurde ohne Reparatur gespielt → "hard"
		if cfg.has_section_key("scores", "entries"):
			lists.hard = cfg.get_value("scores", "entries", []) + lists.hard
			dirty = true
	for k in KEYS:
		var before: int = lists[k].size()
		lists[k] = lists[k].filter(func(e):
			return not OLD_PLACEHOLDERS.any(func(d): return e.name == d[0] and e.score == d[1] and e.wave == d[2]))
		lists[k].sort_custom(func(a, b): return a.score > b.score)
		if lists[k].size() != before:
			dirty = true
	if dirty:
		_save()


func list(key: String) -> Array:
	return lists.get(key, [])


func best(key: String) -> int:
	var l := list(key)
	return l[0].score if not l.is_empty() else 0


func qualifies(score: int, key: String) -> bool:
	var l := list(key)
	return score > 0 and (l.size() < MAX_ENTRIES or score > l[-1].score)


## Trägt einen Run ein und gibt den Platz (0-basiert) zurück.
func add(player_name: String, score: int, wave: int, key: String) -> int:
	var l: Array = lists[key]
	var idx := l.size()
	for i in l.size():
		if score > l[i].score:
			idx = i
			break
	l.insert(idx, {"name": player_name.substr(0, NAME_LEN), "score": score, "wave": wave})
	if l.size() > MAX_ENTRIES:
		l.resize(MAX_ENTRIES)
	last_name = player_name
	last_key = key
	last_rank = idx if idx < MAX_ENTRIES else -1
	_save()
	changed.emit()
	return last_rank


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "lists", lists)
	cfg.set_value("scores", "last_name", last_name)
	cfg.save(PATH)
