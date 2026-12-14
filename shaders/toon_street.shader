shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D mask_tex : hint_black;
uniform float use_mask = 1.0;
uniform float skin_on_black = 0.0;

uniform vec4 color_primary : hint_color = vec4(0.0, 0.62, 0.88, 1.0);
uniform vec4 color_accent : hint_color = vec4(1.0, 0.78, 0.24, 1.0);
uniform vec4 color_trim : hint_color = vec4(0.95, 0.96, 0.98, 1.0);
uniform vec4 color_dark : hint_color = vec4(0.08, 0.10, 0.15, 1.0);
uniform vec4 color_skin : hint_color = vec4(0.89, 0.65, 0.51, 1.0);

uniform vec4 shadow_tint : hint_color = vec4(0.40, 0.44, 0.58, 1.0);
uniform vec4 rim_color : hint_color = vec4(0.20, 0.85, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.18;
uniform float rim_threshold : hint_range(0.1, 0.95) = 0.68;
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.10;
uniform float cel_softness : hint_range(0.005, 0.25) = 0.04;

void fragment() {
	if (use_mask > 0.5) {
		vec4 m = texture(mask_tex, UV);
		float w_sum = clamp(m.r + m.g + m.b, 0.0, 1.0);
		float w_rem = max(0.0, 1.0 - w_sum);
		vec3 base_rem = mix(color_dark.rgb, color_skin.rgb, skin_on_black);
		ALBEDO = (m.r * color_primary.rgb + m.g * color_accent.rgb + m.b * color_trim.rgb + w_rem * base_rem) * 0.82;
	} else {
		ALBEDO = color_primary.rgb * 0.82;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float cel = smoothstep(cel_threshold - cel_softness, cel_threshold + cel_softness, ndotl);
	vec3 band = mix(shadow_tint.rgb * 0.52, vec3(0.74), cel);
	float fresnel = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	float rim = smoothstep(rim_threshold, rim_threshold + 0.08, fresnel) * rim_strength * max(ndotl * 0.5 + 0.5, 0.20);
	vec3 contrib = ALBEDO * min(LIGHT_COLOR, vec3(1.05)) * ATTENUATION * band + rim_color.rgb * rim;
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + contrib, vec3(0.98));
}
