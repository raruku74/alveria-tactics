shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Alveria Tactics — tactical tile cursor: corner brackets + soft fill, drawn on a coarse pixel grid.
// pass_ghost draws the hidden part faintly through walls so a selected tile is never lost.

uniform vec4 color : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float fill = 0.16;
uniform float pulse = 1.0;
uniform float opacity = 1.0;
const float GRID = 32.0;

void fragment() {
	vec2 g = floor(UV * GRID);
	vec2 e = min(g, GRID - 1.0 - g); // texels to the closest edges
	float beat = floor((0.5 + 0.5 * sin(TIME * 4.0)) * 3.0) * pulse;
	float inset = 1.0 + beat * 0.5;
	float m = min(e.x, e.y);
	float mx = max(e.x, e.y);
	float bracket = step(inset, m) * step(m, inset + 1.9) * step(mx, inset + 9.0);
	float edge = step(m, 0.5) * 0.35;
	float a = max(max(bracket, edge), fill * (0.75 + 0.25 * mod(g.x + g.y, 2.0)));
	ALBEDO = color.rgb * (1.0 + bracket * 0.35);
	ALPHA = clamp(a, 0.0, 1.0) * color.a * opacity;
}
