// For models that replace a stand-in (a .glb below a tripo_slot_* node): their own colours, lit by the baked light of the
// place where they stand, wet and marked by the tide, and seen in the water like everything else.
#include "air.gdshaderinc"
#include "tide.gdshaderinc"

uniform float close_by = 0.0;     // whatever comes this close to the camera (metres) fades out
uniform sampler2D color_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 color = vec4(1.0);
uniform vec4 glow = vec4(0.0);
uniform float cut = 0.0;
uniform float relief = 0.0;
uniform float lamp_k = 0.0;
uniform float tone = 1.0;         // below 1.0 a model gets darker, should its texture be painted lighter than the stage
uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, sun bounce, lanterns, sea at chest height
uniform sampler2D probe_side : filter_linear, repeat_disable;    // lanterns left, right, sky left, right
uniform vec4 floor_rect = vec4(-1.0, -1.0, 30.0, 18.0);
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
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
	if (!IN_SHADOW_PASS && distance(v_pos, CAMERA_POSITION_WORLD) < close_by * (0.92 + 0.16 * bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 vn = normalize(NORMAL + (TANGENT * nm.x + BINORMAL * nm.y) * relief);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec2 at = (v_pos.xz + n.xz * 0.6 - floor_rect.xy) / floor_rect.zw;
	vec4 a = texture(probe_all, at);
	a = a * a * light_scale;
	vec4 b = texture(probe_side, at);
	b = b * b * light_scale.zzxx;
	float side = clamp(dot(n, vec3(0.866, 0.0, 0.5)) * 0.75 + 0.5, 0.0, 1.0);
	float high = smoothstep(0.5, 5.0, v_pos.y);                                  // the probes stand at chest height; higher up there is more sky and less lantern
	vec3 amb = sky_light * mix(a.r, 0.85, high) * (0.62 + 0.45 * n.y) + a.g * bounce_light + fire(mix(b.x, b.y, side) * mix(0.9, 0.25, high));
	float gloss = 0.0;
	float grit = texture(noise_tex, vec2(v_pos.x + v_pos.z, v_pos.y) * 1.3).r;
	tide_marks(alb, gloss, v_pos, step(-1.5, -v_pos.y) * step(7.0, v_pos.x) * step(v_pos.x, 20.0), grit, alb * 0.55);
	alb = mix(alb, alb * alb * 0.55 + alb * 0.44, soaked(v_pos, grit) * 0.8);
	amb += shade_floor * (0.55 + 0.45 * n.y);
	vec3 e = alb * amb + lin(texture(glow_map, UV).rgb) * lin(glow.rgb) * max(lamp_k, 0.4);
#ifdef BELOW
	e += alb * sun_light * smoothstep(-0.02, 0.9, dot(n, -sun_dir)) * 0.7;
	v_sunk = vec2(0.0, 1.0);
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	v_sunk = drown(e, alb, v_pos, n, to_eye);
	float k = veil(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = alb * (1.0 - k);
	EMISSION = mix(e, haze_color, k);
	NORMAL = vn;
#endif
	ROUGHNESS = 1.0;
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += smoothstep(-0.04, 1.0, dot(NORMAL, LIGHT)) * ATTENUATION * sun_light * drift(v_pos) * v_sunk.y;
	}
#endif
}
