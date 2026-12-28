shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Sparks and ash: single pixels of the world picture. INSTANCE_CUSTOM = phase, seed, speed, kind (0 ash, 1 fire, 2 molten iron).
#include "air.gdshaderinc"
uniform float heat = 0.0;
uniform float hour = 0.0;
uniform float low = 0.0;
varying float v_age;
varying float v_kind;
varying float v_seed;

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_kind = INSTANCE_CUSTOM.a;
	vec3 c = MODEL_MATRIX[3].xyz;
	float sp = INSTANCE_CUSTOM.b;
	float on = 1.0;
	if (v_kind < 0.5) {
		v_age = fract(INSTANCE_CUSTOM.r + TIME * 0.035 * sp);
		c.y = mix(8.0, 0.2, v_age);
		c.x += v_age * 5.0 + sin(TIME * 0.6 + v_seed * 30.0) * 0.4 - 2.5;
		c.z += cos(TIME * 0.5 + v_seed * 20.0) * 0.4;
	} else if (v_kind < 1.5) {
		v_age = fract(INSTANCE_CUSTOM.r + TIME * 0.34 * sp);
		float a = v_age;
		c += vec3(0.9 * a + sin(v_seed * 50.0 + a * 9.0) * 0.22, 2.4 * a, sin(v_seed * 90.0 + a * 7.0) * 0.22);
	} else {
		v_age = fract(INSTANCE_CUSTOM.r + TIME * 1.25 * sp);
		float a = v_age;
		float an = v_seed * 6.2832;
		c += vec3(cos(an), 0.0, sin(an)) * a * (0.35 + 0.9 * fract(v_seed * 7.3)) + vec3(0.0, a * 2.3 * (0.5 + fract(v_seed * 3.7)) - 2.9 * a * a, 0.0);
		on = step(fract(v_seed * 13.7), heat * 1.05 - 0.05);
	}
	on *= 1.0 - step(0.5, low) * float(INSTANCE_ID & 1);           // light mode: half of them
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c, 1.0);
	vec2 px = floor((clip.xy / clip.w * 0.5 + 0.5) * VIEWPORT_SIZE) + 0.5;
	float w = v_kind < 0.5 ? 1.0 : (fract(v_seed * 5.1) > 0.72 ? 2.0 : 1.0);
	px += VERTEX.xy * w * 0.98 + (w > 1.5 ? 0.5 : 0.0);
	POSITION = vec4((px / VIEWPORT_SIZE * 2.0 - 1.0) * clip.w, clip.z, clip.w) * on;
}

void fragment() {
	if (v_kind < 0.5) {
		ALBEDO = mix(vec3(0.62, 0.60, 0.58), fire_light * 0.45, step(0.80, v_seed) * smoothstep(0.2, 0.6, hour)) * mix(1.0, 0.45, hour);
		ALPHA = 0.55 * smoothstep(0.0, 0.1, v_age) * smoothstep(1.0, 0.9, v_age);
	} else {
		float a = v_age;
		vec3 c = mix(vec3(1.0, 0.78, 0.30), vec3(0.95, 0.20, 0.03), smoothstep(0.15, 0.75, a));
		ALBEDO = c * 1.2;
		ALPHA = step(a, 0.86) * (0.6 + 0.4 * step(0.4, fract(TIME * 6.0 + v_seed * 9.0)));
	}
}
