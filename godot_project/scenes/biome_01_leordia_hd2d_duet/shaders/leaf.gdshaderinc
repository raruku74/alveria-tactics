// Linden crowns, hedges, grass, flowers, reeds, the far trees: cards with small pixel drawings. COLOR = tint + how far the wind moves it,
// NORMAL = the normal of the whole cushion, so a crown is lit as one body.
#include "air.gdshaderinc"
#ifndef BELOW
#include "crown.gdshaderinc"
#endif
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;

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
	vec3 alb = min(lin(COLOR.rgb) * lin(t.rgb) * vec3(4.9, 4.0, 5.0), vec3(0.90));
	float d = drowned(v_pos);
	alb = sunk(alb, v_pos, d);
	vec4 lit = open_light(v_light);
	lit.r = max(lit.r * 1.25, 0.32);                                                     // light always seeps through leaves
	vec3 e = alb * (around(lit, vec3(n.x, n.y * 0.6 + 0.2, n.z)) + embers(v_pos, n));
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * smoothstep(-0.4, 0.9, dot(n, -sun_dir)) * lit.r;
#else
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.30;           // sun behind a leaf shines through it
		SPECULAR_LIGHT += sunlit(ALBEDO * (smoothstep(-0.30, 1.0, nl) * 0.95 + through) * ATTENUATION * sun_light);
	}
#endif
}
