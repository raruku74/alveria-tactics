shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Six-fold crystal that draws itself outward, branch by branch: Alveria's ice magic is reason, not rune.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform float grow = 0.0;     // 0..1 outward
uniform float power = 1.0;
uniform float turn = 0.0;
uniform float cells = 62.0;
uniform float thin = 0.0;     // widens into a ring of light when released
uniform vec3 edge = vec3(0.42, 0.80, 1.0);

float bar(vec2 p, vec2 a, vec2 b, float w) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return step(length(p - a - ab * t), w);
}

void fragment() {
	vec2 uv = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	uv = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * uv;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float w = PI / 3.0;
	a = abs(mod(a + w * 0.5, w) - w * 0.5);
	vec2 p = vec2(cos(a), sin(a)) * r;      // folded to one half arm
	float px = 1.12 / cells;
	float d = 0.0;
	d = max(d, bar(p, vec2(0.0), vec2(0.93, 0.0), px));
	for (int i = 0; i < 4; i++) {
		float at = 0.26 + 0.19 * float(i);
		float len = i == 1 ? 0.27 : (i == 2 ? 0.20 : 0.12);
		d = max(d, bar(p, vec2(at, 0.0), vec2(at, 0.0) + vec2(0.5, 0.866) * len, px * 0.9));
	}
	float hexa = abs(p.x * 0.866 + p.y * 0.5 - 0.150);
	d = max(d, step(hexa, px * 0.9));
	float tip = step(abs(p.x - 0.93) + p.y, 0.055);
	d = max(d, tip);
	float seen = step(r, grow * 1.02);
	float front = step(abs(r - grow), 0.07) * step(grow, 0.985);
	float ring = step(abs(r - 0.96), px * (1.0 + thin * 2.0)) * thin;
	d = max(d * seen, ring);
	if (d < 0.5) {
		discard;
	}
	float core = max(front, max(step(r, 0.17), tip));
	ALBEDO = paint(mix(edge, vec3(0.95, 1.0, 1.0), core));
	ALPHA = power;
}
