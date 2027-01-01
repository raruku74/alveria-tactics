shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 穂草の原の芯: the closed cushion below the plumes. No holes, no discard: hundreds of blades drawn on one skin that the depth test sorts away early.
// UV = metres across and up the picture, COLOR = tint, height inside the grass.
#include "air.gdshaderinc"
#include "wind.gdshaderinc"
uniform sampler2DArray skin_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 press[16];
uniform int press_n = 0;
uniform float mow = 0.0;                     // 1: the grass ducks, so that marks on the tiles can be read
uniform float tall = 0.55;                   // metres of a whole cushion
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying vec4 v_burn;
varying vec2 v_air;                          // gust, shadow of a cloud

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 burn = burn_at(w.xz);
	float low = 0.0;
	for (int i = 0; i < min(press_n, 16); i++) {
		low = max(low, smoothstep(press[i].z * 1.15, press[i].z * 0.45, distance(w.xz, press[i].xy)) * press[i].w);
	}
	float gone = max(max(max(burn.r, burn.b * 0.84), low * 0.72), mow * 0.80);
	w.y -= tall * COLOR.a * gone + 0.06 * burn.r;
	float gust = gust_at(w.xz);
	w.xz += wind_dir * COLOR.a * (0.05 + 0.16 * gust + 0.03 * sin(TIME * 2.3 + w.x + w.z)) * wind * (1.0 - gone);
	v_pos = w;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
	v_burn = burn;
	v_air = vec2(gust * wind, cloud_shade(w.xz));
	float lean = dot(wind_dir, vec2(0.866, 0.5)) * (0.05 * gust + 0.018 * sin(TIME * 2.3 + w.x * 0.8 + w.z * 0.6)) * wind;
	UV = vec2(dot(w.xz, vec2(0.866, 0.5)) - lean, dot(w.xz, vec2(-0.5, 0.866)) * 0.42 - w.y * 0.90);          // always upright for the fixed camera, whatever the wind does
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * 0.2109375;
	vec4 s = texture(skin_tex, vec3(uv, 23.0));
	vec3 alb = lin(COLOR.rgb) * mix(vec3(0.20, 0.175, 0.105), lin(s.rgb), 0.62) * vec3(1.75, 1.56, 1.16);
	float up = clamp(COLOR.a + (s.a - 0.5) * 0.5, 0.0, 1.0);
	float deep = mix(0.30, 1.05, smoothstep(0.05, 0.85, up));
	alb *= mix(vec3(0.90, 1.02, 0.84), vec3(1.10, 1.02, 0.94), up);
	alb = mix(alb, alb * vec3(1.20, 1.16, 1.08), v_air.x * 0.7);
	alb = mix(alb, alb * vec3(1.06, 0.90, 0.68), v_burn.b * 0.6);
	alb = mix(alb, vec3(0.020, 0.018, 0.017) * (0.4 + 1.4 * s.a), clamp(v_burn.r + v_burn.g * 0.5, 0.0, 1.0));
	vec3 n = normalize(v_nor);
	vec4 lit = open_light(clamp(v_light, 0.0, 1.0));
	lit.r = max(lit.r, 0.5);
	vec3 e = alb * around(lit, n) * deep + embers(v_pos, v_burn);
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = alb * deep * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 2.0) * 0.40;
		SPECULAR_LIGHT += sunlit(ALBEDO * (0.30 + 0.62 * max(dot(NORMAL, LIGHT), 0.0) + through) * ATTENUATION * v_air.y * sun_light);
	}
}
