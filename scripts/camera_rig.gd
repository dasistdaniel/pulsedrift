extends Node3D
## Orthografische Top-Down-Kamera mit Trauma-Screen-Shake (FastNoiseLite) und Beat-Zoom.

const BASE_SIZE := 18.0
const MAX_OFFSET := 0.7
const BEAT_ZOOM := 0.015   # 1,5 % auf der Bassdrum

@onready var cam: Camera3D = $Camera3D

var trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = BASE_SIZE
	cam.position = Vector3(0, 30, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.near = 1.0
	cam.far = 60.0
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.9
	_noise.seed = 135


func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount * Settings.shake)


func _process(delta: float) -> void:
	_t += delta * 30.0
	trauma = maxf(0.0, trauma - delta * 1.8)
	var s := trauma * trauma
	cam.h_offset = MAX_OFFSET * s * _noise.get_noise_2d(_t, 0.0)
	cam.v_offset = MAX_OFFSET * s * _noise.get_noise_2d(0.0, _t)
	cam.size = BASE_SIZE * (1.0 - BEAT_ZOOM * BeatSync.pulse)
