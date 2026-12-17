shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Versión en un solo pase (unshaded) de toon_street.shader para los luchadores en FightArena.
// Evita que GLES2 haga 6-7 pases de skinning esquelético y dibujo por cada luz del escenario.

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

// Ambiente y niebla del recinto
uniform vec4 bk_ambient_col = vec4(0.20, 0.30, 0.48, 0.22);
uniform vec4 bk_sky_col = vec4(0.10, 0.16, 0.26, 0.0);
uniform vec4 bk_ground_col = vec4(0.08, 0.11, 0.16, 1.0);
uniform vec4 bk_fog_color = vec4(0.04, 0.065, 0.12, 1.0);
uniform vec4 bk_fog_params = vec4(9.0, 26.0, 1.25, 0.0);

// 2 luces direccionales estáticas
uniform vec3 bk_dir0_l = vec3(0.0, 1.0, 0.0);
uniform vec4 bk_dir0_col = vec4(0.0);
uniform vec3 bk_dir1_l = vec3(0.0, 1.0, 0.0);
uniform vec4 bk_dir1_col = vec4(0.0);

// 4 luces omni estáticas
uniform vec3 bk_omni0_pos = vec3(0.0);
uniform vec4 bk_omni0_col = vec4(0.0);
uniform vec2 bk_omni0_par = vec2(1.0, 1.0);

uniform vec3 bk_omni1_pos = vec3(0.0);
uniform vec4 bk_omni1_col = vec4(0.0);
uniform vec2 bk_omni1_par = vec2(1.0, 1.0);

uniform vec3 bk_omni2_pos = vec3(0.0);
uniform vec4 bk_omni2_col = vec4(0.0);
uniform vec2 bk_omni2_par = vec2(1.0, 1.0);

uniform vec3 bk_omni3_pos = vec3(0.0);
uniform vec4 bk_omni3_col = vec4(0.0);
uniform vec2 bk_omni3_par = vec2(1.0, 1.0);

// 1 luz omni dinámica para destello de impacto
uniform vec3 bk_dyn_pos = vec3(0.0);
uniform vec4 bk_dyn_col = vec4(0.0);
uniform vec2 bk_dyn_par = vec2(4.2, 1.6);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 eval_fighter_light(vec3 n, vec3 l, vec3 light_color, float att, vec3 alb, vec3 max_l, float rim_base) {
	float ndotl = dot(n, l);
	float cel = smoothstep(cel_threshold - cel_softness, cel_threshold + cel_softness, ndotl);
	float wrap_fill = clamp((ndotl + 0.25) / 1.25, 0.0, 1.0) * 0.12;
	vec3 lcol = min(light_color, vec3(1.08));
	vec3 diffuse_term = alb * lcol * att * (cel * 0.68 + wrap_fill) * stage_exposure;

	float rim = rim_base * smoothstep(-0.08, 0.38, ndotl);
	vec3 rim_term = mix(lcol, rim_color.rgb, 0.45) * rim * att * 0.72;

	return min(diffuse_term + rim_term, max_l);
}

vec3 eval_fighter_omni(vec3 n, vec3 pos, vec4 col, vec2 par, vec3 alb, vec3 max_l, float rim_base) {
	if (col.a < 0.01) {
		return vec3(0.0);
	}
	vec3 lv = pos - v_world_pos;
	float d = length(lv);
	if (d >= par.x) {
		return vec3(0.0);
	}
	float att = pow(1.0 - d / par.x, par.y);
	return eval_fighter_light(n, lv / max(d, 0.0001), col.rgb, att, alb, max_l, rim_base);
}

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
	vec3 emission = tinted * shadow_tint.rgb * shadow_floor;

	vec3 n = normalize((CAMERA_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(CAMERA_MATRIX[3].xyz - v_world_pos);

	float fresnel = 1.0 - max(dot(n, v), 0.0);
	float rim_base = smoothstep(rim_threshold, rim_threshold + 0.09, fresnel) * rim_strength;
	vec3 max_l = tinted * 0.80 + vec3(0.06);

	vec3 env_amb = mix(bk_ground_col.rgb, bk_sky_col.rgb, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	vec3 amb = mix(bk_ambient_col.rgb, env_amb, bk_sky_col.a) * bk_ambient_col.a;

	vec3 lit = vec3(0.0);
	if (bk_dir0_col.a > 0.01) {
		lit += eval_fighter_light(n, bk_dir0_l, bk_dir0_col.rgb, 1.0, tinted, max_l, rim_base);
	}
	if (bk_dir1_col.a > 0.01) {
		lit += eval_fighter_light(n, bk_dir1_l, bk_dir1_col.rgb, 1.0, tinted, max_l, rim_base);
	}
	lit += eval_fighter_omni(n, bk_omni0_pos, bk_omni0_col, bk_omni0_par, tinted, max_l, rim_base);
	lit += eval_fighter_omni(n, bk_omni1_pos, bk_omni1_col, bk_omni1_par, tinted, max_l, rim_base);
	lit += eval_fighter_omni(n, bk_omni2_pos, bk_omni2_col, bk_omni2_par, tinted, max_l, rim_base);
	lit += eval_fighter_omni(n, bk_omni3_pos, bk_omni3_col, bk_omni3_par, tinted, max_l, rim_base);
	lit += eval_fighter_omni(n, bk_dyn_pos, bk_dyn_col, bk_dyn_par, tinted, max_l, rim_base);

	vec3 final_col = amb * tinted + lit + emission;

	if (bk_fog_params.w > 0.5) {
		float fog_z = smoothstep(bk_fog_params.x, bk_fog_params.y, length(VERTEX));
		float fog_amt = pow(fog_z, bk_fog_params.z) * bk_fog_color.a;
		final_col = mix(final_col, bk_fog_color.rgb, fog_amt);
	}

	ALBEDO = final_col;
}
