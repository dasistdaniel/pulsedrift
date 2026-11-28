# Game Design Document (GDD): Project "PULSE DRIFT"
**Engine:** Godot 4.x | **Asset-Pipeline:** Blender MCP (`.glb`) | **Genre:** Casual Bullet Hell / Arcade Roguelite

---

## 1. High Concept & Vision
* **Kern-Loop:** Ausweichen mit der Maus $\rightarrow$ Automatisches Zielen & Feuern $\rightarrow$ Taktisches Zünden von Powerups (LMB/RMB) $\rightarrow$ Roguelite-Karten-Upgrades nach der Welle.
* **Zielgruppe & Spielgefühl:** Ein zugänglicher Bullet-Hell-Shooter ("Bullet Hell in einfach"). Kein Tastatur-Chaos, kein manuelles Zielen – der volle Fokus liegt auf präzisem Ausweichen, Flow und maximalem audiovisuellen Feedback ("Juice").
* **Vibe & Ästhetik:** Gestochen scharfe 2.5D-Pixel-Art (niedrig aufgelöster `SubViewport` mit 3D-Low-Poly-Modellen), dunkle Arena-Kontraste, extrem helle Neon-Bullets, Partikel-Explosionen, Screen-Shake und ein treibender 135-BPM-Techno-Beat, zu dem die Spielwelt pulsiert.

---

## 2. Tech-Stack & Produktions-Pipeline
* **Engine:** Godot 4.x (GDScript, textbasierte `.tscn`-Szenen für saubere KI-Code-Generierung).
* **Asset-Erstellung (Blender MCP):** Prozedurale Low-Poly-3D-Modelle (Spielerschiff, Gegner-Archetypen, Powerup-Kapseln) werden über den Blender MCP Server erstellt, mit Flat-Shading + Emission-Materials versehen und zentriert als `.glb` nach `res://assets/models/` exportiert.
* **Render-Stil ("2.5D Pixel Art"):** 
  * Ein `SubViewport` (interne Auflösung `480x270` oder `640x360`, hochskaliert mit `Nearest-Neighbor`-Filter) rendert die 3D-Modelle mit orthografischer Top-Down-Kamera.
  * Ergebnis: Echte, butterweiche 3D-Rotationen (Auto-Aim, Neigung in Kurven) wirken wie lebendige High-End-Pixel-Art.

---

## 3. Godot Szenen- & Node-Architektur

```text
res://
├── scenes/
│   ├── main.tscn              # SubViewportContainer (Pixel-Scaling) + UI-Layer + WorldEnvironment (Glow)
│   ├── arena.tscn             # 3D-Spielfeld, pulsierendes Grid, Kamera mit Screen-Shake
│   ├── player_ship.tscn       # Area3D/CharacterBody3D + Blender-Mesh + Hitbox-Core + Auto-Turret
│   ├── enemies/
│   │   ├── enemy_base.gd      # Basis-Logik (HP, Drops, Hit-Flash, Tod-Explosion)
│   │   ├── swarmer.tscn       # Schneller Nahkämpfer
│   │   └── spinner.tscn       # Bullet-Hell-Muster-Generator
│   ├── projectiles/
│   │   ├── player_bullet.tscn
│   │   └── enemy_bullet.tscn  # High-Contrast Neon-Kugel mit Emission
│   └── ui/
│       ├── card_draft.tscn    # 3-Karten-Auswahl-Overlay nach Wellenende
│       └── hud.tscn           # LMB/RMB Powerup-Slots, HP/Schild-Bar, Wellen-Anzeige
├── scripts/
│   ├── game_manager.gd        # Autoload: Wellen-Steuerung, Upgrade-Stats, Hitstop
│   └── beat_sync.gd           # Autoload: BPM-Timer (135 BPM) sendet beat_hit Signal an Grid & Gegner
└── assets/
    ├── models/                # .glb Exporte aus Blender MCP
    └── audio/                 # Techno-Loops & SFX
```

---

## 4. Steuerung & Kernmechaniken (Core Gameplay)
Das Spiel verzichtet komplett auf Tastatureingaben während des Gameplays:

### A. Bewegung & "Juice" (Maus-Position)
* **Maus-Projektion:** Die 2D-Mausposition wird per Raycast auf die Spielfläche (`Y = 0`) projiziert.
* **Bewegung & Banking:** Das Spielerschiff folgt dem Zielpunkt über eine schnelle, aber leicht gedämpfte Interpolation (`lerp(global_position, target_pos, delta * agility)`). Bei schnellen Seitwärtsbewegungen neigt sich das 3D-Mesh leicht um die Z-Achse (*Roll/Banking*).
* **Core-Hitbox:** Eine winzige `SphereShape3D` (Radius `0.15m`) exakt im Zentrum des Schiffs, visuell markiert durch einen hell leuchtenden Pixel-Kern. Das macht das Ausweichen durch dichte Bullet-Muster extrem fair.

### B. Zielen & Schießen (100 % Automatisch)
* **Auto-Aim:** Das Schiff sucht in jedem Frame den nächstgelegenen Gegner und rotiert weich (`lerp_angle`) in dessen Richtung.
* **Auto-Fire:** Ein `Timer` feuert die Hauptwaffe permanent automatisch ab, solange mindestens ein Gegner in der Arena aktiv ist.

### C. Powerup-Slots (Linke & Rechte Maustaste)
Besiegte Gegner lassen mit ca. 15 % Wahrscheinlichkeit rotierende 3D-Kapseln fallen, die magnetisch zum Spieler gezogen werden, sobald er nahe genug ist:
* **Linksklick (LMB – Offensiv-Slot):** Zündet das gesammelte Angriffs-Powerup:
  * *Hyper-Beam:* Ein dicker, durchschlagender Laserstrahl für 2,5 Sekunden.
  * *Overdrive:* Verdreifacht die Feuerrate und fügt vorübergehend Split-Shot hinzu.
* **Rechtsklick (RMB – Defensiv-/Utility-Slot):** Zündet das gesammelte Schutz-Powerup:
  * *EMP-Schockwelle:* Ein expandierender Ring-Shader löscht alle gegnerischen Bullets im großen Radius und wandelt sie in Bonus-Punkte um.
  * *Phase-Shield:* Macht das Schiff für 3 Sekunden unverwundbar und zerstört Gegner bei Berührung.

---

## 5. Level- & Gegnerdesign ("Einfaches" Bullet Hell)
* **Telegraphing:** Gegnerische Angriffe werden kurz visuell angekündigt (Aufblitzen der Geschütze oder kurze Ziellinien), bevor die Bullets abgefeuert werden.
* **Kontrast-Regel:** Arena-Boden und Gegner-Chassis nutzen dunkle, gedeckte Farben. Eigene und gegnerische Bullets leuchten extrem hell (`Emission > 2.5`) für maximale Lesbarkeit.
* **Gegner-Archetypen:**
  1. **Swarmer:** Kleine, schnelle Drohnen, die auf das Schiff zufliegen (kaum Bullets, testen die Ausweich-Agilität).
  2. **Spinner / Turret:** Langsame oder stationäre Gegner, die geometrische Bullet-Muster (Spiralen, Ringe, Fächer) mit gut lesbaren Projektil-Geschwindigkeiten erzeugen.
  3. **Heavy / Mini-Boss:** Große Schiffe mit mehreren zerstörbaren Geschütztürmen und phasenweisen Bullet-Patterns am Ende einer Stage.

---

## 6. Meta-Progression: Karten-Upgrade-System
Nach jeder abgeschlossenen Welle pausiert `game_manager.gd` die Action und blendet `card_draft.tscn` mit **3 zufälligen Upgrade-Karten** ein:

* **Waffen-Mods:**
  * *Split-Core:* `+1 Projektil pro Salve` (leicht gefächert).
  * *Rapid Cycling:* `+20 % Feuerrate`.
  * *Ricochet Rounds:* `Spieler-Bullets prallen 1x vom Arena-Rand ab`.
  * *Piercing Bolt:* `Schüsse durchschlagen +1 zusätzlichen Gegner`.
* **Schiff-Stats:**
  * *Overclocked Thrusters:* `+20 % Maus-Agilität` & `-10 % Hitbox-Radius`.
  * *Gravity Collector:* `+50 % Magnet-Radius` für Powerup-Drops.
  * *Reinforced Hull:* `+1 Max-HP` & sofortige Reparatur.
* **Powerup-Synergien:**
  * *Bass-Boosted EMP:* `EMP-Radius +35 %` & `EMP regeneriert 1 Schildpunkt`.
  * *Extended Capacitor:* `Offensiv-Powerups halten +1,5 Sekunden länger`.
* **Seltenheitsstufen:** Gewöhnlich (Weiß), Selten (Cyan), Episch (Magenta), Legendär (Gold).

---

## 7. Audio & Beat-Sync-System (135 BPM Techno)
* **Beat-Sync-Autoload (`beat_sync.gd`):** Berechnet aus `AudioServer.get_time_since_last_mix()` den exakten Takt (bei 135 BPM = alle `0.444` Sekunden ein Kick-Impulse) und feuert das Signal `beat_hit(beat_count)`.
* **Audio-Visuelle Kopplung:**
  1. Das Shader-Material des Arena-Boden-Gitters pulsiert auf jeden Beat kurz in der Helligkeit.
  2. *Spinner*-Gegner feuern ihre Bullet-Ringe exakt auf jeden 2. oder 4. Beat ab.
  3. Die Kamera zoomt minimal (1–2 %) im Takt der Bassdrum.

---

## 8. Visuelles Effekt-Feuerwerk ("High Juice")
* **`WorldEnvironment`:** Glow aktivieren (`Intensity: 0.8`, `Bloom: 0.3`, Blend Mode: `Additive`).
* **`GPUParticles3D`:** Quadratische Pixel-Partikel (`Billboard: Enabled`, unshaded) für Trefferfunken, Triebwerksschweif und Trümmer-Explosionen.
* **Hitstop & Screen-Shake:** Bei Zerstörung von größeren Gegnern wird `Engine.time_scale = 0.05` für `0.03` Sekunden gesetzt (Hitstop) und die Kamera über `FastNoiseLite` geschüttelt.

---

## 9. Start-Prompts für den Workflow mit Claude

### Prompt 1: 3D-Assets in Blender via MCP generieren
> *"Nutze den Blender MCP Server, um 4 minimalistische Low-Poly-Raumschiff-Modelle für einen Top-Down-Shooter zu bauen: 1) Ein schnittiges Player-Schiff (weiß/cyan mit leuchtendem Triebwerk), 2) Eine kleine rote Swarmer-Drohne, 3) Ein schwerer oktagonaler Spinner-Gegner mit 4 Geschützrohren, 4) Eine leuchtende Powerup-Kapsel. Nutze Flat-Shading und klare Emission-Materials. Exportiere jedes Modell einzeln zentriert als `.glb` in meinen Godot-Projektordner unter `res://assets/models/`."*

### Prompt 2: Godot-4-Prototyp aufbauen
> *"Erstelle basierend auf diesem GDD die Godot-4-Projektstruktur. Richte zuerst die `main.tscn` mit einem `SubViewport` (480x270, Nearest-Neighbor-Filter) und `WorldEnvironment` (Glow) ein. Implementiere danach das `player_ship` (Maus-Folgen mit Banking, Auto-Aim auf nächsten Gegner, Auto-Fire, LMB/RMB Powerup-Slots), einen ersten `Spinner`-Gegner mit Bullet-Mustern sowie das `beat_sync.gd`-System, das den Hintergrund im 135-BPM-Takt pulsieren lässt."*