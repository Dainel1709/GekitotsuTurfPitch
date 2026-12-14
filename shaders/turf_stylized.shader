shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 turf_light : hint_color = vec4(0.20, 0.66, 0.30, 1.0);
uniform vec4 turf_dark : hint_color = vec4(0.15, 0.56, 0.25, 1.0);
uniform float stripe_count = 16.0;

void fragment() {
	float stripe = step(0.5, fract(UV.y * (stripe_count * 0.5)));
	ALBEDO = mix(turf_dark.rgb, turf_light.rgb, stripe);
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
}
