shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 焼ける麦の煙と火の粉: one soft card above every burning tile. INSTANCE_CUSTOM = random number, size, how strong it burns.
#include "air.gdshaderinc"
varying vec3 v_who;

void vertex() {
	v_who = INSTANCE_CUSTOM.rgb;
	float up = 1.0 - UV.y;
	VERTEX = vec3(VERTEX.x * mix(1.0, 2.6, up) + up * up * 1.1, VERTEX.y * 3.2, 0.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float run = TIME * 0.22 + v_who.x * 7.0;
	float a = texture(noise_tex, vec2(UV.x * 0.30 + v_who.x, UV.y * 0.55 + run)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.80 - v_who.x, UV.y * 1.30 + run * 1.8)).r;
	float puff = smoothstep(0.40, 0.72, a * 0.6 + b * 0.4) * (1.0 - smoothstep(0.45, 1.0, abs(x))) * smoothstep(0.0, 0.18, up) * pow(1.0 - up, 1.1);
	vec3 lit = sky_light * 0.55 + sun_light * 0.16 + shade_floor + vec3(1.0, 0.34, 0.07) * 1.1 * exp(-up * 5.0);
	vec2 grid = vec2(UV.x * 34.0, UV.y * 46.0 + run * 40.0);
	vec2 cell = floor(grid);
	float spark = step(0.985, fract(sin(dot(cell, vec2(12.9898, 78.233)) + v_who.x * 9.0) * 43758.5453)) * step(length(fract(grid) - 0.5), 0.26) * step(abs(x), 0.7) * smoothstep(1.0, 0.1, up);
	ALBEDO = mix(vec3(0.34, 0.32, 0.31) * lit * (0.7 + 0.6 * b), vec3(3.4, 1.3, 0.25), spark);
	ALPHA = clamp(max(puff * 0.52, spark * 0.9) * v_who.z, 0.0, 1.0);
}
