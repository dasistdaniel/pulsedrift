// Spieler-Bullet: längliches Neon-Projektil.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float energy = 2.6;

void fragment() {
	float dx = abs(UV.x - 0.5) * 2.0;
	float dy = abs(UV.y - 0.5) * 2.0;
	if (dx > 1.0 - dy * dy * 0.6) discard;
	ALBEDO = mix(vec3(2.6), COLOR.rgb * energy, smoothstep(0.25, 0.7, dx));
}
