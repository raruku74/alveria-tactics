shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 舞う砂塵: square specks as large as a pixel of the figures, carried by the wind through a box that follows the camera.
// INSTANCE_CUSTOM = a random place in the box (rgb 0..1) and a random number. One draw for all of them.
#include "air.gdshaderinc"
uniform vec3 box_mid = vec3(11.0, 2.5, 8.0);
uniform vec3 box_size = vec3(26.0, 6.0, 22.0);
uniform vec2 wind_dir = vec2(0.866, 0.5);
uniform float speed = 1.0;
uniform float amount = 1.0;
uniform vec3 mote = vec3(0.9, 0.7, 0.4);      // colour in the light of the hour
uniform float glow = 0.0;                    // star sand: specks shine by themselves
const float TEXEL = 0.018518519;
varying float v_a;
varying float v_hot;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float run = TIME * speed * (0.45 + 1.1 * r.a);
	vec3 p = r.rgb * box_size + vec3(wind_dir.x, 0.0, wind_dir.y) * run;
	p.y += TIME * (glow > 0.5 ? 0.10 : 0.03) * (r.a - 0.3);
	vec3 lo = box_mid - box_size * 0.5;
	p = lo + mod(p - lo, box_size);
	vec3 f = (p - lo) / box_size;
	p += vec3(sin(run * 1.3 + r.r * 40.0) * 0.20, sin(run * 1.7 + r.g * 40.0) * 0.16, cos(run * 1.1 + r.b * 40.0) * 0.20);
	float edge = smoothstep(0.0, 0.08, f.x) * smoothstep(1.0, 0.92, f.x) * smoothstep(0.0, 0.10, f.y) * smoothstep(1.0, 0.60, f.y) * smoothstep(0.0, 0.08, f.z) * smoothstep(1.0, 0.92, f.z);
	float gust = smoothstep(0.36, 0.62, textureLod(noise_tex, p.xz * 0.020 - vec2(TIME * 0.030, TIME * 0.012), 0.0).r);
	v_hot = 0.5 + 0.5 * sin(TIME * (1.0 + 2.0 * r.a) + r.g * 50.0);
	v_a = edge * amount * mix(gust, 0.35 + 0.65 * v_hot, clamp(glow, 0.0, 1.0));
	float size = TEXEL * (r.a > 0.90 ? 1.5 : 1.0) * (r.a < 0.35 ? 0.7 : 1.0);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += VERTEX.xy * vec2(size, size);
	POSITION = v_a < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = mote * mix(1.0, 0.5 + 1.8 * v_hot, clamp(glow, 0.0, 1.0));
	ALPHA = clamp(v_a, 0.0, 1.0) * 0.85;
}
