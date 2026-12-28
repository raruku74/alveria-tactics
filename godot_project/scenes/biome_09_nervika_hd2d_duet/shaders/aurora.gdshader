shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// オーロラの気配: a curtain far behind the hills, faint on purpose. Lay it on any upright ribbon; UV.x runs along it (metres / 100), UV.y up.
#include "air.gdshaderinc"
uniform vec3 aurora = vec3(0.0);             // strength of the hour
uniform float seed = 0.0;

void fragment() {
	float x = UV.x * 3.0 + seed;
	float t = TIME * 0.006;
	float fold = texture(noise_tex, vec2(x * 0.055 + t, seed * 0.37)).r;
	float rays = texture(noise_tex, vec2(x * 0.62 + fold * 1.1 - t * 1.6, UV.y * 0.05 + seed)).r * 0.6 + texture(noise_tex, vec2(x * 1.9 + fold * 2.0 + t * 2.0, UV.y * 0.04)).r * 0.4;
	float foot = 0.10 + 0.16 * fold;
	float up = (UV.y - foot) / (1.0 - foot);
	float body = smoothstep(-0.03, 0.07, up) * pow(max(1.0 - up, 0.0), 1.9);
	float a = body * smoothstep(0.28, 0.72, rays) * smoothstep(0.34, 0.62, fold) * smoothstep(0.0, 0.12, UV.x / 4.0) * smoothstep(1.0, 0.86, UV.x / 4.0);
	vec3 c = mix(vec3(0.10, 1.0, 0.52), vec3(0.42, 0.30, 0.95), smoothstep(0.18, 0.70, up));
	c = mix(vec3(0.95, 0.25, 0.60), c, smoothstep(-0.02, 0.06, up));
	ALBEDO = c * a * aurora.g;
}
