shader_type canvas_item;
// GNOL Legacy v4.0 — Pure 2D white hit-flash shader for enemies and bosses.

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
	vec3 rgb = mix(tex.rgb, vec3(1.0, 1.0, 1.0), hit_flash);
	COLOR = vec4(rgb, tex.a) * v_modulate;
}
