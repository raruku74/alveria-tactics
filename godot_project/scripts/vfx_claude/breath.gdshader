shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// White breath. A small thing that says how cold it has become.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform sampler2D noise_tex : filter_nearest, repeat_enable;
uniform float age = 0.0;

void fragment() {
	vec2 cell = vec2(26.0, 12.0);
	vec2 uv = (floor(UV * cell) + 0.5) / cell;
	float head = age * 1.3;
	float n = texture(noise_tex, vec2(uv.x * 0.22 - age * 0.35, uv.y * 0.18 + age * 0.1)).r;
	float cone = 0.16 + uv.x * 0.42;
	float y = abs(uv.y - 0.56 + uv.x * 0.10);
	float v = step(y, cone * (0.55 + n * 0.8)) * step(uv.x, head) * step(age * 1.05 - 0.50, uv.x);
	v *= step(0.30 + 0.62 * age, n + 0.22 * (1.0 - uv.x));
	if (v < 0.5) {
		discard;
	}
	ALBEDO = paint(vec3(0.74, 0.86, 0.97));
	ALPHA = 0.55 * (1.0 - smoothstep(0.6, 1.0, age));
}
