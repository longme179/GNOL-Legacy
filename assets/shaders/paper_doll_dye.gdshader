shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;

// GNOL Legacy — Paper-Doll 3-Channel Palette-Swap & Material Finish Shader
// Compatible with Godot 4.3+ gl_compatibility (HTML5 Single-Threaded & Desktop).
// See docs/04_SPRITE_SHADER_CONTRACT.md for the mask authoring contract.

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform bool enable_dye = true;
uniform vec4 dye_primary : source_color = vec4(0.22, 0.36, 0.62, 1.0);
uniform vec4 dye_secondary : source_color = vec4(0.76, 0.62, 0.34, 1.0);
uniform vec4 dye_accent : source_color = vec4(0.88, 0.34, 0.28, 1.0);
uniform float metallic_finish : hint_range(0.0, 1.0) = 0.08;
uniform float roughness_finish : hint_range(0.0, 1.0) = 0.82;
uniform float glow_strength : hint_range(0.0, 4.0) = 0.0;

const float ALPHA_CUTOFF = 0.5;
const float MIN_MASK_LUMA = 0.04;
const float DOMINANCE_RATIO = 0.30;
const float MIDTONE_REF_SRGB = 0.7843137; // 200.0 / 255.0 mid-tone mask ramp anchor

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	if (tex.a < ALPHA_CUTOFF) {
		discard;
	}

	vec3 final_rgb = tex.rgb;
	bool is_dyed_pixel = false;
	bool is_accent_pixel = false;

	if (enable_dye) {
		float r = tex.r;
		float g = tex.g;
		float b = tex.b;

		float max_c = max(r, max(g, b));
		float min_c = min(r, min(g, b));
		float second_c = (r + g + b) - max_c - min_c;

		// Pure R, G, or B mask pixels have strong channel dominance, while
		// dark outlines, warm skin tones, wood, and neutral metals stay untouched.
		if (max_c > MIN_MASK_LUMA && second_c < max_c * DOMINANCE_RATIO) {
			is_dyed_pixel = true;
			float perceptual_val = pow(max_c, 0.454545);
			float shade = clamp(perceptual_val / MIDTONE_REF_SRGB, 0.32, 1.35);
			float linear_shade = shade * shade;

			vec3 target_rgb = dye_primary.rgb;
			if (g >= r && g >= b) {
				target_rgb = dye_secondary.rgb;
			} else if (b >= r && b >= g) {
				target_rgb = dye_accent.rgb;
				is_accent_pixel = true;
			}
			final_rgb = clamp(target_rgb * linear_shade, vec3(0.0), vec3(1.0));
		}
	}

	ALBEDO = final_rgb;
	ALPHA = 1.0;

	// Apply material finish only to dyed cloth/armor/relic pixels; keep skin & outline matte.
	METALLIC = is_dyed_pixel ? metallic_finish : 0.0;
	ROUGHNESS = is_dyed_pixel ? roughness_finish : 0.92;

	if (is_dyed_pixel && glow_strength > 0.0) {
		float glow_mask = is_accent_pixel ? 1.0 : 0.22;
		float celestial_shimmer = (is_accent_pixel && glow_strength >= 0.55) ? (0.85 + 0.15 * sin(TIME * 2.4 + UV.y * 8.0)) : 1.0;
		EMISSION = final_rgb * (glow_strength * glow_mask * celestial_shimmer);
	} else {
		EMISSION = vec3(0.0);
	}
}
