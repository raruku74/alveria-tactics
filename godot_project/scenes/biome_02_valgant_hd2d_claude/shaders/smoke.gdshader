shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Chimney smoke and steam. INSTANCE_CUSTOM = phase, seed, strength, steam.
#include "air.gdshaderinc"
uniform vec3 smoke = vec3(0.3);
uniform vec3 smoke_lit = vec3(0.5);
uniform float cut_y = 100.0;
varying float v_age;
varying float v_seed;
varying float v_power;
varying float v_steam;
varying vec3 v_pos;

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_steam = INSTANCE_CUSTOM.a;
	v_age = fract(INSTANCE_CUSTOM.r + TIME / (v_steam > 0.5 ? 3.2 : 26.0));
	v_power = INSTANCE_CUSTOM.b;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	float a = v_age;
	c += (v_steam > 0.5 ? vec3(0.6, 2.2, -0.1) : vec3(9.0 * a, 6.8 - 1.6 * a, -2.0 * a) * s) * a;
	c += vec3(sin(v_seed * 40.0 + a * 7.0), 0.0, cos(v_seed * 31.0 + a * 6.0)) * 0.4 * s * a;
	float size = s * (v_steam > 0.5 ? mix(0.4, 2.0, sqrt(a)) : mix(0.62, 5.4, pow(a, 0.72))) * (0.8 + 0.5 * v_seed);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	float an = v_seed * 6.28 + a * (v_seed - 0.5) * 2.0;
	v.xy += mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * VERTEX.xy * size;
	v_pos = c;
	bool gone = (low > 0.5 && (INSTANCE_ID & 1) == 1) || (cut_y < 20.0 && MODEL_MATRIX[3].x < 19.5 && v_steam < 0.5);
	POSITION = gone ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = soft(UV * 0.30 + vec2(v_seed * 3.0, v_seed * 7.0 - v_age * 0.25)) * 0.6 + soft(UV * 0.85 + v_seed * 5.0 + v_age * 0.3) * 0.4;
	float body = smoothstep(1.0, 0.15, r + (0.5 - n) * 1.7);
	float a = body * smoothstep(0.0, 0.05, v_age) * pow(1.0 - v_age, 1.3) * v_power * (v_steam > 0.5 ? 0.40 : 0.44);
	if (a < 0.004) {
		discard;
	}
	float lit = smoothstep(0.32, 0.70, n);
	vec3 c = mix(smoke, smoke_lit, lit);
	c += (v_steam > 0.5 ? pour_light * 0.35 * exp(-v_age * 3.0) : fire_light * 0.22 * exp(-v_age * 16.0));
	ALBEDO = mix(c, haze_color, air(v_pos).x * 0.8);
	ALPHA = min(a, 0.85);
}
