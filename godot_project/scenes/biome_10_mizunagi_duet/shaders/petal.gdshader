shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Petals of the two cherry trees: single pixels of the world picture. INSTANCE_CUSTOM = phase, seed, speed.
#include "air.gdshaderinc"
uniform float low = 0.0;
varying float v_age;
varying float v_seed;

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_age = fract(INSTANCE_CUSTOM.r + TIME * 0.055 * INSTANCE_CUSTOM.b);
	float a = v_age;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(-a * 9.0 * (0.4 + v_seed) + sin(TIME * 1.1 + v_seed * 40.0) * 0.30, -2.6 * a - 0.35 * a * sin(a * 20.0 + v_seed * 9.0), a * 4.0 * (v_seed - 0.25) + cos(TIME * 0.9 + v_seed * 31.0) * 0.30);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c, 1.0);
	vec2 px = floor((clip.xy / clip.w * 0.5 + 0.5) * VIEWPORT_SIZE) + 0.5;
	float w = step(0.4, fract(TIME * 0.9 + v_seed * 7.0)) + 1.0;
	px += VERTEX.xy * vec2(w, 1.0) * 0.98 + vec2(w > 1.5 ? 0.5 : 0.0, 0.0);
	float on = 1.0 - step(0.5, low) * float(INSTANCE_ID & 1);
	POSITION = vec4((px / VIEWPORT_SIZE * 2.0 - 1.0) * clip.w, clip.z, clip.w) * on;
}

void fragment() {
	ALBEDO = vec3(0.86, 0.58, 0.64) * (0.30 + 0.42 * sky_light);
	ALPHA = 0.92 * smoothstep(0.0, 0.05, v_age) * smoothstep(1.0, 0.92, v_age);
}
