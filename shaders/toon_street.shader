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

uniform vec4 shadow_tint : hint_color = vec4(0.52, 0.60, 0.76, 1.0);
uniform vec4 rim_color : hint_color = vec4(1.0, 0.86, 0.56, 1.0);
uniform vec4 stage_tint : hint_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float stage_exposure : hint_range(0.3, 1.5) = 0.96;
uniform float shadow_floor : hint_range(0.0, 0.85) = 0.40;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.24;
uniform float rim_threshold : hint_range(0.1, 0.95) = 0.64;
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.04;
uniform float cel_softness : hint_range(0.005, 0.25) = 0.065;

void fragment() {
	vec3 base_col;
	if (use_mask > 0.5) {
		vec4 m = texture(mask_tex, UV);
		float w_sum = clamp(m.r + m.g + m.b, 0.0, 1.0);
		float w_rem = max(0.0, 1.0 - w_sum);
		vec3 base_rem = mix(color_dark.rgb, color_skin.rgb, skin_on_black);
		base_col = m.r * color_primary.rgb + m.g * color_accent.rgb + m.b * color_trim.rgb + w_rem * base_rem;
	} else {
		base_col = color_primary.rgb;
	}
	vec3 tinted = clamp(base_col * 0.90 * stage_tint.rgb, vec3(0.0), vec3(1.0));
	ALBEDO = tinted;
	// Sombra toon luminosa teñida con el color ambiente del escenario (evita sombras negras sin sobreexponer la piel)
	EMISSION = tinted * shadow_tint.rgb * shadow_floor;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float cel = smoothstep(cel_threshold - cel_softness, cel_threshold + cel_softness, ndotl);
	float wrap_fill = clamp((ndotl + 0.25) / 1.25, 0.0, 1.0) * 0.12;
	vec3 lcol = min(LIGHT_COLOR, vec3(1.08));
	vec3 diffuse_term = ALBEDO * lcol * ATTENUATION * (cel * 0.68 + wrap_fill) * stage_exposure;

	float fresnel = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	float rim = smoothstep(rim_threshold, rim_threshold + 0.09, fresnel) * rim_strength * smoothstep(-0.08, 0.38, ndotl);
	vec3 rim_term = mix(lcol, rim_color.rgb, 0.45) * rim * ATTENUATION * 0.72;

	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + diffuse_term + rim_term, ALBEDO * 0.80 + vec3(0.06));
}
