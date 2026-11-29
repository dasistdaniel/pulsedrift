class_name Cards
## Kartenpool für den Upgrade-Draft nach jeder Welle (GDD Kap. 6).

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

const RARITY_NAMES := ["Gewöhnlich", "Selten", "Episch", "Legendär"]
const RARITY_COLORS := [Color(0.92, 0.94, 1.0), Color(0.15, 0.9, 1.0), Color(1.0, 0.2, 0.85), Color(1.0, 0.78, 0.15)]
const RARITY_WEIGHTS := [60.0, 28.0, 10.0, 3.5]
const LEGENDARY_MIN_WAVE := 3

const POOL := [
	{"id": "split_core", "name": "Split-Core", "cat": "Waffen-Mod", "desc": "+1 Projektil pro Salve (leicht gefächert)", "rarity": Rarity.RARE, "max": 4},
	{"id": "rapid_cycling", "name": "Rapid Cycling", "cat": "Waffen-Mod", "desc": "+20 % Feuerrate", "rarity": Rarity.COMMON, "max": 8},
	{"id": "ricochet", "name": "Ricochet Rounds", "cat": "Waffen-Mod", "desc": "Deine Bullets prallen 1x vom Arena-Rand ab", "rarity": Rarity.RARE, "max": 3},
	{"id": "piercing", "name": "Piercing Bolt", "cat": "Waffen-Mod", "desc": "Schüsse durchschlagen +1 zusätzlichen Gegner", "rarity": Rarity.COMMON, "max": 4},
	{"id": "thrusters", "name": "Overclocked Thrusters", "cat": "Schiff", "desc": "+20 % Agilität\n-10 % Hitbox-Radius", "rarity": Rarity.COMMON, "max": 4},
	{"id": "gravity", "name": "Gravity Collector", "cat": "Schiff", "desc": "+50 % Magnet-Radius für Powerups", "rarity": Rarity.COMMON, "max": 3},
	{"id": "hull", "name": "Reinforced Hull", "cat": "Schiff", "desc": "+1 Max-HP\nsofortige Reparatur", "rarity": Rarity.RARE, "max": 4},
	{"id": "bass_emp", "name": "Bass-Boosted EMP", "cat": "Synergie", "desc": "EMP-Radius +35 %\nEMP regeneriert 1 Schildpunkt", "rarity": Rarity.EPIC, "max": 3},
	{"id": "storage", "name": "Speicherbank", "cat": "Synergie", "desc": "+1 Speicherplatz für Offensiv-\nund Defensiv-Powerups", "rarity": Rarity.RARE, "max": 3},
	{"id": "capacitor", "name": "Extended Capacitor", "cat": "Synergie", "desc": "Offensiv-Powerups halten +1,5 s länger", "rarity": Rarity.EPIC, "max": 3},
	# Legendär: einzigartig (max 1), erst ab Welle 3
	{"id": "beat_drop", "name": "Beat Drop", "cat": "Legendär", "desc": "Auf jeden 4. Beat feuert dein Schiff einen Ring aus 16 Projektilen", "rarity": Rarity.LEGENDARY, "max": 1},
	{"id": "phoenix", "name": "Phönix-Kern", "cat": "Legendär", "desc": "Einmal pro Run: Tödlicher Treffer → Überleben mit 1 HP, EMP & 3 s unverwundbar", "rarity": Rarity.LEGENDARY, "max": 1},
	{"id": "graze", "name": "Streif-Reaktor", "cat": "Legendär", "desc": "Knapp verfehlende Bullets geben Punkte und laden ein Offensiv-Powerup auf", "rarity": Rarity.LEGENDARY, "max": 1},
	{"id": "drone", "name": "Echo-Drohne", "cat": "Legendär", "desc": "Eine Begleitdrohne umkreist dich und schießt selbstständig mit", "rarity": Rarity.LEGENDARY, "max": 1},
]


static func draw(count: int, taken: Dictionary, wave := 99) -> Array:
	var avail: Array = POOL.filter(func(c):
		return taken.get(c.id, 0) < c.max and (c.rarity != Rarity.LEGENDARY or wave >= LEGENDARY_MIN_WAVE))
	var result: Array = []
	while result.size() < count and not avail.is_empty():
		var total := 0.0
		for c in avail:
			total += RARITY_WEIGHTS[c.rarity]
		var r := randf() * total
		for c in avail:
			r -= RARITY_WEIGHTS[c.rarity]
			if r <= 0.0:
				result.append(c)
				avail.erase(c)
				break
	return result
