shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The shade under a figure: almost black where the soles meet the ground, gone after half a step. Tinted, never grey: warm on sand.
uniform float strength = 1.0;
uniform vec3 tint = vec3(0.10, 0.075, 0.085);

void vertex() {
	vec4 v = VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.07 / length(v.xyz);                          // lies over ripples and pebbles, where the ground itself is uneven
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-dot(p * vec2(1.55, 1.30), p * vec2(1.55, 1.30)) * 1.25);
	float a = clamp(core * 0.90 + 0.30 * smoothstep(1.0, 0.0, r), 0.0, 0.92) * smoothstep(1.0, 0.75, r) * strength;
	ALBEDO = mix(vec3(1.0), tint, a);
}
