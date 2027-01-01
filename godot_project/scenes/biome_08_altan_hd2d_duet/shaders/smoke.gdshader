shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 煙: a soft ribbon over every hearth and smoke hole; it rises, then the wind takes it along, so it tells the direction. COLOR = number, size / 4.
// UV.y runs from the fire (0) to the end (1).
#include "air.gdshaderinc"
uniform float smoke_k = 0.42;
varying vec3 v_pos;
varying vec2 v_who;

void vertex() {
	v_who = COLOR.rg;
	float t = UV.y, size = COLOR.g * 4.0;
	VERTEX.xz += wind_dir * pow(t, 1.35) * 4.6 * size * wind;
	VERTEX.y -= pow(t, 1.5) * 1.5 * size * wind;
	VERTEX += vec3(0.866, 0.0, 0.5) * sin(TIME * 0.75 + v_who.x * 20.0 - t * 4.2) * 0.34 * t * size;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float run = TIME * 0.17 + v_who.x * 9.0;
	float a = texture(noise_tex, vec2(UV.x * 0.16 + v_who.x, t * 0.62 - run)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.42 - v_who.x, t * 1.50 - run * 1.9)).r;
	float puff = smoothstep(0.30, 0.74, a * 0.62 + b * 0.38 + 0.16 * (1.0 - t));
	float edge = 1.0 - smoothstep(0.25, 1.0, abs(x + (b - 0.5) * 0.7));
	float al = puff * edge * smoothstep(0.0, 0.05, t) * pow(1.0 - t, 1.15) * smoke_k;
	vec3 lit = sky_light * 0.72 + sun_light * 0.22 + shade_floor + lamp_light * 0.16 * exp(-t * 7.0);
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = mix(vec3(0.80, 0.78, 0.76) * lit * (0.80 + 0.35 * b), air.rgb, air.a);
	ALPHA = clamp(al, 0.0, 1.0);
}
