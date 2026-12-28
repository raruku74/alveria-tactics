// Everything solid. One material for the whole town: the kind of stuff rides in UV.x (64 per kind), so a chunk is one draw.
// COLOR = tint + mask, CUSTOM0 = baked light (sky, noon bounce, lamps, evening bounce).
// 0 sandstone 1 paving 2 timber 3 brass 4 painted wood 5 pale limestone 6 mud 7 lime plaster 8 carpet 9 gilt 10 lit glass 11 red rock
// 12 palm trunk 13 fired clay (mask = glaze) 14 straw, rope 15 sackcloth 16 window lattice (mask = light behind it)
#include "air.gdshaderinc"
#ifdef CUT
#include "cut.gdshaderinc"
#endif

uniform sampler2DArray skin_tex : filter_linear_mipmap_anisotropic, repeat_enable;       // colour (170 = the tint itself), height
uniform sampler2DArray relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;     // slopes, gloss, hollows
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;          // the painting on the ground of the board
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_disable;         // its slopes, wetness, grit
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform float lamp_k = 0.0;                  // how brightly the glass of the lamps glows
uniform vec3 dust_tint = vec3(0.72, 0.50, 0.26);      // the sand that settles on everything flat

const float REPEAT = 0.2109375;              // 108 / 512: two texels for each pixel of a figure

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;
varying vec2 v_sunk;
varying float v_shine;                       // from fragment() to light()

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0;
#ifndef BELOW
	VERTEX += dance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
#endif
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
	int kind = v_kind;
	vec4 s = texture(skin_tex, vec3(UV * REPEAT, float(kind)));
	vec3 tint = lin(COLOR.rgb);
	float mask = COLOR.a;
	vec3 grain = lin(s.rgb) * 2.482;                                         // 1 where the drawing shows the tint itself
	vec3 alb = tint * grain;
	bool tread = n.y > 0.6;
	float broad = texture(noise_tex, v_pos.xz * 0.043 + v_pos.y * 0.017).r;
	vec4 lit = open_light(v_light);
	float gloss = 0.0;
	vec2 slope = vec2(0.0);
	float hollow = 0.5;
#ifndef BELOW
	vec4 b = texture(relief_tex, vec3(UV * REPEAT, float(kind)));
	slope = (b.rg - 0.5) * 4.0;                                                 // points downhill
	hollow = b.a;
	gloss = b.b;
	// how u and v run along the surface
	vec3 dpx = dFdx(v_pos), dpy = dFdy(v_pos);
	vec3 r1 = cross(dpy, n), r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	det = abs(det) < 1e-9 ? 1e-9 : det;
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 gu = (r1 * ux.x + r2 * uy.x) / det;
	vec3 gv = (r1 * ux.y + r2 * uy.y) / det;
	float gl = max(length(gu), length(gv));
	float tame = gl > 1.6 ? 1.6 / gl : 1.0;
	gu *= tame;
	gv *= tame;
#endif
	if (kind == 0 || kind == 5 || kind == 6 || kind == 7 || kind == 1) {        // what the years do to a wall
		alb *= mix(vec3(1.08, 1.0, 0.90), vec3(0.94, 0.98, 1.03), smoothstep(0.36, 0.64, broad));
		if (!tread) {
			float run = texture(noise_tex, vec2((v_pos.x + v_pos.z) * 0.41, v_pos.y * 0.045)).r;
			alb *= 1.0 - 0.20 * smoothstep(0.52, 0.72, run);
		}
	}
	if (tread && kind != 8 && kind != 10) {                                    // the painting on the paving, and dust on anything that lies flat
		vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
		bool on = fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0;
		if (kind == 1 && on || kind == 5 && on && v_pos.y < 2.1) {
			vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
			float in_ = clamp(min(e_.x, e_.y) * 2.0, 0.0, 1.0);
#ifndef BELOW
			vec4 g = texture(ground_tex, fuv);
			slope += (g.rg - 0.5) * 1.6 * in_;
			vec4 paint = texture(paint_tex, fuv);
#else
			vec4 paint = textureLod(paint_tex, fuv, 2.0);
#endif
			alb = mix(alb, lin(paint.rgb) * mix(vec3(1.0), grain, 0.40), paint.a * in_);
			if (kind == 1) {
				lit = mix(lit, open_light(texture(floorlight_tex, fuv)), in_);
			}
		} else if (kind != 3 && kind != 9 && kind != 11 || kind == 11 && v_pos.y > -0.1) {
			float dust = smoothstep(0.50, 0.72, broad * 0.45 + texture(noise_tex, v_pos.xz * 0.39).r * 0.55 + (0.5 - hollow) * 0.30) * smoothstep(0.6, 0.9, n.y);
			alb = mix(alb, dust_tint * (0.75 + 0.5 * s.a), dust * 0.60);
		}
	}
	float wet = in_pool(v_pos - vec3(0.0, 0.10, 0.0)) && !in_pool(v_pos) ? smoothstep(0.10, 0.02, v_pos.y - level) : 0.0;
	alb = mix(alb, alb * alb * 0.7 + alb * 0.35, wet);
	gloss = max(gloss, wet * 0.6);
	vec3 wn = n;
#ifndef BELOW
	wn = normalize(n + (gu * slope.x + gv * slope.y) * 0.80);
	if (any(isnan(wn)) || any(isinf(wn))) {                                      // crumbs smaller than a pixel have no slopes to speak of
		wn = n;
	}
	float open_ = mix(1.0, smoothstep(0.05, 0.62, hollow), 0.55);
	// lamps: which way the baked light grows tells where they hang
	vec3 way = (r1 * dFdx(lit.b) + r2 * dFdy(lit.b)) / det;
	way /= length(way) + 0.05 + 0.15 * lit.b;
	way = any(isnan(way)) ? vec3(0.0) : way;
	lit.r *= max(1.0 + 0.95 * dot(wn - n, vec3(-0.35, 0.80, 0.30)), 0.0) * open_;
	lit.ga *= open_;
	lit.b *= max(1.0 + 1.1 * dot(wn - n, normalize(way + n * 0.6 + vec3(0.0, 0.251, 0.0007))), 0.0) * open_;
#endif
	vec3 amb = around(lit, n);
	vec3 add = vec3(0.0);
	if (kind == 10) {                                                            // glass with a flame behind it
		float beat = 0.95 + 0.05 * sin(TIME * 2.3 + v_pos.x * 5.0 + v_pos.z * 3.0);
		add = tint * grain * mask * lamp_k * beat;
		alb = mix(tint, vec3(0.62, 0.52, 0.36), 0.5) * grain * mix(0.8, 0.3, clamp(lamp_k * 0.2, 0.0, 1.0));
	} else if (kind == 16) {                                                    // light behind the lattice falls out through its stars
		float hole = smoothstep(0.42, 0.20, s.r);
		add = vec3(1.0, 0.50, 0.17) * hole * mask * lamp_k * 0.62;
		alb *= mix(1.0, 0.35, hole);
	}
#ifndef BELOW
	bool metal = kind == 3 || kind == 9;
	gloss *= kind == 13 ? mask : 1.0;
	if (gloss > 0.02) {                                                          // brass, gilt, glaze: sky and lamps glide over them
		vec3 r = reflect(-to_eye, wn);
		float graze = pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 4.0);
		vec3 around_ = sky_in(r) * clamp(lit.r * 1.15, 0.0, 1.0) * (r.y > -0.1 ? 1.0 : 0.35) + fire(lit.b) * 0.6 + bounce_light * lit.g;
		float f = metal ? 0.55 * gloss : gloss * (0.05 + 0.55 * graze);
		vec3 m = metal ? alb * 1.7 : vec3(1.0);
		add += around_ * m * f;
		alb *= 1.0 - f * 0.55;
	}
	ROUGHNESS = 1.0;
	v_shine = gloss * (metal ? 1.0 : 0.45);
#endif
	vec3 e = clamp(alb * amb + add, vec3(0.0), vec3(12.0));
#ifdef BELOW
	e += alb * sun_light * smoothstep(-0.02, 0.9, dot(wn, -sun_dir)) * smoothstep(0.30, 0.75, lit.r) * 0.85;
	v_sunk = vec2(0.0, 1.0);
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	v_sunk = sunk(e, alb, v_pos, n, to_eye);
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		vec3 sun = ATTENUATION * sun_light * v_sunk.y;
		vec3 c = ALBEDO * max(nl, 0.0) * sun * (1.0 + 3.2 * v_sunk.x);
		if (v_shine > 0.02 && nl > 0.0) {
			c += min(pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 60.0) * v_shine * 1.6, 2.0) * sun;
		}
		SPECULAR_LIGHT += sunlit(c);
	}
#endif
}
