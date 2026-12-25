shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Water that leaves the moat over the weir and falls into the gorge. UV = across in metres, down in metres.
#include "air.gdshaderinc"
uniform vec3 water_deep = vec3(0.03);
uniform vec3 water_sky = vec3(0.35);
varying vec3 v_pos;
varying float v_edge;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_edge = COLOR.r;
}

void fragment() {
	float t = sqrt(max(UV.y, 0.0) + 0.2) * 1.4 - TIME * 0.75;
	float a = soft(vec2(UV.x * 0.42, t * 0.20)) * 0.6 + soft(vec2(UV.x * 1.3 + 0.4, t * 0.43)) * 0.4;
	float white = smoothstep(0.34, 0.64, a + min(UV.y, 6.0) * 0.022);
	ALBEDO = haze(mix(water_deep * 1.5 + water_sky * 0.16, water_sky * 1.05 + 0.02, white), v_pos);
	ALPHA = v_edge * mix(0.62, 0.95, white) * smoothstep(-0.05, 0.25, UV.y);
}
