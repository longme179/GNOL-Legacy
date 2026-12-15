shader_type canvas_item;
// GNOL Legacy v4.0 — Pure 2D 3-channel RGB dye-remapping + hit-flash shader for PaperDoll2D.

uniform vec4 primary_color : source_color = vec4(0.23, 0.36, 0.55, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.85, 0.70, 0.42, 1.0);
uniform vec4 accent_color : source_color = vec4(0.78, 0.29, 0.19, 1.0);
uniform float dye_strength : hint_range(0.0, 1.0) = 1.0;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 rgb = tex.rgb;
	if (dye_strength > 0.01) {
		float r_dom = tex.r - max(tex.g, tex.b);
		float g_dom = tex.g - max(tex.r, tex.b);
		float b_dom = tex.b - max(tex.r, tex.g);
		vec3 remapped = rgb;
		if (r_dom > 0.14) {
			remapped = primary_color.rgb * (0.45 + 0.75 * tex.r);
		} else if (g_dom > 0.14) {
			remapped = secondary_color.rgb * (0.45 + 0.75 * tex.g);
		} else if (b_dom > 0.14) {
			remapped = accent_color.rgb * (0.45 + 0.75 * tex.b);
		}
		rgb = mix(rgb, remapped, dye_strength);
	}
	rgb += accent_color.rgb * glow_strength * 0.22;
	rgb = mix(rgb, vec3(1.0, 1.0, 1.0), hit_flash);
	COLOR = vec4(rgb, tex.a) * v_modulate;
}
