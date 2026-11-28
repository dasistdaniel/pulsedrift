// Universeller Ring: Spawn-Marker, Telegraph, EMP-Welle, Schockwellen. Parameter pro Instanz.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform vec4 ring_color = vec4(1.0, 1.0, 1.0, 2.0); // rgb + Helligkeit in a
instance uniform float alpha = 1.0;
instance uniform float thickness = 0.08;
instance uniform float fill = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float fw = fwidth(d);
	float r = 1.0 - smoothstep(thickness - fw, thickness + fw, abs(d - (1.0 - thickness)));
	float inside = 1.0 - smoothstep(1.0 - fw, 1.0, d);
	ALBEDO = ring_color.rgb * ring_color.a;
	ALPHA = clamp((r + fill * inside * 0.3) * alpha, 0.0, 1.0);
}
