shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 凍った湿原: a thin sheet of ice that spreads from the marked stones and cracks before it melts. No depth texture, no screen texture. COLOR.a = how far
// inside its rim (0.5 = the rim), UV = metres. grow 0 water .. 1 whole sheet; crack 0 firm .. 1 about to break.
#include "air.gdshaderinc"
uniform float grow = 0.0;
uniform float crack = 0.0;
uniform vec3 seed_a = vec3(11.3, 0.0, 16.2);         // where the cold comes from
uniform vec3 seed_b = vec3(14.8, 0.0, 11.6);
uniform sampler2DArray glass_tex : filter_linear, repeat_disable;
uniform vec4 glass_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);
uniform vec2 glass_hour = vec2(1.0, 0.0);
varying vec3 v_pos;
varying vec4 v_light;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_light = CUSTOM0;
}

void fragment() {
	vec2 p = v_pos.xz;
	float n1 = texture(noise_tex, p * 0.13).r;
	float n2 = texture(noise_tex, p * 0.61 + 0.3).r;
	float rim = (COLOR.a - 0.5) * 2.0 + (n2 - 0.5) * 0.12;
	float way = min(distance(p, seed_a.xz), distance(p, seed_b.xz));
	float front = grow * 8.2 - way + (n2 - 0.5) * 1.6;                             // needles of ice run ahead of the sheet
	if (rim < 0.0 || front < 0.0) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec2 lean = -to_eye.xz / max(to_eye.y, 0.2) * 0.10;
	float web = texture(noise_tex, p * 0.21 + 0.11).g;
	float deep = texture(noise_tex, (p + lean) * 0.21 + 0.11).g;
	float vein = smoothstep(0.42, 0.85, web) + 0.45 * smoothstep(0.42, 0.85, deep);
	float white = smoothstep(0.46, 0.66, n1) * 0.55 + 0.55 * smoothstep(0.35, 0.0, rim) + 0.6 * smoothstep(0.7, 0.0, front);
	float split = crack * smoothstep(0.30, 0.52, texture(noise_tex, p * 0.115 + 0.37).g);
	vec3 alb = mix(vec3(0.150, 0.330, 0.370), vec3(0.560, 0.720, 0.780), clamp(white + vein * 0.35, 0.0, 1.0));
	alb = mix(alb, vec3(0.80, 0.90, 0.94), clamp(vein * 0.38, 0.0, 1.0));
	alb = mix(alb, vec3(0.020, 0.085, 0.095), clamp(split * 1.2, 0.0, 0.92));
	vec4 lit = open_light(v_light);
	vec2 sl = (texture(noise_tex, p * 0.35).ba - 0.5) * 0.12;
	vec3 n = normalize(vec3(sl.x, 1.0, sl.y));
	vec3 e = alb * around(lit, n);
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.0);
	vec3 surf = sky_in(reflect(-to_eye, n)) * clamp(lit.r, 0.2, 1.0);
	vec2 guv = (p + sl * 2.0 - glass_rect.xy) / glass_rect.zw;
	if (guv.x > 0.0 && guv.x < 1.0 && guv.y > 0.0 && guv.y < 1.0) {
		vec4 g = mix(texture(glass_tex, vec3(guv, glass_hour.x)), texture(glass_tex, vec3(guv, min(glass_hour.x + 1.0, 2.0))), glass_hour.y);
		surf = mix(surf, g.rgb * g.rgb * 4.0, g.a);
	}
	float f = clamp((0.14 + 1.3 * graze) * (1.0 - 0.6 * clamp(white, 0.0, 1.0)), 0.0, 0.6);
	e = mix(e, surf, f) + vec3(0.30, 0.55, 0.65) * smoothstep(0.5, 0.0, front) * (1.0 - step(1.0, grow)) * 0.8;
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - f) * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		float shine = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 140.0) * 1.6;
		SPECULAR_LIGHT += sunlit((ALBEDO * nl + vec3(min(shine, 1.6))) * ATTENUATION * sun_light);
	}
}
