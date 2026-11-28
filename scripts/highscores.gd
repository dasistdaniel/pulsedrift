extends Node
## Autoload: Arcade-Highscore-Liste (Top 10, 3 Zeichen) in user://highscores.cfg.
## Startet leer und füllt sich nur mit eigenen Runs.

signal changed

const PATH := "user://highscores.cfg"
const MAX_ENTRIES := 10
const NAME_LEN := 3
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
## Frühere Platzhalter – werden beim Laden aus alten Listen entfernt.
const OLD_PLACEHOLDERS := [
	["ACE", 30000, 12], ["NEO", 24000, 10], ["VEX", 19000, 9], ["ZAP", 15000, 8], ["BIT", 12000, 7],
	["RAY", 9000, 6], ["JET", 7000, 5], ["SYN", 5000, 4], ["KAI", 3000, 3], ["MAX", 1500, 2],
]

var entries: Array = []      ## [{"name", "score", "wave"}], absteigend sortiert
var last_name := "AAA"       ## zuletzt eingegebene Initialen als Vorschlag
var last_rank := -1          ## Platz des zuletzt eingetragenen Runs (0-basiert), -1 = keiner


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		entries = cfg.get_value("scores", "entries", [])
		last_name = cfg.get_value("scores", "last_name", last_name)
	var before := entries.size()
	entries = entries.filter(func(e):
		return not OLD_PLACEHOLDERS.any(func(d): return e.name == d[0] and e.score == d[1] and e.wave == d[2]))
	if entries.size() != before:
		_save()


func best() -> int:
	return entries[0].score if not entries.is_empty() else 0


func qualifies(score: int) -> bool:
	return score > 0 and (entries.size() < MAX_ENTRIES or score > entries[-1].score)


## Trägt einen Run ein und gibt den Platz (0-basiert) zurück.
func add(player_name: String, score: int, wave: int) -> int:
	var idx := entries.size()
	for i in entries.size():
		if score > entries[i].score:
			idx = i
			break
	entries.insert(idx, {"name": player_name.substr(0, NAME_LEN), "score": score, "wave": wave})
	if entries.size() > MAX_ENTRIES:
		entries.resize(MAX_ENTRIES)
	last_name = player_name
	last_rank = idx if idx < MAX_ENTRIES else -1
	_save()
	changed.emit()
	return last_rank


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "entries", entries)
	cfg.set_value("scores", "last_name", last_name)
	cfg.save(PATH)
