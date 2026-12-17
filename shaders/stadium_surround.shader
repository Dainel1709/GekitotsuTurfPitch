shader_type spatial;
render_mode cull_back;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	vec2 ap = abs(p);

	// 1. Exterior turf apron immediately around the pitch
	float apron_dist = max(ap.x - 38.5, ap.y - 57.5);
	float in_apron = 1.0 - smoothstep(-0.15, 0.25, apron_dist);

	// Subtle mowed apron bands
	float stripe = step(0.5, fract(v_world_pos.z * 0.16667));
	vec3 apron_col = mix(vec3(0.20, 0.44, 0.22), vec3(0.23, 0.48, 0.24), stripe);

	// 2. Rounded athletics running track outside the turf apron
	float track_outer = sd_rounded_box(p, vec2(49.5, 68.5), 11.5);
	float track_inner = apron_dist;
	float in_track = (1.0 - smoothstep(-0.2, 0.2, track_outer)) * smoothstep(-0.1, 0.25, track_inner);

	vec3 track_base = vec3(0.58, 0.28, 0.21);
	// Crisp white lane dividers inside the running track
	float lane_wave = abs(fract(track_outer * 0.42) - 0.5);
	float lane_line = 1.0 - smoothstep(0.025, 0.065, lane_wave);
	float track_edge = 1.0 - smoothstep(0.18, 0.35, abs(track_outer));
	float inner_curb = 1.0 - smoothstep(0.15, 0.32, abs(apron_dist));
	vec3 track_col = mix(track_base, vec3(0.88, 0.87, 0.84), clamp(lane_line * 0.55 + track_edge * 0.75 + inner_curb * 0.75, 0.0, 1.0));

	// 3. Sunlit concrete concourse / stadium perimeter with subtle slab grid
	vec2 tile_uv = fract(p * 0.22);
	float grid_x = min(tile_uv.x, 1.0 - tile_uv.x);
	float grid_z = min(tile_uv.y, 1.0 - tile_uv.y);
	float grid_line = 1.0 - smoothstep(0.02, 0.055, min(grid_x, grid_z));
	vec3 concrete_col = mix(vec3(0.42, 0.45, 0.48), vec3(0.35, 0.38, 0.41), grid_line * 0.65);

	// Subtle sunlit warm gradient toward the middle & slight darkening only far under stands
	float outer_fade = smoothstep(55.0, 95.0, length(p * vec2(1.0, 0.72)));
	concrete_col = mix(concrete_col, vec3(0.28, 0.31, 0.35), outer_fade * 0.45);

	vec3 final_col = concrete_col;
	final_col = mix(final_col, track_col, in_track);
	final_col = mix(final_col, apron_col, in_apron);

	ALBEDO = final_col;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float mid_band = smoothstep(-0.14, 0.18, ndotl);
	float key_band = smoothstep(0.28, 0.54, ndotl);
	float tonal = (mid_band * 0.42 + key_band * 0.58) * 0.34;
	vec3 lcol = min(LIGHT_COLOR, vec3(1.12));
	DIFFUSE_LIGHT += ALBEDO * lcol * ATTENUATION * tonal;
}
