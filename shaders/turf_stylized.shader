shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 turf_light : hint_color = vec4(0.22, 0.59, 0.27, 1.0);
uniform vec4 turf_dark : hint_color = vec4(0.17, 0.50, 0.23, 1.0);
uniform vec4 sun_warmth : hint_color = vec4(1.04, 0.99, 0.90, 1.0);
uniform float stripe_count = 16.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float stripe = step(0.5, fract(UV.y * (stripe_count * 0.5)));
	vec3 grass = mix(turf_dark.rgb, turf_light.rgb, stripe);
	// Grano pictórico sutil de césped estilizado (coherente con el shader toon del estadio y jugadores)
	float grain = (sin(v_world_pos.x * 1.9 + v_world_pos.z * 1.4) * 0.5 + cos(v_world_pos.x * 4.2 - v_world_pos.z * 3.8) * 0.5) * 0.028;
	// Sutil viñeta de estadio: ligeramente más luminoso en el centro del campo y más rico en los bordes
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float edge = clamp(dot(d, d) * 0.14, 0.0, 0.18);
	ALBEDO = clamp(grass * sun_warmth.rgb * (1.0 - edge + grain), vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float mid_band = smoothstep(-0.14, 0.18, ndotl);
	float key_band = smoothstep(0.28, 0.54, ndotl);
	float tonal = (mid_band * 0.42 + key_band * 0.58) * 0.34;
	vec3 lcol = min(LIGHT_COLOR, vec3(1.12));
	DIFFUSE_LIGHT += ALBEDO * lcol * ATTENUATION * tonal;
}
