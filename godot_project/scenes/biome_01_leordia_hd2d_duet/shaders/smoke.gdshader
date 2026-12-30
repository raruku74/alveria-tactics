shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 煙突の煙: a soft ribbon that drifts with the wind. COLOR = number of the chimney, size / 2. UV.y runs from the pot (0) to the end (1).
#include "air.gdshaderinc"
uniform float smoke_k = 0.42;
varying vec3 v_pos;
varying vec2 v_who;

void vertex() {
	v_who = COLOR.rg;
	float t = UV.y;
	VERTEX += vec3(0.866, 0.0, 0.5) * sin(TIME * 0.55 + v_who.x * 20.0 + t * 3.2) * 0.42 * t * t;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float run = TIME * 0.115 + v_who.x * 9.0;
	float a = texture(noise_tex, vec2(UV.x * 0.16 + v_who.x, t * 0.62 - run)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.42 - v_who.x, t * 1.50 - run * 1.9)).r;
	float puff = smoothstep(0.30, 0.74, a * 0.62 + b * 0.38 + 0.16 * (1.0 - t));
	float edge = 1.0 - smoothstep(0.35, 1.0, abs(x + (b - 0.5) * 0.7));
	float al = puff * edge * smoothstep(0.0, 0.05, t) * pow(1.0 - t, 1.15) * smoke_k;
	vec3 lit = sky_light * 0.62 + sun_light * 0.20 + shade_floor + lamp_light * 0.16 * exp(-t * 7.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec4 air = airy(v_pos, eye);
	ALBEDO = mix(vec3(0.78, 0.76, 0.74) * lit * (0.80 + 0.35 * b), air.rgb, air.a);
	ALPHA = clamp(al, 0.0, 1.0);
}
