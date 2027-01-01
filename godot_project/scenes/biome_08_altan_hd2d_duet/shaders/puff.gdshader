shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft balls of smoke, dust and spray, all in one draw each. The instance stands where a ball is born.
// kind 0, 野火の煙: INSTANCE_CUSTOM.r, g = two random numbers; a ball is as thick as burn_tex says for the tile below, and the wind carries it three tiles off.
// kind 1, 土煙と水しぶき of a running herd: INSTANCE_CUSTOM = when it was born (seconds of `clock`), a random number, 1 = spray, size; stage/herd.gd gives birth.
#include "air.gdshaderinc"
uniform int kind = 0;
uniform float clock = 0.0;
varying vec3 v_pos;
varying vec4 v_who;                          // random number, thickness, spray, age 0..1

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 p = foot;
	float size, thick, age;
	if (kind == 0) {
		float r = INSTANCE_CUSTOM.r;
		age = fract(TIME * (0.21 + 0.06 * INSTANCE_CUSTOM.g) + r);
		thick = burn_raw(foot.xz).a * smoothstep(0.0, 0.12, age) * pow(1.0 - age, 1.1);
		p.y += 0.25 + age * 2.1 + sqrt(age) * 0.5;
		p.xz += wind_dir * (age * age * 2.6 + age * 1.5) * wind + vec2(cos(r * 40.0), sin(r * 40.0)) * 0.3;
		size = 0.55 + 2.3 * age;
		v_who = vec4(r, thick * 0.62, 0.0, age);
	} else {
		float life = INSTANCE_CUSTOM.b > 0.5 ? 0.75 : 1.7;
		age = (clock - INSTANCE_CUSTOM.r) / life;
		float on = step(0.0, age) * step(age, 1.0);
		age = clamp(age, 0.0, 1.0);
		float r = INSTANCE_CUSTOM.g;
		if (INSTANCE_CUSTOM.b > 0.5) {
			p += vec3(cos(r * 40.0) * 0.5, 0.0, sin(r * 40.0) * 0.5) * age;
			p.y += (1.5 + 0.9 * r) * age - 2.2 * age * age + 0.1;
			size = 0.35 + 0.55 * age;
		} else {
			p.y += 0.15 + 0.55 * sqrt(age);
			p.xz += wind_dir * age * 1.1 * wind;
			size = 0.45 + 1.15 * sqrt(age);
		}
		size *= INSTANCE_CUSTOM.a;
		v_who = vec4(r, on * pow(1.0 - age, 1.3) * smoothstep(0.0, 0.08, age) * (INSTANCE_CUSTOM.b > 0.5 ? 0.85 : 0.50), INSTANCE_CUSTOM.b, age);
	}
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float c = cos(v_who.x * 20.0 + v_who.w), s = sin(v_who.x * 20.0 + v_who.w);
	v.xy += mat2(vec2(c, s), vec2(-s, c)) * (UV - 0.5) * size;
	v_pos = p;
	POSITION = v_who.y < 0.004 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = UV - 0.5;
	float n = texture(noise_tex, UV * 0.20 + v_who.x).r * 0.6 + texture(noise_tex, UV * 0.55 - v_who.x).r * 0.4;
	float ball = smoothstep(0.50, 0.12, length(q) + (n - 0.5) * 0.45);
	vec3 lit = sky_light * 0.85 + sun_light * 0.24 + shade_floor * 2.0;
	vec3 c = kind == 0 ? mix(vec3(0.30, 0.27, 0.25), vec3(0.74, 0.71, 0.68), clamp(v_who.w * 1.6 + n - 0.3, 0.0, 1.0)) : mix(vec3(0.66, 0.54, 0.38), vec3(1.0, 1.05, 1.08), v_who.z);
	c *= lit * (0.75 + 0.5 * n);
	if (kind == 0) {
		c += vec3(1.0, 0.28, 0.05) * 0.55 * exp(-v_who.w * 9.0);                     // lit from below by the fire
	}
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = mix(c, air.rgb, air.a);
	ALPHA = clamp(ball * v_who.y, 0.0, 1.0);
}
