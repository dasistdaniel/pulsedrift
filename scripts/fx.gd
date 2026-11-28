extends Node3D
class_name Fx
## Effekt-Fabrik: Pixel-Partikel (GPUParticles3D), Schockwellen-Ringe, Funken.

const PARTICLE_SHADER := preload("res://shaders/particle.gdshader")
const RING_SHADER := preload("res://shaders/ring.gdshader")
const LINE_SHADER := preload("res://shaders/line.gdshader")
const FX_Y := 0.45

var _quad: PlaneMesh
var _ring_mesh: PlaneMesh
var _line_mesh: PlaneMesh
var _proc_cache := {}


func _ready() -> void:
	var qm := ShaderMaterial.new()
	qm.shader = PARTICLE_SHADER
	_quad = PlaneMesh.new()
	_quad.size = Vector2(0.11, 0.11)
	_quad.material = qm
	var rm := ShaderMaterial.new()
	rm.shader = RING_SHADER
	_ring_mesh = PlaneMesh.new()
	_ring_mesh.size = Vector2(2, 2)
	_ring_mesh.material = rm
	var lm := ShaderMaterial.new()
	lm.shader = LINE_SHADER
	_line_mesh = PlaneMesh.new()
	_line_mesh.size = Vector2(1, 1)
	_line_mesh.material = lm


func _proc_mat(key: String, color: Color, vmin: float, vmax: float, damping: float, smin: float, smax: float) -> ParticleProcessMaterial:
	var k := "%s|%s" % [key, color.to_html()]
	if _proc_cache.has(k):
		return _proc_cache[k]
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(1, 0, 0)
	m.spread = 180.0
	m.flatness = 1.0
	m.gravity = Vector3.ZERO
	m.initial_velocity_min = vmin
	m.initial_velocity_max = vmax
	m.damping_min = damping
	m.damping_max = damping * 1.4
	m.scale_min = smin
	m.scale_max = smax
	m.color = color
	var g := Gradient.new()
	g.set_color(0, Color(1.6, 1.6, 1.6, 1.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.35, Color(1, 1, 1, 0.9))
	var gt := GradientTexture1D.new()
	gt.use_hdr = true
	gt.gradient = g
	m.color_ramp = gt
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0.35))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	_proc_cache[k] = m
	return m


func _burst(pos: Vector3, mat: ParticleProcessMaterial, amount: int, life: float, emit_radius := 0.0) -> void:
	if has_meta("disabled"):
		return
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.4
	p.local_coords = false
	p.process_material = mat
	p.draw_pass_1 = _quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 4, 24))
	if emit_radius > 0.0:
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		mat.emission_sphere_radius = emit_radius
	add_child(p)
	p.global_position = Vector3(pos.x, FX_Y, pos.z)
	p.emitting = true
	get_tree().create_timer(life + 0.4, false).timeout.connect(p.queue_free)


func explosion(pos: Vector3, color: Color, big := false) -> void:
	if big:
		_burst(pos, _proc_mat("big_spark", color, 5.0, 15.0, 7.0, 1.2, 3.0), 70, 0.7, 0.5)
		_burst(pos, _proc_mat("big_debris", color.darkened(0.3), 2.0, 6.0, 3.0, 2.5, 4.5), 18, 1.0, 0.6)
		_burst(pos, _proc_mat("big_white", Color(1, 1, 1), 8.0, 18.0, 9.0, 0.8, 1.6), 30, 0.35)
		ring(pos, color, 2.2, 0.4, 6.5, 0.5, 0.04)
		ring(pos, Color(1, 1, 1), 2.0, 0.2, 2.2, 0.2, 0.3, 0.5)
	else:
		_burst(pos, _proc_mat("spark", color, 3.0, 10.0, 8.0, 1.0, 2.2), 24, 0.45)
		_burst(pos, _proc_mat("white", Color(1, 1, 1), 5.0, 11.0, 10.0, 0.7, 1.3), 8, 0.25)
		ring(pos, color, 1.6, 0.2, 1.1, 0.18, 0.18, 0.5)


func spark(pos: Vector3, color: Color, amount := 5) -> void:
	_burst(pos, _proc_mat("hit", color, 2.5, 7.0, 10.0, 0.6, 1.2), amount, 0.2)


## Expandierender, ausblendender Ring (Schockwelle). Gibt die Mesh-Instanz zurück.
func ring(pos: Vector3, color: Color, energy: float, from_scale: float, to_scale: float, duration: float, thickness := 0.06, fill := 0.0) -> MeshInstance3D:
	var mi := make_ring(color, energy, thickness, fill)
	add_child(mi)
	mi.global_position = Vector3(pos.x, FX_Y - 0.1, pos.z)
	mi.scale = Vector3.ONE * from_scale
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * to_scale, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a): mi.set_instance_shader_parameter("alpha", a), 1.0, 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	return mi


## Statischer Ring für Marker/Telegraphs (Radius 1 m bei scale 1).
func make_ring(color: Color, energy := 2.0, thickness := 0.08, fill := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("ring_color", Color(color.r, color.g, color.b, energy))
	mi.set_instance_shader_parameter("thickness", thickness)
	mi.set_instance_shader_parameter("fill", fill)
	mi.set_instance_shader_parameter("alpha", 1.0)
	return mi


## Dauerhafter Triebwerksschweif.
func make_trail(color: Color) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 0, 1)
	m.spread = 12.0
	m.flatness = 1.0
	m.gravity = Vector3.ZERO
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 4.0
	m.damping_min = 2.0
	m.damping_max = 4.0
	m.scale_min = 0.8
	m.scale_max = 1.6
	m.color = color
	var g := Gradient.new()
	g.set_color(0, Color(1.5, 1.5, 1.5, 1.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.use_hdr = true
	gt.gradient = g
	m.color_ramp = gt
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.35
	p.local_coords = false
	p.process_material = m
	p.draw_pass_1 = _quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 4, 80))
	return p


## Telegraph-Linie (z. B. Dash-Bahn, Laser). Wird unter FX gehängt; Aufrufer gibt sie selbst frei.
func make_line(color: Color, energy := 2.0, dashed := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _line_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("line_color", Color(color.r, color.g, color.b, energy))
	mi.set_instance_shader_parameter("alpha", 1.0)
	mi.set_instance_shader_parameter("dash", 1.0 if dashed else 0.0)
	add_child(mi)
	return mi


func set_line(mi: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var d := to - from
	d.y = 0.0
	var length := maxf(d.length(), 0.01)
	var basis := Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis.from_scale(Vector3(width, 1.0, length))
	mi.global_transform = Transform3D(basis, Vector3((from.x + to.x) * 0.5, FX_Y - 0.2, (from.z + to.z) * 0.5))


## Schnittpunkt eines Strahls mit dem Arena-Rand (für Linien bis zur Wand).
static func ray_to_wall(from: Vector3, dir: Vector3, wall := Vector2(16.0, 9.0)) -> Vector3:
	var t := INF
	if absf(dir.x) > 0.0001:
		t = minf(t, ((wall.x if dir.x > 0 else -wall.x) - from.x) / dir.x)
	if absf(dir.z) > 0.0001:
		t = minf(t, ((wall.y if dir.z > 0 else -wall.y) - from.z) / dir.z)
	return from + dir * maxf(t, 0.0)
