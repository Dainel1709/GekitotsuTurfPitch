shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : hint_color = vec4(0.05, 0.06, 0.09, 1.0);
uniform float outline_width : hint_range(0.0, 0.05) = 0.0022;

void vertex() {
	// Extrude in view space so Armature 0.01 scale does not distort outline thickness
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_norm = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	view_pos.xy += view_norm.xy * outline_width;
	// Push outline slightly back in view-space Z so concave facial/ear creases never poke through front geometry
	view_pos.z -= outline_width * 2.4;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
