extends Node
## Shader-Warmup für den Compatibility-Renderer (Web/WebGL 2): WebGL übersetzt Shader erst beim
## ersten Zeichnen, was mitten im Spiel 100–400 ms Hänger erzeugt (erste Explosion, erster
## Gegner …). Beim Start wird deshalb hinter einem Ladebildschirm alles einmal gerendert.

signal finished

const MODELS := [
	"res://assets/models/player_ship.glb", "res://assets/models/swarmer.glb",
	"res://assets/models/spinner.glb", "res://assets/models/dasher.glb",
	"res://assets/models/sniper.glb", "res://assets/models/splitter.glb",
	"res://assets/models/heavy_hull.glb", "res://assets/models/heavy_turret.glb",
	"res://assets/models/carrier_hull.glb", "res://assets/models/carrier_bay.glb",
	"res://assets/models/warden_core.glb", "res://assets/models/warden_node.glb",
	"res://assets/models/capsule_offense.glb", "res://assets/models/capsule_defense.glb",
]
const FRAMES := 6


func run(arena: Node3D, cover_parent: Node) -> void:
	# Ladebildschirm über allem
	var layer := CanvasLayer.new()
	layer.layer = 100
	cover_parent.add_child(layer)
	var cover := ColorRect.new()
	cover.color = Color(0.01, 0.008, 0.025)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	var label := Label.new()
	label.text = "LADE …"
	label.theme = UiTheme.theme()
	label.add_theme_font_size_override("font_size", 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(label)

	# UI unter dem Ladebildschirm einmal zeichnen: alle Schriftgrößen (Glyphen-Cache) und
	# die Karten-Styles mit Schatten (eigene Canvas-Shader-Variante).
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 99
	cover_parent.add_child(ui_layer)
	var ui := Control.new()
	ui.theme = UiTheme.theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(ui)
	var glyphs := "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ abcdefghijklmnopqrstuvwxyzäöüß 0123456789 %+-·—→!?.,:/[]()★✦⋔≫⟲➶▲◎✚◉⚡✺♛≈◈◆×☰✓»«"
	var sizes := [16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 38, 40, 44, 48, 56, 96, 110, 150]
	for sz in range(72, 83):
		sizes.append(sz)
	var y := 0.0
	for sz in sizes:
		var l := Label.new()
		l.text = glyphs
		l.add_theme_font_size_override("font_size", sz)
		l.position = Vector2(0, y)
		ui.add_child(l)
		y += 8.0
	for rarity in 4:
		var panel := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.1)
		sb.border_color = Cards.RARITY_COLORS[rarity]
		sb.set_border_width_all(5)
		sb.shadow_color = Color(1, 0.8, 0.2, 0.35)
		sb.shadow_size = 12 + rarity * 6
		panel.add_theme_stylebox_override("panel", sb)
		panel.position = Vector2(100 + rarity * 420, 300)
		panel.size = Vector2(400, 520)
		ui.add_child(panel)
	var btn := Button.new()
	btn.text = "WARMUP"
	btn.position = Vector2(100, 900)
	ui.add_child(btn)

	# Audio vorab dekodieren: Im Browser (Sample-Modus) wird jeder Sound beim ersten Abspielen
	# komplett dekodiert – bei Musik-Tracks dauert das spürbar.
	var streams: Array = BeatSync._streams.values() + Sfx._streams.values() + [Sfx._beam.stream]
	for st in streams:
		if st and not AudioServer.is_stream_registered_as_sample(st):
			AudioServer.register_stream_as_sample(st)

	var root := Node3D.new()
	arena.add_child(root)
	var fx = arena.fx
	var overlay := StandardMaterial3D.new()  # wie der Treffer-Flash der Gegner
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	overlay.albedo_color = Color(1, 1, 1, 0.5)

	var x := -12.0
	for path in MODELS:
		var m: Node3D = load(path).instantiate()
		root.add_child(m)
		m.position = Vector3(x, 0, 0)
		x += 2.6
		var copy: Node3D = load(path).instantiate()  # zweite Instanz mit Treffer-Overlay
		root.add_child(copy)
		copy.position = Vector3(x - 1.3, 0, 3)
		for mi in copy.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = overlay

	# Effekte, Ringe, Linien, Bullets, Laser, Schild
	fx.explosion(Vector3(-6, 0, -4), Color(1, 0.3, 0.2), false)
	fx.explosion(Vector3(6, 0, -4), Color(1, 0.2, 0.8), true)
	fx.spark(Vector3(0, 0, -4), Color(1, 1, 1))
	fx.ring(Vector3(0, 0, 4), Color(0.2, 0.9, 1), 2.0, 0.5, 2.0, 0.3, 0.1, 0.5)
	var line: MeshInstance3D = fx.make_line(Color(1, 0.8, 0.2), 2.0, true)
	fx.set_line(line, Vector3(-8, 0, 6), Vector3(8, 0, 6), 0.2)
	var line2: MeshInstance3D = fx.make_line(Color(0.3, 1, 0.45), 2.0, false)
	fx.set_line(line2, Vector3(-8, 0, 7), Vector3(8, 0, 7), 0.2)
	for i in 4:
		arena.bullets.spawn_enemy(Vector3(-3 + i, 0, 2), Vector3.ZERO, Color(1, 0.2, 0.75))
		arena.bullets.spawn_player(Vector3(-3 + i, 0, -2), Vector3(0, 0, -0.01), 0.0, 0, 0)
	var player = arena.player
	player._beam.visible = true
	player._shield.visible = true

	for i in FRAMES:
		await RenderingServer.frame_post_draw

	player._beam.visible = false
	player._shield.visible = false
	arena.bullets.clear_all()
	line.queue_free()
	line2.queue_free()
	root.queue_free()
	ui_layer.queue_free()
	# Effekte ausblenden lassen, dann Ladebildschirm weg
	var tw := cover.create_tween().set_parallel(true)
	tw.tween_property(cover, "modulate:a", 0.0, 0.35).set_delay(0.15)
	tw.tween_property(label, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(layer.queue_free)
	finished.emit()
