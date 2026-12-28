shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The soft shade under a figure, in three pixel steps.
uniform float px_per_m = 40.0;
uniform vec3 shade_floor = vec3(0.1);

void fragment() {
	vec2 p = (floor(UV * vec2(30.0, 20.0)) + 0.5) / vec2(30.0, 20.0) * 2.0 - 1.0;
	float r = length(p);
	ALBEDO = shade_floor * 0.035;
	ALPHA = (px_per_m < 26.0 ? 1.35 : 1.0) * (0.26 * step(r, 0.97) + 0.22 * step(r, 0.74) + 0.16 * step(r, 0.48));
}
