// Quadratische Pixel-Partikel (flach, Kamera schaut senkrecht von oben), additiv.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float energy = 2.2;

void fragment() {
	ALBEDO = COLOR.rgb * energy;
	ALPHA = clamp(COLOR.a, 0.0, 1.0);
}
