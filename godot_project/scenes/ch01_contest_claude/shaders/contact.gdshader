shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Soft contact shade under a unit, in three pixel steps.

uniform float strength = 0.62;
uniform vec3 tone = vec3(0.012, 0.022, 0.040);

void fragment() {
	vec2 p = (floor(UV * 26.0) + 0.5) / 26.0 * 2.0 - 1.0;
	float r = length(p);
	ALBEDO = tone;
	ALPHA = strength * (0.40 * step(r, 0.96) + 0.35 * step(r, 0.72) + 0.25 * step(r, 0.46));
}
