shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Sparks and ash. INSTANCE_CUSTOM = phase, seed, speed, kind (0 ash, 1 fire, 2 molten iron). MODEL scale.x = reach.
#include "air.gdshaderinc"
uniform float heat = 0.0;
varying float v_age;
varying float v_kind;
varying float v_seed;

vec3 path(vec3 c, float a, float s, float kind) {
	if (kind < 1.5) {
		return c + vec3(1.1 * a + sin(s * 50.0 + a * 9.0) * 0.22 * a, 3.0 * a, sin(s * 90.0 + a * 7.0) * 0.22 * a);
	}
	float an = s * 6.2832;
	return c + vec3(cos(an), 0.0, sin(an)) * a * (0.35 + 1.0 * fract(s * 7.3)) + vec3(0.0, a * 2.4 * (0.5 + fract(s * 3.7)) - 3.0 * a * a, 0.0);
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_kind = INSTANCE_CUSTOM.a;
	vec3 c = MODEL_MATRIX[3].xyz;
	float sp = INSTANCE_CUSTOM.b;
	float on = 1.0;
	vec3 to;
	if (v_kind < 0.5) {
		v_age = fract(INSTANCE_CUSTOM.r + TIME * 0.030 * sp);
		c.y = mix(9.0, 0.1, v_age);
		c.x += v_age * 5.0 + sin(TIME * 0.6 + v_seed * 30.0) * 0.4 - 2.5;
		c.z += cos(TIME * 0.5 + v_seed * 20.0) * 0.4;
		to = c + vec3(0.0, 0.001, 0.0);
	} else {
		float rate = v_kind < 1.5 ? 0.34 : 1.25;
		v_age = fract(INSTANCE_CUSTOM.r + TIME * rate * sp);
		vec3 o = c;
		c = path(o, v_age, v_seed, v_kind);
		to = path(o, v_age + (v_kind < 1.5 ? 0.012 : 0.045), v_seed, v_kind);
		on = v_kind < 1.5 ? 1.0 : step(fract(v_seed * 13.7), heat * 1.05 - 0.05);
	}
	on *= 1.0 - step(0.5, low) * float(INSTANCE_ID & 1);
	vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c, 1.0), q = PROJECTION_MATRIX * VIEW_MATRIX * vec4(to, 1.0);
	vec2 a = p.xy / p.w * VIEWPORT_SIZE * 0.5, b = q.xy / q.w * VIEWPORT_SIZE * 0.5;
	vec2 d = b - a;
	float len = length(d);
	d = len > 0.01 ? d / len : vec2(1.0, 0.0);
	float w = clamp(0.013 * PROJECTION_MATRIX[1][1] / p.w * VIEWPORT_SIZE.y * 0.5, 0.8, 5.0) * (0.6 + 0.8 * fract(v_seed * 5.1));
	a += d * (VERTEX.x * (w * 2.0 + len) + len * 0.5) + vec2(-d.y, d.x) * VERTEX.y * w * 2.0;
	POSITION = vec4(a / VIEWPORT_SIZE * 2.0 * p.w, p.z, p.w) * on;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = smoothstep(1.0, 0.3, r);
	if (v_kind < 0.5) {
		vec3 c = mix(sky_light * 0.35, fire_light * 0.6, step(0.80, v_seed) * smoothstep(0.2, 0.6, hour));
		float a = 0.45 * smoothstep(0.0, 0.1, v_age) * smoothstep(1.0, 0.9, v_age) * k;
		ALBEDO = c * a;
		ALPHA = a;
	} else {
		vec3 c = mix(vec3(3.4, 1.9, 0.6), vec3(1.6, 0.20, 0.02), smoothstep(0.10, 0.70, v_age));
		float a = k * smoothstep(1.0, 0.7, v_age) * (0.6 + 0.4 * step(0.4, fract(TIME * 6.0 + v_seed * 9.0)));
		ALBEDO = c * a;
		ALPHA = a * 0.5;
	}
}
