shader_type spatial;
render_mode cull_disabled;

// A detail's UVs carry the wall centre so a lamp or frond follows the
// same cut as the masonry behind it. The walkable floor never folds.
uniform vec3 focus;
uniform vec3 view_axis;
uniform vec4 stone : source_color = vec4(1.0);
uniform float arch = 0.0;
uniform bool ornament = false;

void vertex() {
	vec2 front = view_axis.xz;
	vec2 anchor = ornament ? UV : MODEL_MATRIX[3].xz;
	float ahead = dot(anchor - focus.xz, front);
	float cover = smoothstep(-0.45, 1.3, ahead + 0.65 * arch);
	float y = ornament ? UV2.x : 0.0;
	VERTEX.y -= (VERTEX.y - y) * cover * (0.92 + 0.078 * arch);
	if (ornament && !OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	ALBEDO = ornament ? COLOR.rgb : stone.rgb;
	if (ornament) {
		EMISSION = ALBEDO * UV2.y;
	}
	ROUGHNESS = 0.95;
}
