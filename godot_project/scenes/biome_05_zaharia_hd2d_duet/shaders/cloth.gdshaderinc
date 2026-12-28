// 日除け布: awnings and banners. COLOR.rgb = dye, COLOR.a = how far the wind moves it. UV.x carries the weave (64 per kind):
// 0 plain 1 broad stripes 2 golden border 3 hem 4 banner with a border. Sun that falls on one side glows through on the other.
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform float wind = 1.0;
uniform float through = 0.62;                // how much light comes through the cloth
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;
varying float v_top;

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0;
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

vec3 weave(vec2 uv, vec3 dye, float loose) {                                             // uv in metres
	vec3 cream = vec3(0.80, 0.68, 0.46), gold = vec3(0.70, 0.40, 0.08);
	vec3 c = dye;
	if (v_kind == 1) {
		float x = fract(uv.x / 0.62);
		float w = fwidth(uv.x / 0.62);
		float s = smoothstep(0.30 - w, 0.30 + w, abs(x - 0.5));
		c = mix(dye, cream, s);
		c = mix(c, dye * 0.45, smoothstep(0.035 + w, 0.02, abs(abs(x - 0.5) - 0.24)));
	} else if (v_kind == 2) {
		float e = loose * 2.67;                                                   // about metres to the hem, see goods.py: awning()
		float w = fwidth(e);
		c = mix(c, gold, smoothstep(0.034 + w, 0.030 - w, abs(e - 0.17)));
		c = mix(c, gold, smoothstep(0.014 + w, 0.010 - w, abs(e - 0.24)));
		vec2 q = abs(fract(uv / 0.52 + vec2(0.0, 0.5 * mod(floor(uv.x / 0.52), 2.0))) - 0.5);
		float d = min(q.x + q.y, max(q.x, q.y) * 1.41);
		c = mix(c, gold, smoothstep(0.10 + w * 2.0, 0.09, d) * step(0.32, e) * 0.9);
	} else if (v_kind == 3) {
		c = mix(dye, gold, smoothstep(0.55, 0.62, uv.y / 0.16) * 0.0 + smoothstep(0.028, 0.018, abs(uv.y - 0.030)));
	} else if (v_kind == 4) {
		float e = min(uv.x, 0.58 - uv.x);
		c = mix(c, gold, smoothstep(0.018, 0.012, abs(e - 0.050)) + smoothstep(0.008, 0.004, abs(e - 0.085)));
	}
	return c;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float dither = bayer4(FRAGCOORD.xy);
#ifdef BELOW
	if (v_pos.y < level) {
		discard;
	}
#endif
	if (!IN_SHADOW_PASS && (cut_away(v_pos, eye, dither) || gone > 0.001 && texture(noise_tex, UV * 0.23).r * 0.55 + dither * 0.45 < gone * 1.15)) {
		discard;
	}
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 uv = UV - vec2(2.0, 0.0);
	vec3 alb = weave(uv, lin(COLOR.rgb), COLOR.a);
	float fade = texture(noise_tex, uv * 0.31).r;
	alb *= 0.86 + 0.40 * fade;
	vec2 thr = abs(fract(uv * 27.0) - 0.5);                                    // threads as wide as a pixel of the figures
	float fine = smoothstep(0.8, 0.2, max(fwidth(uv.x), fwidth(uv.y)) * 27.0);
	alb *= 1.0 + (step(thr.x, 0.25) - 0.5) * (step(thr.y, 0.25) - 0.5) * 0.35 * fine;
	vec2 fold = texture(noise_tex, uv * vec2(0.36, 0.21)).ba - 0.5;             // soft creases
	vec3 wn = normalize(n + vec3(fold.x, 0.0, fold.y) * 0.55);
	vec4 lit = open_light(v_light);
	float behind = smoothstep(0.0, 0.7, dot(n, sun_dir));                       // the sun stands on the other side
	vec3 glow = alb * alb * 1.5 * sun_light * behind * through * (1.0 - 0.45 * fade);
	vec3 e = alb * around(lit, n) + glow;
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * max(dot(n, -sun_dir), 0.0);
#else
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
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
