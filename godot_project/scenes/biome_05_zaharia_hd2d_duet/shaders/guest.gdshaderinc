// For models that are dropped into the stage (a .glb below the node "Guests"): their own colours, lit by the baked light of the place
// where they stand, opened by the cut and seen in the water like everything else.
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform sampler2D color_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 color = vec4(1.0);
uniform vec4 glow = vec4(0.0);
uniform float cut = 0.0;
uniform float relief = 0.0;
uniform float lamp_k = 0.0;
uniform float tone = 1.0;         // below 1.0 a model gets darker, should its texture be painted lighter than the stage
uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, noon bounce, lamps, evening bounce at chest height
uniform sampler2D probe_side : filter_linear, repeat_disable;    // lamps left, right, sky left, right
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
varying vec3 v_pos;
varying vec2 v_sunk;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec4 t = texture(color_tex, UV) * color * COLOR;
	vec3 alb = lin(t.rgb) * tone;
	if (t.a < cut) {
		discard;
	}
#ifdef BELOW
	if (v_pos.y < level - 0.03) {
		discard;
	}
#else
	if (!IN_SHADOW_PASS && cut_away(v_pos, eye, bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 vn = normalize(NORMAL + (TANGENT * nm.x + BINORMAL * nm.y) * relief);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec2 at = (v_pos.xz + n.xz * 0.6 - floor_rect.xy) / floor_rect.zw;
	vec4 a = open_light(texture(probe_all, at));
	vec4 b = texture(probe_side, at);
	b = b * b * light_scale.zzxx;
	float side = clamp(dot(n, vec3(0.866, 0.0, 0.5)) * 0.75 + 0.5, 0.0, 1.0);
	float high = smoothstep(2.5, 6.5, v_pos.y);                                  // the probes stand at chest height; higher up there is more sky and less lamp
	vec4 lit = vec4(mix(a.r, 0.85, high) * (0.62 + 0.45 * n.y), a.g, mix(b.x, b.y, side) * mix(0.9, 0.25, high), a.a);
	vec3 e = alb * around(lit, n) + lin(texture(glow_map, UV).rgb) * lin(glow.rgb) * max(lamp_k, 0.4);
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * smoothstep(-0.02, 0.9, dot(n, -sun_dir)) * 0.7;
#else
	v_sunk = sunk(e, alb, v_pos, n, to_eye);
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	EMISSION = mix(e, air_color(v_pos, eye), k);
	NORMAL = vn;
#endif
	ROUGHNESS = 1.0;
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += sunlit(ALBEDO * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * sun_light * v_sunk.y);
	}
#endif
}
