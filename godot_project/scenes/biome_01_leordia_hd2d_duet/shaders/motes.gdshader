shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 舞う光の粒: pollen and seeds in a box that follows the camera, lit by the hour. INSTANCE_CUSTOM = a random place and number. One draw for all.
#include "air.gdshaderinc"
uniform vec3 box_mid = vec3(11.0, 2.5, 8.0);
uniform vec3 box_size = vec3(26.0, 7.0, 22.0);
uniform vec2 wind_dir = vec2(0.866, 0.5);
uniform float amount = 1.0;                  // share of the motes that fly at this hour
uniform vec3 mote = vec3(0.9);               // their colour in the light of the hour
const float TEXEL = 0.018518519;
varying float v_a;
varying float v_soft;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float gust = textureLod(noise_tex, vec2(TIME * 0.011, r.b * 0.2), 0.0).r;
	vec3 p = r.rgb * box_size + vec3(wind_dir.x, 0.0, wind_dir.y) * TIME * (0.10 + 0.40 * gust) * (0.7 + 0.6 * r.a);
	p.y += TIME * mix(-0.07, 0.05, r.a);
	vec3 lo = box_mid - box_size * 0.5;
	p = lo + mod(p - lo, box_size);
	vec3 f = (p - lo) / box_size;
	p += vec3(sin(TIME * 0.7 + r.r * 40.0) * 0.22, sin(TIME * 0.9 + r.b * 30.0) * 0.12, cos(TIME * 0.6 + r.b * 40.0) * 0.22);
	float edge = smoothstep(0.0, 0.08, f.x) * smoothstep(1.0, 0.92, f.x) * smoothstep(0.0, 0.05, f.y) * smoothstep(1.0, 0.80, f.y) * smoothstep(0.0, 0.08, f.z) * smoothstep(1.0, 0.92, f.z);
	v_soft = r.a > 0.90 ? 1.0 : 0.0;
	v_a = edge * step(fract(r.r * 7.31 + r.b * 3.17), amount) * mix(0.35 + 0.65 * pow(max(sin(TIME * (0.5 + r.a) + r.g * 50.0), 0.0), 3.0), 0.30, v_soft);
	float size = TEXEL * mix(mix(1.3, 2.4, fract(r.g * 9.7)), 6.0, v_soft);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += VERTEX.xy * size;
	POSITION = v_a < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = mote;
	ALPHA = clamp(v_a, 0.0, 1.0) * mix(smoothstep(1.0, 0.45, r), pow(max(1.0 - r, 0.0), 1.6), v_soft);
}
