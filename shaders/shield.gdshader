// Phase-Shield-Blase mit Fresnel-Rand.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 col = vec3(0.2, 0.9, 1.0);
uniform float energy = 2.0;
uniform float alpha = 1.0;

void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float bands = 0.5 + 0.5 * sin(TIME * 18.0 + UV.y * 40.0);
	ALBEDO = col * energy;
	ALPHA = clamp((f * 0.9 + 0.08 + bands * 0.06) * alpha, 0.0, 1.0);
}
