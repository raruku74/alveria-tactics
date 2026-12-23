shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Four-pointed gleam made of one-pixel needles and a small diamond heart.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform float cells = 96.0;
uniform vec2 arms = vec2(0.9, 0.55);  // horizontal, vertical (share of the half card)
uniform float heart = 0.12;
uniform float tilt = 0.0;
uniform vec3 edge = vec3(0.55, 0.70, 1.0);

void fragment() {
	vec2 c = floor(UV * cells) + 0.5 - cells * 0.5;
	c = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * c;
	vec2 a = abs(c) / (cells * 0.5);
	float px = 2.0 / cells;
	float hx = a.x < arms.x ? (1.0 - a.x / max(arms.x, 0.001)) * px * 3.6 : -1.0;
	float hy = a.y < arms.y ? (1.0 - a.y / max(arms.y, 0.001)) * px * 3.0 : -1.0;
	float line = max(step(a.y, max(hx, px * 0.8 * step(0.0, hx))), step(a.x, max(hy, px * 0.8 * step(0.0, hy))));
	float core = step(a.x + a.y, heart);
	if (max(line, core) < 0.5) {
		discard;
	}
	float far = max(a.x / max(arms.x, 0.001) * step(a.y, a.x), a.y / max(arms.y, 0.001) * step(a.x, a.y));
	ALBEDO = paint(mix(vec3(1.0), edge, step(0.55, far) * (1.0 - core)));
}
