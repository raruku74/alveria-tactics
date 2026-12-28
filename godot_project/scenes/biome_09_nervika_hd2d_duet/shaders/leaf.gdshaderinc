// Spruce boughs, twigs with rime, dry grass, the far forest: cards with small pixel drawings. COLOR = tint + how far the wind moves it,
// NORMAL = the normal of the whole bough or cushion, so a crown is lit as one body. White dots in a drawing are snow and are lit as snow.
#include "air.gdshaderinc"
#ifndef BELOW
#include "crown.gdshaderinc"
#endif
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying float v_white;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = TIME * 1.05 + w.x * 0.45 + w.z * 0.36;
	float gust = 0.5 + 1.0 * textureLod(noise_tex, w.xz * 0.012 - vec2(TIME * 0.020, TIME * 0.008), 0.0).r;
	VERTEX += vec3(1.0, 0.30, 0.55) * (0.034 * sin(ph) + 0.018 * sin(ph * 2.7 + w.y * 2.0) + 0.015) * COLOR.a * gust * wind;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec2 step_ = vec2(textureSize(leaf_tex, 0)) * max(length(dFdx(UV)), length(dFdy(UV)));
	float far_off = clamp(log2(max(step_.x, 1.0)), 0.0, 2.0) * 0.5;               // seen from afar the gaps between leaves close
	if (t.a < mix(0.5, 0.40, far_off)) {
		discard;
	}
#ifdef BELOW
	if (v_pos.y < level - 0.03) {
		discard;
	}
#else
	if (!IN_SHADOW_PASS && thinned(v_pos, eye, to_eye, bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
	vec3 n = normalize(v_nor);
	float white = smoothstep(0.50, 0.75, min(t.r, t.g));
	vec3 alb = min(lin(COLOR.rgb) * lin(t.rgb) * 3.4, vec3(0.90));
	alb = mix(alb, vec3(0.80, 0.84, 0.92) * (0.70 + 0.30 * t.g), fresh * 0.55 * smoothstep(0.40, 0.75, texture(noise_tex, v_pos.xz * 0.9 + v_pos.y * 0.4).r) * step(0.2, v_nor.y));
	vec4 lit = open_light(v_light);
	lit.r = max(lit.r, 0.20);                                                     // light always seeps through leaves
	vec3 e = alb * around(lit, vec3(n.x, n.y * 0.6 + 0.2, n.z));
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * smoothstep(-0.4, 0.9, dot(n, -sun_dir)) * lit.r;
#else
	v_white = white;
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
	ROUGHNESS = 1.0;
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.30;           // sun behind a leaf shines through it
		SPECULAR_LIGHT += sunlit(ALBEDO * (smoothstep(-0.30, 1.0, nl) * 0.95 + through * (1.0 - v_white)) * ATTENUATION * sun_light);
	}
#endif
}
