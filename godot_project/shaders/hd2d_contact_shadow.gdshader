shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Alveria Tactics — stepped contact shadow that glues props and units to the ground.

uniform vec3 shade : source_color = vec3(0.36, 0.30, 0.48);
uniform float strength : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	vec2 d = (floor(UV * 24.0) + 0.5) / 24.0 - 0.5;
	float r = length(d) * 2.0;
	float a = 0.45 * step(r, 1.0) + 0.30 * step(r, 0.78) + 0.25 * step(r, 0.55);
	ALBEDO = mix(vec3(1.0), shade, a * strength);
}
