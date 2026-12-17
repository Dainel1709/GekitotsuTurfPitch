shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Versión en un solo pase (unshaded) de toon_environment.shader para FightArena.
// En Godot 3 GLES2 cada luz en tiempo real redibuja toda la malla en un pase aditivo nuevo;
// con 2 direccionales + 4 omni, cada pared/suelo se pintaba 6-7 veces por frame.
// Aquí evaluamos exactamente la misma fórmula Toon + niebla + destello de impacto en 1 solo pase.

uniform vec4 albedo_color : hint_color = vec4(0.75, 0.75, 0.75, 1.0);
uniform sampler2D albedo_tex : hint_albedo;
uniform float use_albedo_tex = 0.0;

uniform vec4 emission_color : hint_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

uniform float roughness_val : hint_range(0.05, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform vec4 shadow_tint : hint_color = vec4(0.32, 0.38, 0.52, 1.0);
uniform vec4 highlight_tint : hint_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform float stage_exposure : hint_range(0.4, 1.5) = 1.0;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float rim_strength : hint_range(0.0, 0.6) = 0.14;

// Ambiente y niebla del recinto
uniform vec4 bk_ambient_col = vec4(0.20, 0.30, 0.48, 0.22); // rgb = color, a = energy
uniform vec4 bk_sky_col = vec4(0.10, 0.16, 0.26, 0.0);      // rgb = sky avg, a = sky_contribution
uniform vec4 bk_ground_col = vec4(0.08, 0.11, 0.16, 1.0);
uniform vec4 bk_fog_color = vec4(0.04, 0.065, 0.12, 1.0);
uniform vec4 bk_fog_params = vec4(9.0, 26.0, 1.25, 0.0);    // x=begin, y=end, z=curve, w=enabled

// 2 luces direccionales estáticas (rgb = color*energy*PI, a = 1 si activa)
uniform vec3 bk_dir0_l = vec3(0.0, 1.0, 0.0);
uniform vec4 bk_dir0_col = vec4(0.0);
uniform vec3 bk_dir1_l = vec3(0.0, 1.0, 0.0);
uniform vec4 bk_dir1_col = vec4(0.0);

// 4 luces omni estáticas (par.x = omni_range, par.y = omni_attenuation)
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

// 1 luz omni dinámica para destello de impacto (sin añadir otro pase de render)
uniform vec3 bk_dyn_pos = vec3(0.0);
uniform vec4 bk_dyn_col = vec4(0.0);
uniform vec2 bk_dyn_par = vec2(4.2, 1.6);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 eval_toon(vec3 n, vec3 l, vec3 v, vec3 light_color, float att, vec3 alb_exp, vec3 sh_mix, float gloss_k, float rim_base) {
	float ndotl = dot(n, l);
	float mid_band = smoothstep(-0.14, 0.18, ndotl);
	float key_band = smoothstep(0.30, 0.56, ndotl);
	float tonal = (mid_band * 0.42 + key_band * 0.58) * 0.35;

	float penumbra = mid_band * (1.0 - key_band);
	vec3 tone_col = mix(vec3(1.0), highlight_tint.rgb, key_band * 0.38);
	tone_col = mix(tone_col, sh_mix, penumbra * 0.50);

	vec3 lcol = min(light_color, vec3(1.15)) * att;
	vec3 diffuse_term = alb_exp * lcol * tone_col * tonal;

	vec3 half_vec = normalize(l + v);
	float ndoth = max(dot(n, half_vec), 0.0);
	float spec_step = smoothstep(0.84, 0.94, ndoth) * gloss_k * smoothstep(0.0, 0.25, ndotl);
	vec3 spec_term = lcol * spec_step;

	float rim = rim_base * smoothstep(0.05, 0.45, ndotl);
	vec3 rim_term = lcol * rim;

	return diffuse_term + spec_term + rim_term;
}

vec3 eval_omni(vec3 n, vec3 v, vec3 pos, vec4 col, vec2 par, vec3 alb_exp, vec3 sh_mix, float gloss_k, float rim_base) {
	if (col.a < 0.01) {
		return vec3(0.0);
	}
	vec3 lv = pos - v_world_pos;
	float d = length(lv);
	if (d >= par.x) {
		return vec3(0.0);
	}
	float att = pow(1.0 - d / par.x, par.y);
	return eval_toon(n, lv / max(d, 0.0001), v, col.rgb, att, alb_exp, sh_mix, gloss_k, rim_base);
}

void fragment() {
	vec3 base_col = albedo_color.rgb;
	if (use_albedo_tex > 0.5) {
		base_col *= texture(albedo_tex, UV).rgb;
	}

	// Micro-variación pictórica estilo Sifu calculada 1 sola vez por píxel
	float g1 = sin(v_world_pos.x * 2.3 + v_world_pos.z * 1.9 + sin(v_world_pos.y * 2.7));
	float g2 = cos(v_world_pos.x * 5.1 - v_world_pos.y * 4.3 + v_world_pos.z * 3.7);
	float painterly = (g1 * 0.6 + g2 * 0.4) * grain_strength;

	vec3 alb = clamp(base_col * (1.0 + painterly), vec3(0.0), vec3(1.0));
	float inv_metal = 1.0 - metallic_val * 0.25;

	vec3 n = normalize((CAMERA_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(CAMERA_MATRIX[3].xyz - v_world_pos);

	// Términos invariantes por píxel compartidos entre todas las luces
	vec3 alb_exp = alb * stage_exposure;
	vec3 sh_mix = mix(vec3(1.0), shadow_tint.rgb * 1.4, 0.40);
	float gloss = clamp(1.0 - roughness_val, 0.0, 1.0);
	float gloss_k = gloss * gloss * 0.14;
	float fresnel = 1.0 - max(dot(n, v), 0.0);
	float rim_base = smoothstep(0.72, 0.88, fresnel) * rim_strength * 0.20;

	// Ambiente (incluye aporte aproximado de cielo cuando background_mode == BG_SKY)
	vec3 env_amb = mix(bk_ground_col.rgb, bk_sky_col.rgb, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	vec3 amb = mix(bk_ambient_col.rgb, env_amb, bk_sky_col.a) * bk_ambient_col.a;

	vec3 lit = vec3(0.0);
	if (bk_dir0_col.a > 0.01) {
		lit += eval_toon(n, bk_dir0_l, v, bk_dir0_col.rgb, 1.0, alb_exp, sh_mix, gloss_k, rim_base);
	}
	if (bk_dir1_col.a > 0.01) {
		lit += eval_toon(n, bk_dir1_l, v, bk_dir1_col.rgb, 1.0, alb_exp, sh_mix, gloss_k, rim_base);
	}
	lit += eval_omni(n, v, bk_omni0_pos, bk_omni0_col, bk_omni0_par, alb_exp, sh_mix, gloss_k, rim_base);
	lit += eval_omni(n, v, bk_omni1_pos, bk_omni1_col, bk_omni1_par, alb_exp, sh_mix, gloss_k, rim_base);
	lit += eval_omni(n, v, bk_omni2_pos, bk_omni2_col, bk_omni2_par, alb_exp, sh_mix, gloss_k, rim_base);
	lit += eval_omni(n, v, bk_omni3_pos, bk_omni3_col, bk_omni3_par, alb_exp, sh_mix, gloss_k, rim_base);
	lit += eval_omni(n, v, bk_dyn_pos, bk_dyn_col, bk_dyn_par, alb_exp, sh_mix, gloss_k, rim_base);

	vec3 final_col = (amb * alb + lit) * inv_metal + emission_color.rgb * emission_energy;

	if (bk_fog_params.w > 0.5) {
		float fog_z = smoothstep(bk_fog_params.x, bk_fog_params.y, length(VERTEX));
		float fog_amt = pow(fog_z, bk_fog_params.z) * bk_fog_color.a;
		final_col = mix(final_col, bk_fog_color.rgb, fog_amt);
	}

	ALBEDO = final_col;
}
