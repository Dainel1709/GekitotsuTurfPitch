shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shadow_color : hint_color = vec4(0.03, 0.08, 0.04, 1.0);
uniform float shadow_opacity = 0.30;

void fragment() {
	float d = length(UV - vec2(0.5, 0.5));
	float a = smoothstep(0.48, 0.08, d) * shadow_opacity;
	ALBEDO = shadow_color.rgb;
	ALPHA = a;
}
