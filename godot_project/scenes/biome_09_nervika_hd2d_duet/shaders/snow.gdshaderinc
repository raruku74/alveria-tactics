// 雪: works on any mesh. COLOR.rgb = tint, CUSTOM0 = baked light, everything else comes from the place in the world.
// GROUND: the land itself, with wind ridges, trodden ways and tracks. Without it: cushions on boughs and posts, mounds.
#include "air.gdshaderinc"
#ifndef GROUND
#include "crown.gdshaderinc"
#endif
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_enable;            // slope x, slope z of the wind ridges, grains, height; 4 m
#ifdef GROUND
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;          // the painting on the ground of the board
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform vec2 wind_dir = vec2(0.866, 0.5);
uniform float ridges = 1.0;                  // height of the wind ridges
uniform float streamers = 0.4;               // snow that blows over the ground
#endif
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 p = v_pos.xz;
	float far_ = distance(v_pos, eye);
	vec4 lit = open_light(v_light);
	vec3 alb = lin(COLOR.rgb);
#ifdef GROUND
	vec2 w = vec2(dot(p, wind_dir), dot(p, vec2(-wind_dir.y, wind_dir.x)));
	vec4 s = texture(snow_tex, w * 0.25);
	vec4 s2 = texture(snow_tex, w.yx * vec2(0.043, -0.061) + 0.31);
	float calm = mix(0.35, 1.0, smoothstep(0.35, 0.65, s2.a)) * ridges * smoothstep(0.60, 0.88, n.y);
	vec2 rs = (s.rg - 0.5) * 2.0;
	vec2 slope = rs * 0.62 * calm + (s2.rg - 0.5) * 0.55;
	float grain = s.b;
	float hollow = mix(0.6, s.a, calm);
	float hard = 0.0;
	vec2 fuv = (p - floor_rect.xy) / floor_rect.zw;
	vec2 lamp_way = vec2(0.0);
	if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0) {
		vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
		float in_ = clamp(min(e_.x, e_.y) * 0.8, 0.0, 1.0);
		vec4 g = texture(ground_tex, fuv);
		vec4 paint = texture(paint_tex, fuv);
		float drift = 1.0 - 0.55 * fresh * smoothstep(0.35, 0.65, texture(noise_tex, p * 0.31).r);      // the night covers the tracks again
		hard = g.b * in_ * drift;
		slope = slope * (1.0 - 0.80 * hard) + (g.rg - 0.5) * 2.0 * in_ * drift;
		alb = mix(alb, lin(paint.rgb) * (0.88 + 0.24 * grain), paint.a * in_ * drift);
		vec4 here = texture(floorlight_tex, fuv);
		float steep = smoothstep(0.80, 0.94, n.y);
		lit = mix(lit, open_light(here), in_ * steep);
		vec2 px = vec2(0.30) / floor_rect.zw;
		lamp_way = vec2(texture(floorlight_tex, fuv + vec2(px.x, 0.0)).b - here.b, texture(floorlight_tex, fuv + vec2(0.0, px.y)).b - here.b) * in_ * steep;
	}
	vec3 wdir = vec3(wind_dir.x, 0.0, wind_dir.y), wsid = vec3(-wind_dir.y, 0.0, wind_dir.x);
	vec3 wn = normalize(n + (wdir * slope.x + wsid * slope.y) * smoothstep(110.0, 24.0, far_));
	// snow that the wind drives over the ground in long veils
	float st = texture(noise_tex, vec2(w.x * 0.030 - TIME * 0.045, w.y * 0.34)).r * 0.6 + texture(noise_tex, vec2(w.x * 0.085 - TIME * 0.095, w.y * 0.60 + 0.3)).r * 0.4;
	float blow = smoothstep(0.52, 0.70, st) * smoothstep(0.42, 0.62, texture(noise_tex, w * vec2(0.011, 0.019) - vec2(TIME * 0.010, 0.0)).r) * streamers * smoothstep(4.0, 9.0, far_);
	lit.b *= max(1.0 + 0.9 * dot(wn.xz - n.xz, lamp_way * 9.0 / (0.12 + length(lamp_way) * 6.0)), 0.25);
#else
	if (!IN_SHADOW_PASS && thinned(v_pos, eye, to_eye, bayer4(FRAGCOORD.xy))) {
		discard;
	}
	vec4 s = texture(snow_tex, p * 0.47 + v_pos.y * vec2(0.31, 0.23));
	vec2 slope = (s.rg - 0.5) * 0.9;
	float grain = s.b;
	float hollow = s.a;
	float hard = 0.0;
	float blow = 0.0;
	vec3 wn = normalize(n + vec3(slope.x, 0.0, slope.y) * smoothstep(70.0, 20.0, far_));
#endif
	alb *= 0.90 + 0.18 * grain;
	alb *= mix(vec3(0.86, 0.92, 1.0), vec3(1.02, 1.01, 1.0), smoothstep(0.15, 0.75, hollow));
	alb = min(alb * (1.0 + 0.10 * blow), vec3(0.93));
	vec3 amb = around(lit, n) * (1.0 + 0.95 * dot(wn - n, vec3(-0.35, 0.85, 0.30)));
	amb += snow_deep * (lit.r * dot(sky_light, vec3(0.33)) * 0.16 + fire(lit.b) * vec3(0.10, 0.05, 0.02));             // light that has wandered through the snow
	vec3 add = vec3(0.0);
	if (sparkle > 0.01 && far_ < 60.0) {
		add += sparkle_color * (crystals(p + v_pos.y * 0.31, 0.21) + 0.7 * crystals(p + 7.7, 0.34)) * sparkle * smoothstep(60.0, 25.0, far_) * (1.0 - 0.7 * hard) * clamp(lit.r * 1.3, 0.0, 1.0);
	}
	float sheen = hard * pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 4.0) * 0.35;      // runners and boots have polished the way
	add += sky_in(reflect(-to_eye, wn)) * sheen * lit.r;
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k) * used_to(lit.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(clamp(alb * amb + add, vec3(0.0), vec3(12.0)), air_color(v_pos, eye), k);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += sunlit(ALBEDO * on_snow(dot(NORMAL, LIGHT)) * ATTENUATION * sun_light);
	}
}
