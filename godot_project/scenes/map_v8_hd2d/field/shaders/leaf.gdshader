shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_opaque;
// Trees, ivy, ferns and grass: cards with small drawings (tools/flora.py). COLOR = tint / 2 + how far the wind moves it, NORMAL = the normal
// of the whole crown, so it is lit as one body. OPAQUE CUTOUT: discard only, ALPHA is never written.
#include "common.gdshaderinc"
#include "baked.gdshaderinc"
#include "roof.gdshaderinc"
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 peek[6];                          // crowns open softly round a hidden figure: chest, radius (0 = nobody)
uniform float wind = 1.0;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_bake;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = TIME * 1.25 + w.x * 0.55 + w.z * 0.42;
	float gust = 0.35 + 1.3 * textureLod(noise_tex, w.xz * 0.016 - vec2(TIME * 0.026, TIME * 0.010), 0.0).r;
	VERTEX += vec3(1.0, 0.22, -0.40) * (0.050 * sin(ph) + 0.022 * sin(ph * 2.9 + w.y * 2.0) + 0.030) * COLOR.a * gust * wind;
	v_pos = w;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_bake = CUSTOM0 * CUSTOM0 * light_scale;
}

bool thinned(vec3 p, vec3 to_eye, float dither) {
	dither = clamp(smoothstep(0.30, 0.70, texture(noise_tex, vec2(p.x + p.y * 0.7, p.z - p.y * 0.6) * 0.95).r) * 0.75 + dither * 0.25, 0.0, 0.98);      // twig by twig
	for (int i = 0; i < 6; i++) {
		if (peek[i].w > 0.0) {
			vec3 d = p - peek[i].xyz;
			float along = dot(d, to_eye);
			if (along > 0.35 && p.y > peek[i].y - 0.30 && 1.0 - smoothstep(peek[i].w * 0.52, peek[i].w * 1.24, length(d - to_eye * along)) > 0.12 + dither * 0.84) {
				return true;
			}
		}
	}
	return false;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	if (t.a < 0.5) {
		discard;
	}
	if (!IN_SHADOW_PASS && (roof_share(v_pos) > bayer4(FRAGCOORD.xy) || thinned(v_pos, normalize(CAMERA_POSITION_WORLD - v_pos), bayer4(FRAGCOORD.xy)))) {
		discard;
	}
	vec3 tint = COLOR.rgb * 2.0;
	vec3 alb = t.rgb * t.rgb * tint * tint;
	alb = min(mix(alb, vec3(dot(alb, vec3(0.3, 0.6, 0.1))), 0.22) * vec3(1.02, 0.96, 1.0), vec3(0.62));
	vec3 n = normalize(v_nor);
	vec3 lit = alb * ((max(v_bake.x, 0.42) * sky_light * (0.85 + 0.25 * n.y) + v_bake.y * bounce_light) * evening + firelight(v_bake.z) + spell(v_pos, n) * 1.6);
	vec2 h = veil(v_pos);
	vec3 dim = dusk_at(v_pos);
	EMISSION = veiled(lit, v_pos, h) * dim;
	ALBEDO = alb * (1.0 - h.x) * (1.0 - h.y) * dim;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.30;          // sun behind a leaf shines through it
	DIFFUSE_LIGHT += (smoothstep(-0.35, 1.0, nl) * 0.95 + through) * LIGHT_COLOR * ATTENUATION / PI;
}
