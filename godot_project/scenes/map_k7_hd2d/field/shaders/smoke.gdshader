shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Smoke of the hearths. INSTANCE_CUSTOM = phase, seed, strength.
#include "common.gdshaderinc"
uniform vec3 smoke = vec3(0.20, 0.17, 0.20);
uniform vec3 smoke_lit = vec3(0.62, 0.42, 0.30);
varying float v_age;
varying float v_seed;
varying float v_power;
varying vec3 v_pos;

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_age = fract(INSTANCE_CUSTOM.r + TIME / 22.0);
	v_power = INSTANCE_CUSTOM.b;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	float a = v_age;
	c += vec3(6.0 * a, 5.6 - 1.4 * a, -2.4 * a) * s * a + vec3(sin(v_seed * 40.0 + a * 7.0), 0.0, cos(v_seed * 31.0 + a * 6.0)) * 0.3 * s * a;
	float size = s * mix(0.5, 3.6, pow(a, 0.72)) * (0.8 + 0.5 * v_seed);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	float an = v_seed * 6.28 + a * (v_seed - 0.5) * 2.0;
	v.xy += mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * VERTEX.xy * size;
	v_pos = c;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = soft(UV * 0.30 + vec2(v_seed * 3.0, v_seed * 7.0 - v_age * 0.25)) * 0.6 + soft(UV * 0.85 + v_seed * 5.0 + v_age * 0.3) * 0.4;
	float a = smoothstep(1.0, 0.15, r + (0.5 - n) * 1.7) * smoothstep(0.0, 0.05, v_age) * pow(1.0 - v_age, 1.3) * v_power * 0.34;
	if (a < 0.004) {
		discard;
	}
	ALBEDO = mix(smoke, smoke_lit, smoothstep(0.32, 0.70, n)) * evening * dusk;
	ALPHA = min(a, 0.7);
}
