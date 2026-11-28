// Ziellinie / Laser-Telegraph. Optional gestrichelt und laufend (dash = 1).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform vec4 line_color = vec4(1.0, 1.0, 1.0, 2.0); // rgb + Helligkeit in a
instance uniform float alpha = 1.0;
instance uniform float dash = 0.0;

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float a = 1.0 - smoothstep(0.35, 1.0, across);
	if (dash > 0.5) {
		a *= step(0.45, fract(UV.y * 30.0 - TIME * 5.0));
	}
	ALBEDO = line_color.rgb * line_color.a;
	ALPHA = clamp(a * alpha, 0.0, 1.0);
}
