shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ripple_speed : hint_range(0.0, 4.0) = 1.0;
uniform float ripple_amp : hint_range(0.0, 0.25) = 0.04;
uniform float texel_grid : hint_range(8.0, 128.0) = 32.0;
uniform float shock_pulse : hint_range(0.0, 2.0) = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Periods divide Godot's 3600s TIME rollover cleanly (4.0s and 6.0s at speed 1.0).
	float t_fast = TIME * ripple_speed * 1.5707963;
	float t_slow = TIME * ripple_speed * 1.0471975;

	float wave_a = sin(world_pos.x * 4.5 + world_pos.z * 2.5 + t_fast);
	float wave_b = cos(world_pos.z * 5.0 - world_pos.x * 2.0 + t_slow);
	float wave = (wave_a + wave_b) * 0.5;

	vec2 uv_shift = vec2(wave_a * ripple_amp, wave_b * ripple_amp * 0.75);
	vec2 snapped_uv = (floor((UV + uv_shift) * texel_grid) + 0.5) / texel_grid;
	vec3 tex_rgb = texture(albedo_texture, snapped_uv).rgb;

	float crest = step(0.65, wave);
	vec3 water_rgb = tex_rgb * tint_color.rgb + vec3(0.10, 0.14, 0.16) * crest;

	ALBEDO = water_rgb;
	ROUGHNESS = 0.22;
	METALLIC = 0.08;
	SPECULAR = 0.55;
	EMISSION = vec3(0.28, 0.86, 0.96) * (shock_pulse * (0.45 + 0.55 * crest));
}
