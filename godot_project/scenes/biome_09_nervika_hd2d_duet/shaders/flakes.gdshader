shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 舞い散る雪: flakes in a box that follows the camera. INSTANCE_CUSTOM = a random place in the box and a random number. One draw for all.
#include "air.gdshaderinc"
uniform vec3 box_mid = vec3(11.0, 2.5, 8.0);
uniform vec3 box_size = vec3(26.0, 9.0, 22.0);
uniform vec2 wind_dir = vec2(0.866, 0.5);
uniform float amount = 1.0;                  // share of the flakes that fall at this hour
uniform vec3 flake = vec3(0.9);              // their colour in the light of the hour
uniform float glitter = 0.0;                 // 1: diamond dust, single crystals that flash in clear frost
const float TEXEL = 0.018518519;
varying float v_a;
varying float v_soft;
varying float v_hot;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float sink = mix(0.42, 0.95, r.a) * mix(1.0, 0.18, glitter);
	float gust = textureLod(noise_tex, vec2(TIME * 0.013, r.b * 0.2), 0.0).r;
	vec3 p = r.rgb * box_size + vec3(wind_dir.x, 0.0, wind_dir.y) * TIME * (0.22 + 0.62 * gust) * (0.7 + 0.6 * r.a);
	p.y -= TIME * sink;
	vec3 lo = box_mid - box_size * 0.5;
	p = lo + mod(p - lo, box_size);
	vec3 f = (p - lo) / box_size;
	p += vec3(sin(TIME * 1.1 + r.r * 40.0) * 0.16, 0.0, cos(TIME * 0.9 + r.b * 40.0) * 0.16);
	float edge = smoothstep(0.0, 0.08, f.x) * smoothstep(1.0, 0.92, f.x) * smoothstep(0.0, 0.05, f.y) * smoothstep(1.0, 0.88, f.y) * smoothstep(0.0, 0.08, f.z) * smoothstep(1.0, 0.92, f.z);
	float big = r.a > 0.93 ? 1.0 : 0.0;
	v_hot = pow(max(sin(TIME * (0.9 + 2.2 * r.a) + r.g * 50.0), 0.0), 10.0);
	v_a = edge * step(fract(r.r * 7.31 + r.b * 3.17), amount) * mix(0.92, v_hot, glitter) * mix(1.0, 0.55, big);
	v_soft = big;
	float size = TEXEL * mix(mix(1.7, 3.0, fract(r.g * 9.7)), 6.4, big) * mix(1.0, 0.75, glitter);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += VERTEX.xy * size;
	POSITION = v_a < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float shape = mix(smoothstep(1.0, 0.45, r), pow(max(1.0 - r, 0.0), 1.4), v_soft);
	ALBEDO = flake * mix(1.0, 2.4, glitter * v_hot);
	ALPHA = clamp(v_a, 0.0, 1.0) * shape;
}
