# Pulse Drift

Casual Bullet Hell / Arcade Roguelite – Godot 4.7, siehe [pulse_drift_gdd_md.md](pulse_drift_gdd_md.md).

**Im Browser spielen:** https://dasistdaniel.github.io/pulsedrift/ (wird bei jedem Push auf `main` per GitHub Actions neu gebaut)

## Starten

```bash
godot --path .            # Spiel
godot -e --path .         # Editor
```

Steuerung: Maus bewegen = ausweichen · LMB = Offensiv-Powerup · RMB = Defensiv-Powerup · F11 oder Alt+Enter = Vollbild · Esc = Pausenmenü (Weiter / Einstellungen / Hauptmenü), pausiert auch automatisch bei Fokusverlust.

## Assets neu erzeugen

| Was | Befehl |
|---|---|
| 3D-Modelle (Blender muss laufen, MCP-Addon verbunden) | `python3 tools/blender_bridge.py tools/blender_models.py` |
| 5 Musik-Tracks + SFX (numpy) | `python3 tools/synth_audio.py` |
| Automatischer Spieltest mit Screenshots | `godot --path . -- --autotest=/pfad/zu/ordner` |
| Boss-Test (Welle 5, alle Phasen) | `godot --path . -- --autotest=/pfad/zu/ordner --boss` (andere Heavies: `--bosstype=carrier` oder `--bosstype=warden`) |
| Hauptmenü & Einstellungen | `godot --path . -- --autotest=/pfad/zu/ordner --menu` |
| Pausenmenü (Esc-Ablauf) | `godot --path . -- --autotest=/pfad/zu/ordner --pause` |
| Legendäre Karten | `godot --path . -- --autotest=/pfad/zu/ordner --legend` |
| Schwierigkeitsgrade (Bullet-Dichte, Reparatur, Listen) | `godot --path . -- --autotest=/pfad/zu/ordner --difficulty` |
| Highscores (Menü-Patrouille, Namenseingabe, Liste) | `godot --path . -- --autotest=/pfad/zu/ordner --scores` |
| Schiff ohne Gegner (Flugrichtung, Ruhe bei Zittern) | `godot --path . -- --autotest=/pfad/zu/ordner --ship` |
| Gegner-Mix, Musikwechsel, Game Over → Menü | `godot --path . -- --autotest=/pfad/zu/ordner --enemies` |

`.mcp.json` registriert den `blender-mcp`-Server für Claude Code. `tools/blender_bridge.py` spricht dasselbe Addon direkt über den Socket `localhost:9876` an.

## Architektur

- `scripts/settings.gd` (Autoload): Vollbild, Musik-/Effekt-Lautstärke (Audio-Busse), Screen-Shake → `user://settings.cfg`
- `scenes/ui/main_menu.tscn`: Hauptmenü (Spielen / Highscores / Einstellungen / Beenden) mit dekorativer Gegner-Patrouille (`scripts/menu_patrol.gd`)
- `scripts/highscores.gd` (Autoload): Arcade-Top-10 mit 3 Zeichen → `user://highscores.cfg`, Namenseingabe nach dem Game Over in `scenes/ui/game_over_panel.gd`

- `scripts/game_manager.gd` (Autoload): Zustände, Wellen, Stats, Slots, Hitstop
- `scripts/beat_sync.gd` (Autoload): Musik-Director und 135-BPM-Uhr aus der Audio-Wiedergabe → `beat_hit`. Tracks wechseln taktgenau: Menü-Set, Gameplay-Set (rotiert alle ~57 s), Boss-Set.
- `scripts/sfx.gd` (Autoload): SFX-Pool
- `scenes/main.tscn`: SubViewport 640×360 (Nearest-Neighbor, ×3 auf 1080p) + UI-Layer
- `scenes/arena.tscn`: Kamera-Rig, Gitter-Shader, Bullet-System, FX, Gegner, Pickups
- `scripts/bullet_system.gd`: alle Projektile datengetrieben + MultiMesh (statt einer Szene pro Bullet)

## Abweichungen vom GDD

- Bullets laufen über ein einziges MultiMesh-System statt über `player_bullet.tscn`/`enemy_bullet.tscn`, damit Hunderte Bullets flüssig bleiben.
- Glow: Intensität 0.8 wie im GDD, Bloom aber nur 0.08 statt 0.3, sonst wird die ganze Arena milchig und die Bullets verlieren ihre Farbe.
- Die Maus-Projektion rechnet mit der unverwackelten Basis-Kamera, damit Screen-Shake das Schiff nicht zittern lässt.

## Heavies / Mini-Bosse

Jede 5. Welle ist eine Boss-Welle: Ein Heavy kommt mit Vorwarnung von oben, dazu einige Swarmer als Eskorte. Die drei Heavies wechseln sich ab: Welle 5 Dreadnought, 10 Brutmutter, 15 Prisma, dann wieder von vorn (mit mehr HP). Alle folgen demselben Ablauf: Schild, solange ihre Anbauteile leben → Kern verwundbar → unter 40 % HP Kern instabil. Gemeinsame Logik in `scenes/enemies/heavy_base.gd`.

### Dreadnought (orange)

1. **Schildphase:** Der Kern ist geschützt. 4 zerstörbare Geschütztürme feuern gezielte 3er-Salven, versetzt auf jeden 4. Beat. Der Kern selbst feuert langsame Ringe. Das Auto-Aim bevorzugt ungeschützte Ziele.
2. **Kern verwundbar:** Sind alle Türme zerstört, bricht der Schild (Hitstop und Banner). Dann kommen Doppel-Spiralen und gezielte Fächer.
3. **Kern instabil** (unter 40 % HP): Ringe auf jeden 2. Beat, Fächer, Spiralen. Der Boss bewegt sich schneller und pulsiert rot.

### Brutmutter (pink)

Träger mit zwei zerstörbaren Hangars. Die Hangars glühen zwei Beats vor und schicken dann je 3 Mini-Swarmer los (gedeckelt, damit es nicht ausufert), dazwischen kleine gezielte Fächer. Der Kern feuert einen **Lückenvorhang**: einen breiten Fächer nach unten mit einer Lücke genau dort, wo du gerade bist – stehen bleiben oder gezielt in die Lücke ziehen. Danach Blüten-Spiralen; im instabilen Kern startet sie selbst Swarmer.

### Prisma (violett)

Kristallkern mit drei kreisenden Satelliten, die gezielte Salven feuern. Aus den vier Emittern des sich drehenden Kerns kommen **Laser**: zwei Beats dünne Ziellinie, dann acht Beats ein breiter Strahl, der weiter mitdreht – umkreisen statt fliehen. Erst 2 Strahlen, im instabilen Kern 4 (auf Leicht 2), dazu Ringe und Fächer.

Bei der Zerstörung laufen Kettenexplosionen, alle Gegner-Bullets werden zu Punkten, es gibt 5000–6000 Punkte und zwei garantierte Powerups. Phase-Shield-Kontakt richtet an Heavies nur Dauerschaden an und tötet sie nicht sofort.

## Gegner

| Gegner | Ab Welle | Verhalten |
|---|---|---|
| Swarmer (rot) | 1 | Schnelle Kamikaze-Drohne mit begrenztem Wendekreis |
| Spinner (magenta) | 1 | Muster auf den Beat (Ring, Fächer, Spirale, Blume) mit Telegraph |
| Dasher (gelb) | 2 | Zeigt 2 Beats lang eine gestrichelte Ziellinie, sticht dann auf dem Beat bis zur Wand |
| Splitter (violett) | 3 | Träge und zäh, zerfällt beim Tod in 3 Mini-Swarmer |
| Sniper (grün) | 4 | Verfolgt dich träge mit dem Laser, rastet 1 Beat vorher ein und feuert dann eine schnelle 5er-Salve |
| Heavies | 5, 10, 15, … | Dreadnought, Brutmutter, Prisma im Wechsel, siehe oben |

## Handy-Steuerung

Schaltet sich beim ersten Fingertipp ein (echte Mausbewegung schaltet zurück), am PC ändert sich nichts. Code in `scenes/ui/touch_controls.gd`.

- **Steuern:** irgendwo wischen – das Schiff bewegt sich relativ zum Finger mit (Faktor 1,25), der Finger verdeckt es also nicht.
- **Powerups:** zwei runde Buttons unten rechts (Angriff / Schutz) mit Füllstand des Speichers; aus Fingertipps erzeugte Mausklicks zünden nichts.
- **Pause:** Button oben links.
- **Hochformat:** die Webseite zeigt „Handy quer halten“ (HTML-Overlay im Web-Export), eine laufende Runde pausiert.
- Beim ersten Tipp versucht der Browser Vollbild + Querformat-Sperre (je nach Browser erlaubt).

## Ergebnis teilen

Nach dem Game Over kopiert **ERGEBNIS TEILEN** einen Text mit Link in die Zwischenablage, z. B. für WhatsApp:

> 🚀 PULSE DRIFT: 48.230 Punkte bis Welle 12 (Schwer)!
> Schaffst du mehr? 👉 https://dasistdaniel.github.io/pulsedrift/?vs=DAN-48230-12-h

Wer den Link öffnet, sieht im Menü die Herausforderung, die Schwierigkeit ist vorausgewählt, und nach dem Game Over steht dort „DAN GESCHLAGEN!“ oder wie viele Punkte noch fehlen. Code in `scripts/share.gd`. Test: `--share --vs=DAN-30000-9-n`.

## Powerup-Speicher

Powerups werden gesammelt und reihen sich ein: unten links steht LMB (offensiv) über RMB (defensiv), jeweils das nächste groß, die weiteren als kleine Kästchen dahinter. Jeder Klick zündet das vorderste. Pro Seite passen 2 hinein; die Karte **Speicherbank** (Selten, bis 3×) gibt je +1 Platz. Ist der Speicher voll, wird ein eingesammeltes Powerup zu 250 Punkten. Test: `--stack`.

## Legendäre Karten

Sie erscheinen ab Welle 3 im Draft (Gewicht 3,5 gegenüber 60 für „Gewöhnlich“), jede höchstens einmal pro Run. Im Draft leuchten sie golden, dazu kommt eine Fanfare.

| Karte | Effekt |
|---|---|
| Beat Drop | Auf jeden 4. Beat ein Ring aus 16 Projektilen (+1 Durchschlag) |
| Phönix-Kern | Einmal pro Run: Ein tödlicher Treffer lässt dich mit 1 HP überleben, dazu EMP und 3 s Unverwundbarkeit. Im HUD zeigt ein goldenes „PHÖNIX“, dass er bereit ist. |
| Streif-Reaktor | Bullets, die knapp an der Hitbox vorbeifliegen, geben +5 Punkte. Nach 40 Streifern gibt es ein Offensiv-Powerup (Ladeleiste über dem LMB-Slot, nur wenn noch Speicher frei ist). |
| Echo-Drohne | Umkreist das Schiff und feuert mit halber Feuerrate auf den nächsten Gegner |

## Web-Export

- Preset „Web“ in `export_presets.cfg`: single-threaded (läuft ohne COOP/COEP-Header, also auch auf GitHub Pages), Ausgabe nach `build/web/`
- Im Browser rendert Godot mit dem Compatibility-Renderer (WebGL 2). `arena.gd` gleicht dort Glow und Gitterfarben an den Desktop-Look an.
- Schriften liegen eingebettet in `assets/fonts/` (DejaVu, freie Lizenz), da Browser keine System-Schriften bereitstellen.
- Musik liegt als OGG Vorbis vor (ca. 2 MB statt 12 MB als WAV).
- Audio-Kanäle („Music“, „SFX“) stehen fest in `default_bus_layout.tres`. Zur Laufzeit angelegte Kanäle verbindet Godots Web-Audio nicht mit dem Ausgang, das Spiel bliebe dann stumm.
- Shader-Warmup (`scripts/shader_warmup.gd`): WebGL übersetzt Shader erst beim ersten Zeichnen, mitten im Spiel gäbe das Hänger von 100–400 ms. Deshalb wird beim Start hinter einem Ladebildschirm alles einmal gerendert, und Musik und Soundeffekte werden vorab dekodiert.
- Diagnose: Mit `?debug` an der URL schreibt `scripts/perf_monitor.gd` Bildrate, Hänger (mit auslösendem Spielereignis) und Audio-Zustand in die Browser-Konsole. Mit `&noglow`, `&noparticles`, `&nogrid` und `&nohud` lassen sich Effekte zum Eingrenzen abschalten. Das Preset „WebDebug“ hängt zusätzlich einen Audio-Pegelmesser an.

```bash
godot --headless --export-release "Web" build/web/index.html
python3 -m http.server 8060 --directory build/web   # lokal testen: http://localhost:8060
```

Benötigt die Godot-Export-Templates 4.7.2 (Web) unter `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Schwierigkeitsgrade

Ausgewählt wird nach „Spielen“. Die letzte Wahl wird gespeichert, und jede Stufe hat ihre eigene Highscore-Liste.

| Stufe | Regeln |
|---|---|
| Leicht | Gegner feuern ca. 55 % der Bullets (dünnere Ringe, einreihige Fächer, kürzere Salven). Die Hülle wird nach jeder Welle repariert. |
| Normal | Volle Bullet-Dichte. Die Hülle wird nach jeder Welle repariert. |
| Schwer | Volle Bullet-Dichte, keine Reparatur. |
