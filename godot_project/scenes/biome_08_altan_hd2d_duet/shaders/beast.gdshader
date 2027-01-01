shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 白馬・羊: a whole herd in one draw. The mesh stands still; this shader swings its legs, neck and tail (tools/beasts.py gives every corner its limb:
// CUSTOM0 = limb / 8, share of the first joint, of the second, how far up the neck). COLOR = tint, a = shade in the folds of the body.
// INSTANCE_CUSTOM = phase of the stride, 0 stands .. 1 gallops, head down 0..1, coat.
#include "air.gdshaderinc"
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);
uniform bool mixed = false;                  // brown and black horses among the white ones
uniform bool sheep = false;                  // shorter legs, a lower neck, and it never gallops
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying float v_gloom;
varying vec3 v_coat;

void turn_xy(inout vec3 v, inout vec3 n, vec2 pivot, float a) {
	float c = cos(a), s = sin(a);
	vec2 d = v.xy - pivot;
	v.xy = pivot + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
	n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c);
}

void vertex() {
	int limb = int(CUSTOM0.r * 8.0);
	float ph = INSTANCE_CUSTOM.r, run = INSTANCE_CUSTOM.g, graze = INSTANCE_CUSTOM.b, who = INSTANCE_CUSTOM.a;
	vec3 v = VERTEX, n = NORMAL;
	float idle = TIME * (0.55 + 0.3 * who) + who * 30.0;
	if (limb >= 1 && limb <= 4) {
		bool fore = limb <= 2;
		float off = limb == 1 ? 0.46 : (limb == 2 ? 0.60 : (limb == 3 ? 0.0 : 0.13));
		float a = (ph + off) * 6.2831853;
		float swing = (sin(a) * 0.86 + (fore ? 0.16 : -0.10)) * run;
		float fold = max(cos(a), 0.0) * (fore ? -1.35 : 1.05) * run;
		turn_xy(v, n, fore ? vec2(0.425, 0.345) : vec2(-0.50, 0.375), fold * CUSTOM0.b);
		turn_xy(v, n, fore ? vec2(0.40, 0.66) : vec2(-0.40, 0.68), swing * CUSTOM0.g);
	} else if (limb == 5) {
		float nod = (sin(ph * 6.2831853 + 0.8) * 0.13 - 0.16) * run + sin(idle * 0.7) * 0.035 * (1.0 - run);
		float down = -(graze * (1.52 + 0.06 * sin(idle * 2.3))) * (1.0 - run);
		turn_xy(v, n, sheep ? vec2(0.20, 0.47) : vec2(0.40, 0.80), (nod + down * (sheep ? 0.72 : 1.0)) * smoothstep(0.0, 0.55, CUSTOM0.a));
	} else if (limb == 6 && !sheep) {
		turn_xy(v, n, vec2(-0.58, 0.86), (-0.85 * run + (sin(ph * 6.2831853) * 0.16) * run) * CUSTOM0.g);
		v.z += sin(idle * 2.6 + v.y * 2.0) * 0.07 * CUSTOM0.g;
	}
	turn_xy(v, n, vec2(0.0, 0.7), sin(ph * 6.2831853 + 2.3) * 0.085 * run);
	v.y += (sin(ph * 6.2831853 - 0.6) * 0.055 + 0.03) * run;
	VERTEX = v;
	NORMAL = n;
	v_pos = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * n);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 q = (foot.xz - floor_rect.xy) / floor_rect.zw;
	v_light = q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0 ? open_light(textureLod(floorlight_tex, q, 1.0)) : vec4(0.9, 0.10, 0.0, 0.08);
	v_gloom = COLOR.a;
	v_coat = mix(vec3(1.0), who > 0.86 ? vec3(0.78, 0.77, 0.80) : (who < 0.16 ? vec3(0.97, 0.90, 0.80) : vec3(1.0)), 0.85) * (0.94 + 0.06 * fract(who * 7.0));
	if (mixed) {
		v_coat = who < 0.36 ? vec3(0.60, 0.36, 0.22) : (who < 0.56 ? vec3(0.34, 0.25, 0.21) : (who < 0.70 ? vec3(0.78, 0.60, 0.40) : v_coat));
	}
}

void fragment() {
	vec3 n = normalize(v_nor);
	vec3 alb = lin(COLOR.rgb * v_coat) * 0.86;
	alb *= 0.93 + 0.14 * texture(noise_tex, v_pos.xy * 1.7 + v_pos.z).r;
	vec4 lit = v_light;
	float shade = clamp(v_gloom * v_gloom * 1.25, 0.0, 1.0);
	lit.r = max(lit.r, 0.5) * shade;
	lit.ga *= mix(1.5, 0.7, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	vec3 e = alb * around(lit, n) * 1.10;
	float rim = pow(1.0 - clamp(dot(n, normalize(CAMERA_POSITION_WORLD - v_pos)), 0.0, 1.0), 3.0);
	e += alb * sky_light * rim * 0.35;
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = alb * mix(0.72, 1.0, shade) * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += sunlit(ALBEDO * max(dot(NORMAL, LIGHT) * 0.92 + 0.08, 0.0) * mix(0.16, 1.0, ATTENUATION) * sun_light);
	}
}
