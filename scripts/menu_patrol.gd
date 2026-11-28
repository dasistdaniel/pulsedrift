extends Node3D
## Dekorative Gegner-Patrouille im Hauptmenü: Swarmer-Trupp in Formation, ab und zu ein
## durchstechender Dasher, ein treibender Spinner und ein Splitter. Rein optisch – sie
## schießen nicht, sind keine "enemies" und verschwinden beim Spielstart.

const MODELS := {
	"swarmer": preload("res://assets/models/swarmer.glb"),
	"dasher": preload("res://assets/models/dasher.glb"),
	"spinner": preload("res://assets/models/spinner.glb"),
	"splitter": preload("res://assets/models/splitter.glb"),
}
const TRAIL_COLORS := {"swarmer": Color(1.0, 0.3, 0.15), "dasher": Color(1.0, 0.82, 0.15), "splitter": Color(0.75, 0.3, 1.0)}

var fx: Node3D
var _t := 0.0
var _squad: Array = []          # [Node3D] Anführer + Folger
var _history: Array = []        # Positionen des Anführers (für die Formation)
var _spinner: Node3D
var _splitter: Node3D
var _dasher: Node3D
var _dash_dir := Vector3.ZERO
var _dash_wait := 3.0


func _ready() -> void:
	for i in 4:
		_squad.append(_ship("swarmer", 1.25 if i == 0 else 1.0))
	_spinner = _ship("spinner", 1.0, false)
	_splitter = _ship("splitter", 1.25)
	_dasher = _ship("dasher", 1.2)
	_dasher.visible = false
	_spinner.position = Vector3(10, -0.3, 5)


func _ship(kind: String, scale_f: float, trail := true) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	root.add_child(pivot)
	var m: Node3D = MODELS[kind].instantiate()
	m.name = "Model"
	m.scale = Vector3.ONE * scale_f
	pivot.add_child(m)
	if trail and fx:
		var tr: GPUParticles3D = fx.make_trail(TRAIL_COLORS[kind])
		tr.amount = 20
		pivot.add_child(tr)
		tr.position = Vector3(0, 0.05, 0.35)
	return root


func _face(ship: Node3D, vel: Vector3, delta: float) -> void:
	if vel.length() < 0.05:
		return
	var pivot: Node3D = ship.get_node("Pivot")
	var target := atan2(-vel.x, -vel.z)
	var before := pivot.rotation.y
	pivot.rotation.y = lerp_angle(pivot.rotation.y, target, 1.0 - exp(-6.0 * delta))
	var turn := wrapf(pivot.rotation.y - before, -PI, PI) / maxf(delta, 0.001)
	var model: Node3D = pivot.get_node("Model")
	model.rotation.z = lerpf(model.rotation.z, clampf(-turn * 0.3, -0.7, 0.7), 1.0 - exp(-6.0 * delta))


func _process(delta: float) -> void:
	_t += delta
	# Swarmer-Trupp: Anführer auf einer weiten Lissajous-Bahn, die anderen folgen versetzt
	var leader: Node3D = _squad[0]
	var lp := Vector3(sin(_t * 0.23) * 13.0, 0, sin(_t * 0.37 + 1.0) * 7.0)
	var lv := (lp - leader.position) / maxf(delta, 0.001)
	leader.position = lp
	_face(leader, lv, delta)
	_history.push_front(lp)
	if _history.size() > 120:
		_history.pop_back()
	for i in range(1, _squad.size()):
		var idx := mini(i * 14, _history.size() - 1)
		var s: Node3D = _squad[i]
		var side := Vector3(0.6 if i % 2 else -0.6, 0, 0)
		var target: Vector3 = _history[idx] + side
		var v := (target - s.position) / maxf(delta, 0.001)
		s.position = s.position.lerp(target, 1.0 - exp(-10.0 * delta))
		_face(s, v, delta)

	# Spinner treibt langsam und dreht sich
	_spinner.position = Vector3(9.0 + sin(_t * 0.11) * 3.0, -0.3, 4.5 + cos(_t * 0.09) * 2.0)
	_spinner.get_node("Pivot/Model").rotation.y += delta * 0.4
	_spinner.get_node("Pivot/Model").scale = Vector3.ONE * (1.0 + 0.05 * BeatSync.pulse)

	# Splitter wandert gemächlich
	var sp := Vector3(-9.0 + sin(_t * 0.17) * 4.0, 0, -4.0 + sin(_t * 0.29) * 3.0)
	var sv := (sp - _splitter.position) / maxf(delta, 0.001)
	_splitter.position = sp
	_face(_splitter, sv, delta)
	_splitter.get_node("Pivot/Model").rotation.y += delta * 1.5

	# Dasher sticht ab und zu quer durchs Bild
	if _dasher.visible:
		_dasher.position += _dash_dir * 18.0 * delta
		if absf(_dasher.position.x) > 20.0 or absf(_dasher.position.z) > 12.0:
			_dasher.visible = false
			_dash_wait = randf_range(4.0, 8.0)
	else:
		_dash_wait -= delta
		if _dash_wait <= 0.0:
			var from := Vector3(-19.0 if randf() < 0.5 else 19.0, 0, randf_range(-6.0, 6.0))
			var to := Vector3(-from.x, 0, randf_range(-6.0, 6.0))
			_dash_dir = (to - from).normalized()
			_dasher.position = from
			_dasher.get_node("Pivot").rotation.y = atan2(-_dash_dir.x, -_dash_dir.z)
			_dasher.visible = true
