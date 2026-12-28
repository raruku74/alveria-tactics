shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 凍湖: a plane of lake ice. No depth texture: how deep the black water lies below is computed from the distance to the shore, how thick
// the ice is from the way cracks, veins and bubbles shift against each other when the eye moves (four layers at fixed depths).
// lake_tex (tools/bake.py): metres to the shore, open sky, lamps, bounced sun. mirror_tex: the village upside down, see stage/mirror.gd.
#include "air.gdshaderinc"
uniform sampler2D ice_tex : filter_linear_mipmap_anisotropic, repeat_enable;             // long cracks, veins, bubbles, white ice; 6 m
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lake_tex : filter_linear, repeat_disable;
uniform sampler2D mirror_tex : filter_linear, repeat_disable;
uniform vec4 lake_rect = vec4(-46.0, -60.0, 124.0, 108.0);
uniform float mirror_on = 1.0;
uniform float mirror_k = 0.45;               // how clearly the ice throws back the village
uniform vec3 ice_shallow = vec3(0.20, 0.46, 0.52);       // colour over the shelf near the shore, over deep water, of frozen air
uniform vec3 ice_deep = vec3(0.010, 0.060, 0.105);
uniform vec3 ice_white = vec3(0.62, 0.78, 0.86);
uniform float dusted = 0.5;                  // share of the ice under blown snow
uniform vec3 aurora = vec3(0.0);
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec4 mirrored(vec2 at) {
	at.y = 1.0 - at.y;                                                          // the mirror camera hangs upside down below the surface
	return textureLod(mirror_tex, clamp(at, vec2(0.002), vec2(0.998)), 0.0) * mirror_on;
}

void fragment() {
	vec2 p = v_pos.xz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	float far_ = distance(v_pos, eye);
	vec2 luv = (p - lake_rect.xy) / lake_rect.zw;
	vec2 rim_ = min(luv, 1.0 - luv) * lake_rect.zw;
	float known = clamp(min(rim_.x, rim_.y) * 0.25, 0.0, 1.0);
	vec4 m = texture(lake_tex, luv);
	float shore = mix(16.0, -(m.r - 0.75) * 24.0, known);                         // metres from the land
	vec4 lit = vec4(mix(0.95, m.g * m.g * light_scale.x, known), mix(0.03, m.a * m.a * light_scale.y, known), m.b * m.b * light_scale.z * known, 0.0);
	lit.a = lit.g;
	float n1 = texture(noise_tex, p * 0.061).r;
	float n2 = texture(noise_tex, p * 0.290 + 0.3).r;
	float n3 = texture(noise_tex, p * 0.017 + 0.6).r;
	float near_ = smoothstep(70.0, 25.0, far_);
	// the eye looks into the ice at a slant; a crack that stands upright in it is seen as a leaning sheet
	vec2 lean = -to_eye.xz / max(to_eye.y, 0.18) * 0.62;
	vec2 q = p / 6.0;
	vec4 a0 = texture(ice_tex, q);
	vec4 a1 = texture(ice_tex, q + lean * 0.050 / 6.0);
	vec4 a2 = texture(ice_tex, q + lean * 0.110 / 6.0);
	vec4 a3 = texture(ice_tex, q + lean * 0.190 / 6.0);
	vec4 big = texture(ice_tex, q * 0.22 + 0.37);                                  // the great cracks that run from shore to shore
	float keep_ = smoothstep(0.34, 0.60, texture(noise_tex, p * 0.083 + 0.15).r);                 // not every crack shows everywhere
	a0.r *= keep_;
	a1.r *= keep_;
	a2.r *= keep_;
	a3.r *= keep_;
	float crack = max(a0.r, max(a1.r * 0.62, max(a2.r * 0.40, a3.r * 0.24)));
	float vein = max(a0.g * 0.8, max(a1.g * 0.55, a2.g * 0.35));
	float air_ = a2.b * 0.80 + texture(ice_tex, q * 1.7 + lean * 0.30 / 6.0 + 0.21).b * 0.40;
	float deep = smoothstep(0.2, 7.5, shore + (n1 - 0.5) * 4.0);
	vec3 body = mix(ice_shallow, ice_deep, deep);
	body = mix(body, body * vec3(0.55, 0.80, 0.95) + vec3(0.0, 0.012, 0.022), smoothstep(0.35, 0.65, n3));
	float white = smoothstep(0.42, 0.95, a0.a * (1.15 - 0.55 * deep) + (n2 - 0.5) * 0.5);
	body = mix(body, ice_white * 0.62, white * 0.55);
	vec3 frost = ice_white * (0.85 + 0.3 * n2);
	float lines = clamp(max(crack, big.r * 0.85) * 0.95 + vein * 0.55 + air_ * mix(0.30, 0.62, near_) + big.g * 0.35, 0.0, 1.0);
	body = mix(body, frost, lines * mix(0.55, 0.85, near_));
	// blown snow: thin tongues with a clear edge, denser towards the shore
	vec2 w = vec2(dot(p, vec2(0.80, 0.55)), dot(p, vec2(-0.55, 0.80)));
	float tongue = texture(noise_tex, w * vec2(0.026, 0.115)).r * 0.62 + texture(noise_tex, w * vec2(0.09, 0.33) + 0.4).r * 0.38;
	float want = 0.665 - 0.17 * dusted - 0.10 * smoothstep(3.0, 0.0, shore) - 0.07 * fresh - 0.12 * smoothstep(40.0, 130.0, far_);
	float rough_ = 0.012 + 0.05 * smoothstep(30.0, 120.0, far_);
	float snowed = smoothstep(want - rough_, want + 0.033 + rough_, tongue + (texture(snow_tex, p * 0.25).a - 0.5) * 0.10);
	snowed = mix(snowed, 0.93, smoothstep(32.0, 78.0, far_));                    // far away the tongues run together, else they turn into stripes
	float dust = smoothstep(want - 0.13, want + 0.02, tongue) * 0.30;
	vec4 sn = texture(snow_tex, w * 0.25);
	vec3 white_ = vec3(0.80, 0.84, 0.92) * (0.90 + 0.18 * sn.b);
	vec2 sw = (texture(noise_tex, p * 0.13).ba - 0.5) * 0.10 + (a0.a - 0.5) * vec2(0.02, 0.03) + (sn.rg - 0.5) * 0.9 * snowed;
	vec3 wn = normalize(vec3(sw.x, 1.0, sw.y));
	vec3 alb = mix(body, white_, max(snowed, dust));
	vec3 e = alb * around(lit, vec3(0.0, 1.0, 0.0)) * mix(0.80, 1.0, snowed);
	e += (ice_shallow * 0.7 + ice_white * lines * 0.3) * fire(lit.b) * 0.35 * (1.0 - snowed);         // lamps shine into the ice
	// what the surface shows: sky, a hint of the northern lights, the blurred village
	float graze = pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 3.0);
	float f = (0.10 + 1.55 * graze) * (1.0 - 0.75 * white) * (1.0 - 0.5 * lines);
	vec3 r = reflect(-to_eye, wn);
	r.y = abs(r.y);
	vec3 surf = sky_in(r) + aurora * smoothstep(0.35, 0.75, texture(noise_tex, vec2(p.x * 0.013 + p.y * 0.006 + TIME * 0.0016, p.y * 0.0035)).r) * smoothstep(0.05, 0.45, r.y);
	vec2 sh = (vec2(texture(noise_tex, p * 0.9).b, texture(noise_tex, p * 0.9).a) - 0.5) * vec2(0.010, 0.016) + sw * vec2(0.05, 0.09);
	vec4 mir = mirrored(SCREEN_UV + sh) * 0.26 + mirrored(SCREEN_UV + sh * 1.4 + vec2(0.0016, 0.0050)) * 0.20 + mirrored(SCREEN_UV + sh * 0.7 + vec2(-0.0018, 0.0110)) * 0.18 + mirrored(SCREEN_UV + sh * 1.2 + vec2(0.0010, 0.0185)) * 0.13 + mirrored(SCREEN_UV - sh + vec2(0.0, -0.0050)) * 0.23;
	float a_ = clamp(mir.a, 0.0, 1.0) * near_;
	surf = mix(surf, mir.rgb / max(mir.a, 0.05) * 1.05, a_);
	f = clamp(mix(f, f * 1.25 + 0.10, a_) * (0.30 + mirror_k * 1.4), 0.0, 0.85) * (1.0 - max(snowed, dust * 1.6));
	e = mix(e, surf, f);
	alb *= 1.0 - f;
	if (sparkle > 0.01 && far_ < 50.0) {
		e += sparkle_color * crystals(p, 0.27) * sparkle * 0.7 * smoothstep(50.0, 22.0, far_);
	}
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
	ROUGHNESS = mix(0.05, 1.0, max(snowed, max(white, lines) * 0.6));
	SPECULAR = 1.0 - snowed;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float shine = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(420.0, 40.0, ROUGHNESS)) * mix(9.0, 0.0, smoothstep(0.1, 0.8, ROUGHNESS));
		SPECULAR_LIGHT += sunlit((ALBEDO * max(nl, 0.0) + vec3(min(shine, 6.0))) * ATTENUATION * sun_light);
	}
}
