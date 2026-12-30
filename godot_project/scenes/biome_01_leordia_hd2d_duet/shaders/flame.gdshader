shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 炎: fire baskets, burning wheat. One card for each, drawn in dots as large as those of the figures. COLOR = number of the fire, its size / 2.
#include "air.gdshaderinc"
uniform float flame_k = 3.0;                 // how bright a fire stands against the hour
varying vec2 v_who;

void vertex() {
	v_who = COLOR.rg;
}

void fragment() {
	float size = max(v_who.y * 2.0, 0.05);
	vec2 cells = floor(vec2(0.62, 1.10) * size * 54.0);
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	float h = 1.0 - uv.y;                                                        // 0 at the logs, 1 at the tip
	float x = (uv.x - 0.5) * 2.0;
	float t = floor(TIME * 14.0) / 14.0 + v_who.x * 37.0;
	float a = texture(noise_tex, vec2(uv.x * 0.22 * size + v_who.x, uv.y * 0.26 * size + t * 0.31)).r;
	float b = texture(noise_tex, vec2(uv.x * 0.55 * size - v_who.x, uv.y * 0.50 * size + t * 0.62)).r;
	x += (a - 0.5) * 1.5 * h;
	float body = 1.0 - abs(x) / (0.80 * pow(max(1.0 - h, 0.0), 0.62) * smoothstep(-0.10, 0.18, h) + 0.02);
	float v = body * 0.75 + (b - 0.46) * 2.3 - h * 0.55 + 0.28;
	if (v < 0.10) {
		discard;
	}
	vec3 c = v > 0.95 ? vec3(1.0, 0.86, 0.46) : (v > 0.62 ? vec3(1.0, 0.56, 0.13) : (v > 0.32 ? vec3(0.95, 0.27, 0.035) : vec3(0.55, 0.08, 0.012)));
	ALBEDO = c * flame_k * mix(0.8, 1.6, smoothstep(0.3, 1.0, v));
	ALPHA = 0.94;
}
