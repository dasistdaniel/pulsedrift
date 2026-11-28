// Einfarbig leuchtend (HDR > 1 für Bloom), z. B. Hitbox-Kern, Laserstrahl.
shader_type spatial;
render_mode unshaded, shadows_disabled;

instance uniform vec4 glow_color = vec4(1.0, 1.0, 1.0, 3.0); // rgb + Helligkeit in a

void fragment() {
	ALBEDO = glow_color.rgb * glow_color.a;
}
