// 瑠璃タイル: glazed mosaic. UV.x carries the sheet (64 per sheet), a sheet covers 2 m. COLOR = tint, CUSTOM0 = baked light.
// Sheets: 0 star medallion (one quarter, uv = distance from its middle), 1 field of stars, 2 friezes, 3 scales of domes, 4 lattice.
// tile_tex: colour, alpha = how golden; tile_relief: slope u, slope v, glaze, height.
#include "air.gdshaderinc"
#ifdef CUT
#include "cut.gdshaderinc"
#endif
uniform sampler2DArray tile_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tile_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform float glaze = 1.0;                   // strength of all reflections
uniform float gold_glow = 0.0;               // the gold of the joints keeps a little light at night
uniform float saturation = 1.12;             // how deep the lapis is
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;
varying vec3 v_shine;                        // glaze, gold, share of the sun left

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
#ifdef BELOW
	if (v_pos.y < level - 0.03) {
		discard;
	}
#endif
#ifdef CUT
	if (cut_away(v_pos, eye, bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec2 q = (UV - vec2(2.0, 0.0)) * 0.5;                                      // the tools put 2 m in front, see kit.py
	q = v_kind == 0 ? clamp(q, vec2(0.0006), vec2(0.9994)) : q;                 // the medallion is one quarter of a mirrored picture
	vec4 t = texture(tile_tex, vec3(q, float(v_kind)));
	vec3 alb = lin(t.rgb) * lin(COLOR.rgb);
	float l = dot(alb, vec3(0.30, 0.55, 0.15));
	alb = max(mix(vec3(l), alb, saturation), vec3(0.0));
	float gold = t.a;
	vec4 lit = open_light(v_light);
	vec3 wn = n;
	float gloss = 0.7, cav = 1.0;
	bool tread = n.y > 0.6;
#ifndef BELOW
	vec4 b = texture(tile_relief, vec3(q, float(v_kind)));
	vec2 slope = (b.rg - 0.5) * 4.0;
	gloss = b.b;
	cav = mix(0.62, 1.0, smoothstep(0.05, 0.45, b.a));
	vec3 dpx = dFdx(v_pos), dpy = dFdy(v_pos);
	vec3 r1 = cross(dpy, n), r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	det = abs(det) < 1e-9 ? 1e-9 : det;
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 gu = (r1 * ux.x + r2 * uy.x) / det;
	vec3 gv = (r1 * ux.y + r2 * uy.y) / det;
	float tame = 1.6 / max(max(length(gu), length(gv)), 1.6);
	wn = normalize(n + (gu * slope.x + gv * slope.y) * tame * 0.85);
	wn = any(isnan(wn)) || any(isinf(wn)) ? n : wn;
#endif
	if (tread) {                                                                // floors: dust the wind brought, light from the floor map
		vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
		if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0) {
			vec4 paint = texture(paint_tex, fuv);
			alb = mix(alb, lin(paint.rgb), paint.a);
			gloss *= 1.0 - paint.a;
			gold *= 1.0 - paint.a;
			lit = open_light(texture(floorlight_tex, fuv));
		}
	}
	vec3 amb = around(lit, n) * cav;
	vec3 r = reflect(-to_eye, wn);
	float graze = pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 4.0);
	float f = gloss * mix(0.055 + 0.36 * graze, 0.55, gold) * glaze;
	float open_ = mix(1.0, smoothstep(-0.05, 0.75, r.y), smoothstep(0.5, 0.9, wn.y));                 // a floor seen flat mirrors walls and not the sky
	vec3 mir = sky_in(r) * open_ * clamp(lit.r * 1.2, 0.0, 1.0) * (r.y > -0.1 ? 1.0 : 0.3) + bounce_light * lit.g * 0.8 + dusk_light * lit.a * 0.8 + fire(lit.b) * 0.55;
	vec3 add = mir * f * mix(vec3(1.0), vec3(1.55, 1.08, 0.45), gold);
	add += alb * gold * gold_glow * vec3(1.0, 0.72, 0.38);
	vec3 e = alb * (1.0 - f * 0.6) * amb + add;
#ifdef BELOW
	ALBEDO = vec3(0.0);
	EMISSION = e + alb * sun_light * smoothstep(-0.02, 0.9, dot(n, -sun_dir)) * smoothstep(0.30, 0.75, lit.r) * 0.85;
#else
	v_shine = vec3(gloss * glaze, gold, 1.0);
	vec2 s_ = sunk(e, alb, v_pos, n, to_eye);
	v_shine.z = s_.y;
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k) * (1.0 + 1.4 * s_.x);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
	ROUGHNESS = 1.0;
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		vec3 sun = ATTENUATION * sun_light * v_shine.z;
		vec3 c = ALBEDO * max(nl, 0.0) * sun;
		if (nl > 0.0) {
			float h = max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0);
			c += min(pow(h, 220.0) * 3.4 + pow(h, 34.0) * 0.09, 3.4) * v_shine.x * sun * mix(vec3(1.0), vec3(1.4, 1.0, 0.42), v_shine.y);
		}
		SPECULAR_LIGHT += sunlit(c);
	}
#endif
}
