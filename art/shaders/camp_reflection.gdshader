// A grazing reflection on the side of a worn helm facing the coals.
// Overlay only the camp instance. Keep the metal's own palette underneath.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 glint : source_color = vec3(1.0, 0.61, 0.21);
uniform vec3 source;
uniform float strength;
varying vec3 fire_view;

void vertex() {
	fire_view = (VIEW_MATRIX * vec4(source, 1.0)).xyz;
}

void fragment() {
	vec3 light_dir = normalize(fire_view - VERTEX);
	float facing = smoothstep(0.14, 0.96, dot(NORMAL, light_dir));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glint;
	ALPHA = strength * rim * facing;
}
