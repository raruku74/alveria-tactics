shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Petals of the cherry trees that turn in the wind. INSTANCE_CUSTOM = phase, seed, speed.
#include "air.gdshaderinc"
varying float v_age;
varying float v_turn;

void vertex() {
	float seed = INSTANCE_CUSTOM.g;
	v_age = fract(INSTANCE_CUSTOM.r + TIME * 0.040 * INSTANCE_CUSTOM.b);
	float a = v_age;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(-a * 12.0 * (0.4 + seed) + sin(TIME * 1.1 + seed * 40.0) * 0.35, -3.6 * a - 0.45 * a * sin(a * 20.0 + seed * 9.0), a * 5.0 * (seed - 0.25) + cos(TIME * 0.9 + seed * 31.0) * 0.35);
	float t = TIME * (1.6 + seed * 2.0) + seed * 50.0;
	v_turn = cos(t);
	vec2 q = VERTEX.xy * vec2(0.052, 0.038 * (0.25 + 0.75 * abs(v_turn)));
	q = mat2(vec2(cos(t * 0.7), sin(t * 0.7)), vec2(-sin(t * 0.7), cos(t * 0.7))) * q;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(c, 1.0) + vec4(q, 0.0, 0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (dot(p, p) > 1.0) {
		discard;
	}
	ALBEDO = vec3(0.80, 0.42, 0.50) * (sky_light * 0.75 + sun_light * (0.30 + 0.30 * abs(v_turn)));
	ALPHA = 0.95 * smoothstep(0.0, 0.05, v_age) * smoothstep(1.0, 0.92, v_age);
}
