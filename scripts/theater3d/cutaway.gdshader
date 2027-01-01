shader_type spatial;

// The eye-facing courses fold down into a visible curb, so the
// architecture still describes the collision boundary at every yaw.
uniform vec3 focus;
uniform vec4 stone : source_color;
uniform float arch = 0.0;

void vertex() {
	vec2 front = normalize(CAMERA_POSITION_WORLD.xz - focus.xz);
	float ahead = dot(MODEL_MATRIX[3].xz - focus.xz, front);
	float cover = smoothstep(-0.45, 1.3, ahead + 0.65 * arch);
	VERTEX.y *= 1.0 - cover * (0.92 + 0.078 * arch);
}

void fragment() {
	ALBEDO = stone.rgb;
	ROUGHNESS = 0.95;
}
