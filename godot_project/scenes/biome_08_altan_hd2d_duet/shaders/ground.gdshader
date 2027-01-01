shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 大草原: turf, gravel, rock and the bed of a river, on any height-field mesh. Gusts run over the grass, shadows of clouds over the far plain, and fire leaves it black. COLOR.rgb = its colour, COLOR.a = 1 where it is bare.
// paint_tex: the painting on the ground of the board (ways, pebbles, ruts), ground_tex its relief, floorlight_tex its light.
#include "air.gdshaderinc"
uniform sampler2D turf_tex : filter_linear_mipmap, repeat_enable;           // brightness, hue, slope x, slope z of grass; 19 m
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-8.0, -7.0, 40.0, 34.0);
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying float v_wet;
varying float v_shade;                       // shadow of the clouds
varying float v_gust;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	v_shade = cloud_shade(v_pos.xz);
	v_gust = gust_at(v_pos.xz) * smoothstep(6.0, 26.0, distance(v_pos.xz, vec2(12.0, 9.0))) * smoothstep(170.0, 50.0, distance(v_pos, eye)) * wind;
	vec3 to_eye = normalize(eye - v_pos);
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 p = v_pos.xz;
	float far_ = distance(v_pos, eye);
	vec4 lit = open_light(clamp(v_light, 0.0, 1.0));
	vec3 base = lin(COLOR.rgb);
	float field = COLOR.a;
	vec4 t = texture(turf_tex, p / 18.963);
	float fine = smoothstep(90.0, 30.0, far_);
	float broad = texture(noise_tex, p * 0.031).r;
	float lum = mix(0.80, t.r * 1.5, mix(0.35, 1.0, fine));
	vec3 grass = base * mix(vec3(1.16, 1.03, 0.95), vec3(0.86, 0.98, 1.20), t.g) * lum * lum * 1.62 * (0.80 + 0.40 * broad);
	grass *= mix(vec3(1.0), vec3(1.34, 1.32, 1.22), v_gust * (1.0 - field));                          // the wind lays the grass over, its pale side shows
	float drill = texture(noise_tex, p * vec2(0.19, 0.047)).r;
	vec3 bare = base * (0.80 + 0.40 * drill) * mix(1.0, 0.72 + 0.4 * t.r * 1.5, 0.45);
	vec3 alb = mix(grass, bare, field);
	vec2 slope = (t.ba - 0.5) * 1.1 * fine * (1.0 - 0.6 * field);
	float steep = 1.0 - smoothstep(0.62, 0.82, n.y + (t.r - 0.5) * 0.25);                          // bare rock where it falls away
	if (steep > 0.01) {
		vec3 earth = mix(vec3(0.170, 0.118, 0.072), vec3(0.330, 0.245, 0.160), smoothstep(0.38, 0.62, textureLod(noise_tex, vec2(p.x + p.y, v_pos.y * 2.2) * 0.31, clamp(log2(far_ * 0.05), 0.0, 6.0)).r));
		alb = mix(alb, earth * (0.6 + 0.6 * t.r * 1.5), steep);
	}
	float hard = 0.0;
	vec4 burn = vec4(0.0);
	vec2 fuv = (p - floor_rect.xy) / floor_rect.zw;
	vec2 lamp_way = vec2(0.0);
	if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0) {
		vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
		float in_ = clamp(min(e_.x, e_.y) * 0.7, 0.0, 1.0);
		vec4 g = texture(ground_tex, fuv);
		vec4 paint = texture(paint_tex, fuv);
		float a = smoothstep(0.0, 1.0, paint.a) * in_ * smoothstep(0.50, 0.78, n.y);        // on a steep bank the painting would run in streaks
		alb = mix(alb, lin(paint.rgb), a);
		slope = mix(slope, (g.rg - 0.5) * 2.4, max(a, 0.25) * in_);
		hard = g.b * in_;
		vec4 here = texture(floorlight_tex, fuv);
		float flat_ = smoothstep(0.80, 0.94, n.y) * in_;
		lit = mix(lit, open_light(here), flat_);
		vec2 px = vec2(0.30) / floor_rect.zw;
		if (here.b > 0.02) {                                                                    // only where a lamp shines
			lamp_way = vec2(textureLod(floorlight_tex, fuv + vec2(px.x, 0.0), 0.0).b - here.b, textureLod(floorlight_tex, fuv + vec2(0.0, px.y), 0.0).b - here.b) * flat_;
		}
	}
	burn = burn_at(p);
	if (burn.r + burn.g + burn.b > 0.001) {                                                          // 焼け跡: black stubble and pale ash; trodden grass: flat, straw-coloured
		float ash = smoothstep(0.50, 0.70, texture(noise_tex, p * 0.83).r);
		vec3 coal = mix(vec3(0.020, 0.018, 0.017), vec3(0.105, 0.098, 0.090), ash * 0.8) * (0.5 + t.r);
		alb = mix(alb, alb * vec3(0.96, 0.84, 0.66), burn.b * 0.5);
		alb = mix(alb, coal, clamp(burn.r * 0.94 + burn.g * 0.6, 0.0, 1.0));
	}
	float by = v_pos.y < level + 1.6 ? shore_at(p) : 8.0;                                             // water is asked for only where it can be
	float d = by < 1.5 ? drowned(v_pos) : 0.0;                                                        // hollows deeper than the river, but far from it, are dry
	float damp = smoothstep(0.34, 0.02, v_pos.y - level + (broad - 0.5) * 0.20) * (1.0 - smoothstep(0.3, 1.5, by));
	alb *= mix(1.0, d > 0.0 ? 0.90 : 0.68, damp);
	alb = sunk(alb, v_pos, d);
	vec3 wn = normalize(n + vec3(slope.x, 0.0, slope.y) * 0.62 * smoothstep(110.0, 24.0, far_) * exp(-d * 1.5));
	lit.b *= max(1.0 + 0.9 * dot(wn.xz - n.xz, lamp_way * 9.0 / (0.12 + length(lamp_way) * 6.0)), 0.25);
	lit.r = max(lit.r, 0.34);
	vec3 amb = around(lit, n) * (1.0 + 0.90 * dot(wn - n, vec3(-0.35, 0.85, 0.30)));
	vec3 add = water_body * (sky_light * 0.9 + sun_light * 0.16) * lit.r * (1.0 - exp(-d * 1.3)) * 0.55;       // the water itself glows a little
	float sheen = max(hard * 0.30, damp * 0.22 * smoothstep(0.55, 0.85, n.y) * step(d, 0.001)) * pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 4.0);
	add += sky_in(reflect(-to_eye, wn)) * sheen * lit.r;
	add += embers(v_pos, burn) * (1.0 - smoothstep(20.0, 60.0, far_));
	v_wet = damp * step(d, 0.001);
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a) * used_to(lit.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(clamp(alb * amb + add, vec3(0.0), vec3(12.0)), air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		vec3 c = ALBEDO * max(nl * 0.94 + 0.06, 0.0);
		c += min(pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 50.0) * v_wet * 0.05, 0.2) * step(0.0, nl);
		SPECULAR_LIGHT += sunlit(c * ATTENUATION * v_shade * sun_light);
	}
}
