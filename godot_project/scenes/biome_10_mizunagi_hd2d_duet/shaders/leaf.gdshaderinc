// Needles, leaves, blossom, grass and reeds: cards with small pixel drawings. COLOR = tint + how far the wind moves it,
// NORMAL = the normal of the whole cushion, so a crown is lit as one round body.
#include "air.gdshaderinc"
#include "tide.gdshaderinc"
#ifndef BELOW
#include "peek.gdshaderinc"
#endif

uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = TIME * 1.15 + w.x * 0.55 + w.z * 0.40;
	float gust = 0.6 + 0.8 * textureLod(noise_tex, w.xz * 0.012 - vec2(TIME * 0.018, TIME * 0.006), 0.0).r;
	VERTEX += vec3(1.0, 0.18, 0.55) * (0.045 * sin(ph) + 0.022 * sin(ph * 2.7 + w.y * 2.0) + 0.02) * COLOR.a * gust;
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
	if (t.a < mix(0.5, 0.34, far_off)) {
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
	vec3 alb = lin(COLOR.rgb) * 2.6;
	vec4 lit = open_light(v_light);
	lit.r = max(lit.r, 0.16);                                                     // light always seeps through leaves
	vec3 amb = lit.r * sky_light * (0.72 + 0.42 * n.y) + lit.g * bounce_light + fire(lit.b) + shade_floor;
	vec3 e = alb * amb;
#ifdef BELOW
	e += alb * sun_light * smoothstep(-0.4, 0.9, dot(n, -sun_dir)) * lit.r;
	v_sunk = vec2(0.0, 1.0);
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	v_sunk = drown(e, alb, v_pos, n, to_eye);
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, haze_color, k);
#endif
	ROUGHNESS = 1.0;
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.45;           // sun behind a leaf shines through it
		DIFFUSE_LIGHT += (smoothstep(-0.42, 0.95, nl) * 0.95 + through) * ATTENUATION * sun_light * drift(v_pos) * v_sunk.y;
	}
#endif
}
