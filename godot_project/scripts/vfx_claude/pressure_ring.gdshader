shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Air punched into a ring around the axis of the thrust. A real circle in the world, so half of it passes behind the enemy.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform float radius = 0.5;
uniform float band = 0.3;       // share of the radius
uniform float k = 0.0;          // 0..1 life
uniform float seed = 0.0;
uniform sampler2D noise_tex : filter_nearest, repeat_enable;

void vertex() {
	VERTEX.xy *= radius * (1.0 - band * (1.0 - UV.y));
}

void fragment() {
	float n = texture(noise_tex, vec2(UV.x * 1.7 + seed, UV.y * 0.10 + k * 0.12)).r;
	float open = smoothstep(0.25, 1.0, k);
	if (n + (UV.y - 0.5) * 0.35 < open * 0.95) {
		discard;
	}
	vec3 col = UV.y > 0.62 - 0.5 * (1.0 - k) ? vec3(0.97, 0.99, 1.0) : (UV.y > 0.28 ? vec3(0.66, 0.76, 0.92) : vec3(0.32, 0.40, 0.64));
	ALBEDO = paint(col);
	ALPHA = 0.94 - 0.35 * k;
}
