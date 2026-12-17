shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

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

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_col = albedo_color.rgb;
	if (use_albedo_tex > 0.5) {
		base_col *= texture(albedo_tex, UV).rgb;
	}

	// Micro-variación pictórica estilo Sifu (evita polígonos planos sin coste de textura en GLES2)
	float g1 = sin(v_world_pos.x * 2.3 + v_world_pos.z * 1.9 + sin(v_world_pos.y * 2.7));
	float g2 = cos(v_world_pos.x * 5.1 - v_world_pos.y * 4.3 + v_world_pos.z * 3.7);
	float painterly = (g1 * 0.6 + g2 * 0.4) * grain_strength;

	ALBEDO = clamp(base_col * (1.0 + painterly), vec3(0.0), vec3(1.0));
	EMISSION = emission_color.rgb * emission_energy;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val * 0.25;
	SPECULAR = clamp((1.0 - roughness_val) * 0.35, 0.03, 0.28);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	// Sombreado Toon pictórico en 3 bandas suaves normalizado a energía física GLES2 (1/PI ≈ 0.32)
	float mid_band = smoothstep(-0.14, 0.18, ndotl);
	float key_band = smoothstep(0.30, 0.56, ndotl);
	float tonal = (mid_band * 0.42 + key_band * 0.58) * 0.35;

	// Leve matiz cromático en la transición de sombra (penumbra rica en color, no gris plano)
	float penumbra = mid_band * (1.0 - key_band);
	vec3 tone_col = mix(vec3(1.0), highlight_tint.rgb, key_band * 0.38);
	tone_col = mix(tone_col, mix(vec3(1.0), shadow_tint.rgb * 1.4, 0.40), penumbra * 0.50);

	vec3 lcol = min(LIGHT_COLOR, vec3(1.15));
	vec3 diffuse_term = ALBEDO * lcol * ATTENUATION * tone_col * tonal * stage_exposure;

	// Brillo especular estilizado para charcos, barrotes de jaula, barandillas y metal
	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float gloss = clamp(1.0 - roughness_val, 0.0, 1.0);
	float spec_step = smoothstep(0.84, 0.94, ndoth) * gloss * gloss * 0.14 * smoothstep(0.0, 0.25, ndotl);
	vec3 spec_term = lcol * ATTENUATION * spec_step;

	// Rim arquitectónico sutil en aristas iluminadas (separa columnas y gradas de la niebla)
	float fresnel = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	float rim = smoothstep(0.72, 0.88, fresnel) * rim_strength * smoothstep(0.05, 0.45, ndotl);
	vec3 rim_term = lcol * ATTENUATION * rim * 0.20;

	DIFFUSE_LIGHT += diffuse_term + spec_term + rim_term;
}
