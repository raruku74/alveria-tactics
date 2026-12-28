shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Chimney smoke and steam: soft puffs that rise, lean with the wind and thin out. INSTANCE_CUSTOM = phase, seed, strength, steam.
#include "air.gdshaderinc"
uniform vec3 smoke = vec3(0.3);
uniform float low = 0.0;
varying float v_age;
varying float v_seed;
varying float v_power;
varying float v_steam;
varying float v_high;

void vertex() {
	v_seed = INSTANCE_CUSTOM.g;
	v_steam = INSTANCE_CUSTOM.a;
	float life = v_steam > 0.5 ? 2.6 : 15.0;
	v_age = fract(INSTANCE_CUSTOM.r + TIME / life);
	v_power = INSTANCE_CUSTOM.b;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	float a = v_age;
	vec3 wind = v_steam > 0.5 ? vec3(0.7, 1.9, -0.15) : vec3(5.2 * a, 6.2, 1.2 * a);
	c += wind * a * (v_steam > 0.5 ? 1.0 : s);
	c += vec3(sin(v_seed * 40.0 + a * 7.0), 0.0, cos(v_seed * 31.0 + a * 6.0)) * 0.35 * s * a;
	v_high = c.y;
	float size = s * (v_steam > 0.5 ? mix(0.5, 2.2, sqrt(a)) : mix(0.75, 4.6, pow(a, 0.7))) * (0.8 + 0.5 * v_seed);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xy += VERTEX.xy * size;
	POSITION = low > 0.5 && (INSTANCE_ID & 1) == 1 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;      // light mode: every other puff stays away
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float n = soft(UV * 0.24 + vec2(v_seed * 3.0, v_seed * 7.0 - v_age * 0.10)) * 0.65 + soft(UV * 0.62 + v_seed * 5.0) * 0.35;
	float body = smoothstep(1.0, 0.25, r + (0.5 - n) * 1.5);
	float a = body * smoothstep(0.0, 0.06, v_age) * pow(1.0 - v_age, 1.4) * v_power * (v_steam > 0.5 ? 0.62 : 0.56);
	a = floor(a * 9.0 + bayer4(FRAGCOORD.xy)) / 9.0;
	if (a < 0.02) {
		discard;
	}
	float lit = smoothstep(0.30, 0.72, n + (0.5 - UV.y) * 0.5);
	vec3 c = smoke * mix(0.55, 1.35, lit);
	float ember = exp(-v_age * 7.0);
	c += (v_steam > 0.5 ? pour_light * 0.60 * exp(-v_age * 3.0) : fire_light * 0.20 * ember) * (1.2 - lit * 0.5);
	ALBEDO = c;
	ALPHA = min(a, 0.86);
}
