// Arena-Boden: dunkles Gitter, pulsiert auf jeden Beat, Beat-Welle vom Zentrum, Glow um den Spieler.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float pulse = 0.0;
uniform float beat_phase = 0.0;
uniform vec3 player_pos = vec3(0.0);
uniform vec2 wall = vec2(16.0, 9.0);
uniform vec3 base_col = vec3(0.012, 0.01, 0.03);
uniform vec3 line_col = vec3(0.12, 0.2, 0.55);
uniform vec3 wall_col = vec3(1.4, 0.2, 1.1);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float gridline(vec2 p, float spacing) {
	vec2 g = abs(fract(p / spacing - 0.5) - 0.5) * spacing;
	vec2 l = 1.0 - smoothstep(vec2(0.0), fwidth(p), g);
	return max(l.x, l.y);
}

void fragment() {
	vec2 p = wpos.xz;
	float minor = gridline(p, 1.0);
	float major = gridline(p, 4.0);
	float near = exp(-length(p - player_pos.xz) * 0.4);
	float ring = exp(-abs(length(p) - beat_phase * 24.0) * 1.5) * (1.0 - beat_phase);
	float inten = 0.14 + pulse * 0.45 + near * 0.6 + ring * 0.35;
	vec3 col = base_col + line_col * (minor * 0.45 + major * 1.3) * inten;
	vec2 q = abs(p) - wall;
	float wd = max(q.x, q.y);
	float wl = 1.0 - smoothstep(0.0, fwidth(p.x) * 1.5, abs(wd));
	col *= wd > 0.0 ? 0.35 : 1.0;
	col += wall_col * wl * (0.6 + pulse * 0.9);
	ALBEDO = col;
}
