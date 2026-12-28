// Each tongue has a fixed foot, an independent period and a travelling bend.
// UV.x stores its phase, UV.y its height relative to the fuel.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float clock;
uniform vec3 heart : source_color = vec3(1.0, 0.96, 0.66);
uniform vec3 gold : source_color = vec3(1.0, 0.64, 0.11);
uniform vec3 tip : source_color = vec3(1.0, 0.235, 0.035);

void vertex() {
	float h = UV.y;
	float p = UV.x;
	float wave = clock * (5.2 + 1.9 * cos(p * 2.7)) + p;
	float curl = wave - 4.2 * h;
	float pulse = sin(wave) * 0.15 + sin(1.74 * wave + p) * 0.10;
	VERTEX.y *= 1.0 + pulse * h;
	VERTEX.x += (0.084 * sin(curl) + 0.06 * sin(clock * 1.83)) * h * h;
	VERTEX.z += 0.073 * sin(curl * 1.32 + p) * h * h;
}

void fragment() {
	float h = UV.y + 0.075 * sin(UV.x + clock * 3.0);
	vec3 flame = mix(heart, gold, smoothstep(0.13, 0.54, h));
	ALBEDO = mix(flame, tip, smoothstep(0.47, 0.97, h));
}
