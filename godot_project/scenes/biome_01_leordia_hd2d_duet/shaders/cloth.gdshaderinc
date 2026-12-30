// 布: banners. COLOR.rgb = dye, COLOR.a = how far the wind moves it. Sun that falls on one side glows through on the other.
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform float wind = 1.0;
uniform float through = 0.62;                // how much light comes through the cloth
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;

void vertex() {
	UV.x -= floor(UV.x / 64.0 + 0.0001) * 64.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.55 + 0.9 * textureLod(noise_tex, w.xz * 0.015 - vec2(TIME * 0.022, TIME * 0.008), 0.0).r;
	float ph = TIME * 1.7 + w.x * 1.9 + w.z * 1.4;
	float a = (0.060 * sin(ph) + 0.030 * sin(ph * 2.3 + w.x * 3.0)) * COLOR.a * gust * wind;
	if (abs(NORMAL.y) > 0.5) {
		VERTEX.y += a * 1.5;                                                       // both sides of a cloth move alike
	} else {
		VERTEX += vec3(-0.35, 0.0, 0.94) * (a + 0.05 * COLOR.a * gust * wind) + vec3(0.6, 0.0, 0.2) * a * 0.5;
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float dither = bayer4(FRAGCOORD.xy);
#ifdef BELOW
	if (v_pos.y < level) {
		discard;
	}
#endif
	if (!IN_SHADOW_PASS && (windowed(v_pos, eye, dither) < 0.0)) {
		discard;
	}
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 uv = UV - vec2(2.0, 0.0);
	vec3 alb = lin(COLOR.rgb);
	float fade = texture(noise_tex, uv * 0.31).r;
	alb *= 0.86 + 0.40 * fade;
	vec2 thr = abs(fract(uv * 27.0) - 0.5);                                    // threads as wide as a pixel of the figures
	float fine = smoothstep(0.8, 0.2, max(fwidth(uv.x), fwidth(uv.y)) * 27.0);
	alb *= 1.0 + (step(thr.x, 0.25) - 0.5) * (step(thr.y, 0.25) - 0.5) * 0.35 * fine;
	vec2 fold = texture(noise_tex, uv * vec2(0.36, 0.21)).ba - 0.5;             // soft creases
	vec3 wn = normalize(n + vec3(fold.x, 0.0, fold.y) * 0.55);
	vec4 lit = open_light(v_light);
	lit.r = max(lit.r, 0.55);                    // a flag hangs free: the sky reaches it from both sides, so its green stays green in the shade
	float behind = smoothstep(0.0, 0.7, dot(n, sun_dir));                       // the sun stands on the other side
	vec3 glow = alb * alb * 1.5 * sun_light * behind * through * (1.0 - 0.45 * fade);
	vec3 e = alb * (around(lit, n) + embers(v_pos, n)) + glow;
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * max(dot(n, -sun_dir), 0.0);
#else
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += sunlit(ALBEDO * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * sun_light);
	}
#endif
}
