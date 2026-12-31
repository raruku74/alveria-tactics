shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Thin sea mist of the early morning. It lies over the open water only: it begins a stride outside the quays and keeps clear of the pier.
#include "common.gdshaderinc"
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_pos.xz;
	float land = length(max(p - vec2(20.0, 14.0), vec2(0.0)));
	float pier = length(max(max(vec2(19.0, 6.4) - p, p - vec2(27.4, 9.6)), vec2(0.0)));
	float k = smoothstep(0.4, 5.0, land) * smoothstep(0.2, 3.0, pier) * (0.35 + 0.65 * smoothstep(3.0, 14.0, land));
	float n = soft(p * 0.045 + vec2(TIME * 0.0050, v_pos.y * 0.9 - TIME * 0.0021)) * 0.65 + soft(p * vec2(0.13, 0.19) + vec2(TIME * 0.011, 0.4)) * 0.35;
	k *= smoothstep(0.36, 0.72, n) * mix(0.46, 0.30, hour);
	k *= smoothstep(1.5, 9.0, distance(v_pos, CAMERA_POSITION_WORLD));
	vec2 a = veil(v_pos);
	ALBEDO = veiled(mist_color * 0.92, v_pos, a) * dusk_at(v_pos);
	ALPHA = k;
}
