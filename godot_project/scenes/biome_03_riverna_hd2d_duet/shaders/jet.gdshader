shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A thread of falling water: a ribbon that keeps its broad side to the fixed camera. UV = across, metres along. COLOR = number, length / 2.
#include "air.gdshaderinc"
varying vec3 v_pos;
varying vec4 v_light;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_light = CUSTOM0;
}

void fragment() {
	vec4 lit = open_light(v_light);
	float run = texture(noise_tex, vec2(UV.x * 0.10 + COLOR.r * 7.0, UV.y * 0.35 - TIME * 0.95)).r;
	float body = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float a = body * mix(0.30, 0.95, smoothstep(0.38, 0.62, run));
	vec3 light_ = around(lit, vec3(0.0, 0.6, 0.6)) + sun_light * 0.50 * smoothstep(0.3, 0.8, lit.r);
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = mix(vec3(0.80, 0.92, 0.94) * light_, air.rgb, air.a);
	ALPHA = a * 0.80;
}
