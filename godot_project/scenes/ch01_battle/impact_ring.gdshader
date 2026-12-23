shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// Expanding impact ring drawn on a pixel grid of `cells` x `cells`.
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float cells = 50.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float front = 1.0 - pow(1.0 - progress, 2.0);
	float width = 0.15 * (1.0 - progress) + 0.02;
	float on = step(front - width, r) * step(r, front);
	float spokes = step(0.55, fract(atan(p.y, p.x) * 1.9099)) * step(front * 0.45, r) * step(r, front * 0.95) * (1.0 - progress);
	ALBEDO = color.rgb * (on > 0.5 ? 1.0 : 0.72);
	ALPHA = clamp(on + spokes, 0.0, 1.0) * color.a * step(progress, 0.94);
}
