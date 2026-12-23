shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Straight furrow in the paving under the thrust: chipped edge, dark joint, cooling silver light inside.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform vec2 metres = vec2(3.0, 0.5);
uniform float grow = 0.0;
uniform float glow = 0.0;
uniform float fade = 0.0;
uniform sampler2D noise_tex : filter_nearest, repeat_enable;

void fragment() {
	vec2 p = floor(UV * metres * 56.0) / 56.0;
	float x = p.x / metres.x;
	float n = texture(noise_tex, vec2(p.x * 1.3, 0.37)).r;
	float m = texture(noise_tex, p * vec2(1.1, 2.7)).r;
	float w = (0.075 * (1.0 - x) + 0.014) * (0.55 + n);
	float y = abs(p.y - metres.y * 0.5 + (n - 0.5) * 0.05);
	float bits = step(0.755, m) * step(y, w * 3.4);
	if (x > grow || (y > w && bits < 0.5) || bayer4x4(p * 56.0) < fade) {
		discard;
	}
	vec3 col = vec3(0.055, 0.060, 0.125);
	float lit = step(y, w * 0.45) * step(x, glow * 1.3) ;
	col = mix(col, glow > 0.55 ? vec3(0.95, 0.98, 1.0) : vec3(0.50, 0.62, 0.90), lit * step(0.12, glow));
	col = mix(col, vec3(0.42, 0.46, 0.62), step(w * 0.72, y) * 0.8);
	ALBEDO = paint(col);
	ALPHA = 0.92;
}
