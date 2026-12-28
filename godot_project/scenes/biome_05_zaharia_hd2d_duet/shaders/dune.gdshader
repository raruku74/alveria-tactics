shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 砂丘: sand without end. Works on any height-field mesh: colour from COLOR.rgb, baked light from CUSTOM0, everything else from the
// place in the world. Wind ripples, grains, streamers of blown sand, sparks at noon and star sand at night, wet sand at the pool,
// and far away the lying water of a mirage.
#include "air.gdshaderinc"
uniform sampler2D sand_tex : filter_linear_mipmap_anisotropic, repeat_enable;            // slope x, slope z of the ripples, grains, height; 4 m
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;          // the painting on the ground of the board
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform vec2 wind_dir = vec2(0.866, 0.5);
uniform float ripple = 1.0;                  // height of the ripples
uniform float streamers = 0.5;               // sand that blows over the ground
uniform float sparkle = 0.0;                 // single grains that throw back the light
uniform vec3 sparkle_color = vec3(1.0);
uniform float night = 0.0;                    // 1 = moonlight: like the eye in the dark, the sand gives up its yellow
uniform float mirage = 0.0;                  // the lake that is not there
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying vec3 v_sunk;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

float stars(vec2 p, float cell) {                                            // grains that flash one after the other, two pixels wide at most
	vec2 i = floor(p / cell);
	vec3 r = fract(sin(vec3(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9)))) * 43758.5453);
	vec2 d = p - (i + 0.2 + 0.6 * r.xy) * cell;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	return smoothstep(px * 1.0, px * 0.2, length(d)) * pow(max(sin(TIME * (0.5 + 1.3 * r.z) + r.x * 40.0), 0.0), 12.0) * step(r.y, 0.22);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 p = v_pos.xz;
	float far_ = distance(v_pos, eye);
	bool bed = in_pool(v_pos);
	vec2 bent = p;
	if (bed) {
		bent += swell(p) * min(level - v_pos.y, 0.8) * 0.16;                       // the moving surface bends what lies on the bed
	}
	vec2 w = vec2(dot(bent, wind_dir), dot(bent, vec2(-wind_dir.y, wind_dir.x)));
	vec4 s = texture(sand_tex, w * 0.25);
	vec4 s2 = texture(sand_tex, w.yx * vec2(0.031, -0.047) + 0.31);
	vec2 rs = (s.rg - 0.5) * 2.0;
	float calm = mix(1.0, 0.35, smoothstep(0.35, 0.65, s2.a)) * ripple * smoothstep(0.62, 0.86, n.y) * (bed ? 0.55 : 1.0);
	vec3 alb = lin(COLOR.rgb);
	alb *= 0.80 + 0.40 * s.b;                                                    // grains
	alb *= mix(vec3(0.90, 0.86, 0.80), vec3(1.05, 1.03, 1.0), smoothstep(0.1, 0.8, mix(0.6, s.a, calm)));
	vec4 lit = open_light(v_light);
	vec2 fuv = (p - floor_rect.xy) / floor_rect.zw;
	float wet = 0.0;
	vec2 slope = rs * 0.55 * calm;
	if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0) {
		vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
		float in_ = clamp(min(e_.x, e_.y) * 0.8, 0.0, 1.0);
		vec2 fb = fuv + (bent - p) / floor_rect.zw;
		vec4 g = texture(ground_tex, fb);
		vec4 paint = texture(paint_tex, fb);
		slope = slope * (1.0 - 0.75 * paint.a) + (g.rg - 0.5) * 2.0 * in_;
		alb = mix(alb, lin(paint.rgb) * (0.86 + 0.28 * s.b), paint.a * in_);
		wet = g.b * in_;
		lit = mix(lit, open_light(texture(floorlight_tex, fuv)), in_);
	}
	alb = mix(alb, alb * alb * 0.8 + alb * 0.30, wet * 0.8);
	vec3 wdir = vec3(wind_dir.x, 0.0, wind_dir.y), wsid = vec3(-wind_dir.y, 0.0, wind_dir.x);
	vec3 wn = normalize(n + (wdir * slope.x + wsid * slope.y) * smoothstep(90.0, 20.0, far_));
	// streamers of blown sand, close to the ground, always with the wind
	float st = texture(noise_tex, vec2(w.x * 0.030 - TIME * 0.050, w.y * 0.34)).r * 0.6 + texture(noise_tex, vec2(w.x * 0.085 - TIME * 0.110, w.y * 0.60 + 0.3)).r * 0.4;
	float field = smoothstep(0.42, 0.62, texture(noise_tex, w * vec2(0.011, 0.019) - vec2(TIME * 0.012, 0.0)).r);
	float blow = bed ? 0.0 : smoothstep(0.53, 0.70, st) * field * streamers * (1.0 - wet) * smoothstep(4.0, 9.0, far_);
	vec3 amb = around(lit, n) * (1.0 + 0.7 * dot(wn - n, vec3(-0.3, 0.9, 0.3)));
	vec3 add = vec3(0.0);
	if (sparkle > 0.01 && !bed && far_ < 60.0) {
		add += sparkle_color * (stars(p, 0.23) + 0.7 * stars(p + 7.7, 0.37)) * sparkle * smoothstep(60.0, 25.0, far_) * (1.0 - wet) * clamp(lit.r * 1.3, 0.0, 1.0);
	}
	if (wet > 0.05 && !bed) {                                                     // a film of water throws back the sky
		float graze = pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 3.0);
		float f = wet * (0.06 + 0.5 * graze);
		add += sky_in(reflect(-to_eye, wn)) * f * lit.r;
		alb *= 1.0 - f;
	}
	alb = mix(alb, alb * 1.25 + 0.05, blow);
	alb = mix(alb, vec3(dot(alb, vec3(0.30, 0.55, 0.15))) * vec3(1.02, 0.98, 0.94), night * 0.58 * (1.0 - smoothstep(0.05, 0.45, lit.b)));        // but not where a lamp shines
	vec3 e = alb * amb + add;
	v_sunk.xy = sunk(e, alb, v_pos, n, to_eye);
	v_sunk.z = blow;
	float k = veil(v_pos, eye);
	vec3 air = air_color(v_pos, eye);
	if (mirage > 0.0 && far_ > 45.0) {                                            // flat ground seen at a low angle begins to shine like a lake
		float low_ = smoothstep(0.46, 0.20, to_eye.y) * smoothstep(0.90, 0.985, n.y) * smoothstep(45.0, 85.0, far_);
		float band = smoothstep(0.40, 0.56, texture(noise_tex, vec2(p.x * 0.004 + p.y * 0.002, p.y * 0.017 - p.x * 0.010) + vec2(sin(TIME * 0.31) * 0.004, TIME * 0.0009)).r);
		float shim = 0.85 + 0.15 * sin(TIME * 2.1 + p.y * 0.9 + p.x * 0.35);
		float m = low_ * band * mirage;
		alb *= 1.0 - m;
		e = mix(e, mix(sky_low, sky_high, 0.38) * 1.05 * shim, m);
	}
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air, k);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		SPECULAR_LIGHT += sunlit(ALBEDO * max(nl * 0.97 + 0.03, 0.0) * ATTENUATION * sun_light * v_sunk.y * (1.0 + 3.2 * v_sunk.x));
	}
}
