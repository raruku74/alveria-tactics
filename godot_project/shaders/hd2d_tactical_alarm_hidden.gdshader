shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1; // never over a unit

// Alveria Tactics — the boss's announced area where scenery stands in front of it (the gate hides most of the
// terrace): only pulsing frames and a sparse dither, so the building stays readable.
uniform vec4 color : source_color = vec4(1.0, 0.07, 0.07, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.82, 0.30, 1.0);
const float GRID = 32.0;

void fragment() {
	vec2 g = floor(clamp(UV, 0.0, 0.9999) * GRID);
	vec2 e = min(g, GRID - 1.0 - g);
	float m = min(e.x, e.y);
	float beat = floor((0.5 + 0.5 * sin(TIME * 5.0)) * 4.0) / 4.0;
	bool frame_px = m >= 1.0 && m < 3.0;
	ALBEDO = frame_px ? mix(color.rgb, accent.rgb, 0.25 + 0.75 * beat) : color.rgb;
	ALPHA = frame_px ? 0.80 : (mod(g.x + g.y, 4.0) < 1.0 ? 0.30 + 0.35 * beat : 0.0);
}
