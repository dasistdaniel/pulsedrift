// Gegner-Bullet: flache Scheibe, weißer Kern + Neon-Rand. Farbe kommt aus der MultiMesh-Instanzfarbe.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float energy = 1.7;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0) discard;
	vec3 core = vec3(1.0, 0.95, 1.0) * 1.9;
	ALBEDO = mix(core, COLOR.rgb * energy, smoothstep(0.3, 0.5, d));
}
