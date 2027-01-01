shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 炎: campfires and the front of a grass fire. Fixed cards: COLOR = number, size / 2. WILD: hundreds of cards in one draw, each as high as the tile below it burns.
#include "air.gdshaderinc"
uniform float flame_k = 1.0;                 // campfires burn low by day
uniform bool wild = false;
varying vec3 v_who;                          // number, strength, metres high

void vertex() {
	float up = 1.0 - UV.y;
	if (wild) {
		vec3 foot = MODEL_MATRIX[3].xyz;
		float g = burn_raw(foot.xz).g;
		float who = INSTANCE_CUSTOM.r;
		float k = smoothstep(who * 0.45, who * 0.45 + 0.35, g);
		float h = mix(0.75, 1.55, INSTANCE_CUSTOM.g) * k;
		vec3 p = foot + vec3(0.866, 0.0, 0.5) * (UV.x - 0.5) * h * 0.72 + vec3(0.0, up * h, 0.0);
		p.xz += wind_dir * (0.25 + 0.45 * gust_at(foot.xz)) * wind * up * up * h;
		v_who = vec3(who * 7.0, k, h);
		POSITION = k < 0.01 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	} else {
		v_who = vec3(COLOR.r * 7.0, flame_k, COLOR.g * 2.0);
		VERTEX.xz += wind_dir * 0.28 * wind * up * up * COLOR.g * 2.0;
		VERTEX.y -= up * COLOR.g * 2.0 * 1.1 * (1.0 - smoothstep(0.0, 1.0, flame_k)) * 0.8;
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float run = TIME * 0.85 + v_who.x;
	float a = texture(noise_tex, vec2(UV.x * 0.34 + v_who.x, UV.y * 0.30 + run * 0.52)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.80 - v_who.x, UV.y * 0.62 + run * 0.95)).r;
	float n = a * 0.55 + b * 0.45;
	x += (a - 0.5) * 0.9 * up;
	float body = (1.0 - abs(x) / mix(0.80, 0.14, pow(up, 0.8))) * smoothstep(0.0, 0.10, up + 0.05);
	float heat = body * 1.1 + (n - 0.5) * 2.3 * (0.35 + up) - up * 0.75 + 0.30;
	float al = smoothstep(0.02, 0.16, heat) * clamp(v_who.y * 1.5, 0.0, 1.0);
	vec3 hot = mix(vec3(1.9, 0.26, 0.03), vec3(3.6, 1.15, 0.16), smoothstep(0.10, 0.42, heat));
	hot = mix(hot, vec3(5.2, 3.4, 1.3), smoothstep(0.50, 0.95, heat));
	ALBEDO = hot;
	ALPHA = al * (1.0 - 0.35 * up);
}
