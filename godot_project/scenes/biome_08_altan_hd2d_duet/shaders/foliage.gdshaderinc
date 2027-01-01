// Willows, thorn shrubs, tufts, far groves. Two kinds of thing share this file: CARD = sprays and tufts, small pixel drawings with air between them;
// without it the closed skin of a crown (tools/trees.py, lump()), which has no holes, no discard and one side only, so the depth test throws away
// whatever lies behind it before it is painted. PEEK = this one may open round a hidden figure. COLOR = tint + how far the wind moves it,
// NORMAL = the normal of the whole cushion, so a crown is lit as one body.
#include "air.gdshaderinc"
#ifdef PEEK
#include "peek.gdshaderinc"
#endif
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform float night = 0.0;                       // by night green turns to silver
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying float v_shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = gust_at(w.xz);
	float ph = TIME * 1.9 + w.x * 0.45 + w.z * 0.36;
	vec3 to = vec3(wind_dir.x, -0.18, wind_dir.y);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * to) * (0.05 + 0.13 * gust + (0.030 + 0.045 * gust) * sin(ph) + 0.020 * sin(ph * 2.7 + w.y * 2.0)) * COLOR.a * wind;
	v_shade = cloud_shade(w.xz);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
#ifdef CARD
	vec2 step_ = vec2(textureSize(leaf_tex, 0)) * max(length(dFdx(UV)), length(dFdy(UV)));
	float far_off = clamp(log2(max(step_.x, 1.0)), 0.0, 2.0) * 0.5;               // seen from afar the gaps between leaves close
	if (t.a < mix(0.5, 0.40, far_off)) {
		discard;
	}
#endif
#ifdef PEEK
	if (!IN_SHADOW_PASS && thinned(v_pos, eye, to_eye, bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
	vec3 n = normalize(v_nor);
	vec3 alb = min(lin(COLOR.rgb) * lin(t.rgb) * vec3(4.9, 4.0, 5.0), vec3(0.90));
	alb = mix(alb, dot(alb, vec3(0.32, 0.58, 0.10)) * vec3(0.78, 1.04, 1.10), night * 0.50);
	vec4 lit = open_light(clamp(v_light, 0.0, 1.0));
	lit.r = max(lit.r * 1.30, 0.50);                                                     // light always seeps through leaves
	vec3 e = alb * (around(lit, vec3(n.x, n.y * 0.6 + 0.2, n.z)));
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.18;           // a little sun comes through the leaves
		SPECULAR_LIGHT += sunlit(ALBEDO * (smoothstep(-0.30, 1.0, nl) * 0.95 + through) * ATTENUATION * v_shade * sun_light);
	}
}
