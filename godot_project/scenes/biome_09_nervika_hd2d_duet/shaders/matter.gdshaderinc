// Everything solid. One material for the whole town: the kind of stuff rides in UV.x (64 per kind), so a chunk is one draw.
// COLOR = tint + mask, CUSTOM0 = baked light (sky, noon bounce, lamps, evening bounce).
// 0 granite 1 paving 2 timber 3 iron 4 painted wood 5 dressed granite 6 tarred logs 7 pale boards 8 blanket 9 gilt 10 lit glass, embers
// 11 boulder 12 birch bark 13 thatch 14 straw, rope 15 sackcloth, felt 16 leaded panes (mask = light behind them) 17 snow 18 slate 19 bark
// Whatever lies open to the sky carries a thin cover of snow, and more of it in the night (uniform fresh).
#include "air.gdshaderinc"
#ifdef CUT
#include "cut.gdshaderinc"
#endif

uniform sampler2DArray skin_tex : filter_linear_mipmap_anisotropic, repeat_enable;       // colour (170 = the tint itself), height
uniform sampler2DArray relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;     // slopes, gloss, hollows
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;          // the painting on the ground of the board
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_disable;         // its slopes, how hard it is trodden, height
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform float lamp_k = 0.0;                  // how brightly the glass of the lamps glows
uniform float cover = 0.42;                  // share of open tops that carry a little snow

const float REPEAT = 0.2109375;              // 108 / 512: two texels for each pixel of a figure

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;
varying float v_shine;                       // from fragment() to light()
varying float v_snow;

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
	float pane_ = windowed(v_pos, eye, bayer4(FRAGCOORD.xy));
	if (pane_ < 0.0) {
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
	if (kind == 0 || kind == 5 || kind == 1) {        // what the years do to a wall
		alb *= mix(vec3(1.05, 1.0, 0.95), vec3(0.93, 0.98, 1.05), smoothstep(0.36, 0.64, broad));
		if (!tread) {
			float run = texture(noise_tex, vec2((v_pos.x + v_pos.z) * 0.41, v_pos.y * 0.045)).r;
			alb *= 1.0 - 0.20 * smoothstep(0.52, 0.72, run);
		}
	}
	bool white = kind == 17;
	float snowed = 0.0;
	if (!white && kind != 10 && kind != 16) {                                  // snow that came to rest on it
		float open_sky = smoothstep(0.42, 0.78, lit.r) * (1.0 - smoothstep(0.35, 1.3, lit.b * fresh));
		float want = 1.0 - cover * (kind == 1 ? 0.0 : 1.0) - (kind == 1 ? 0.40 : 0.62) * fresh;
		snowed = smoothstep(want - 0.05, want + 0.13, texture(noise_tex, v_pos.xz * 0.61 + v_pos.y * 0.13).r * 0.62 + broad * 0.38 + (0.5 - hollow) * 0.22 + 0.10) * smoothstep(0.50, 0.88, n.y) * open_sky;
	}
	if (tread && (kind == 1 || kind == 5)) {                                    // the painting on the paving
		vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
		if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0 && v_pos.y < 2.1) {
			vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
			float in_ = clamp(min(e_.x, e_.y) * 2.0, 0.0, 1.0);
#ifndef BELOW
			vec4 g = texture(ground_tex, fuv);
			slope += (g.rg - 0.5) * 1.6 * in_;
			vec4 paint = texture(paint_tex, fuv);
#else
			vec4 paint = textureLod(paint_tex, fuv, 2.0);
#endif
			alb = mix(alb, lin(paint.rgb) * mix(vec3(1.0), grain, 0.25), paint.a * in_ * (kind == 1 ? 1.0 : 0.6));
			if (kind == 1) {
				lit = mix(lit, open_light(texture(floorlight_tex, fuv)), in_);
			}
		}
	}
	alb = mix(alb, vec3(0.80, 0.84, 0.92) * (0.92 + 0.16 * s.a), snowed);
	slope *= 1.0 - 0.7 * snowed;
	gloss *= 1.0 - snowed;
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
	} else if (kind == 16) {                                                    // light behind small panes of glass
		float hole = smoothstep(0.70, 0.35, s.a);
		add = vec3(1.0, 0.50, 0.17) * hole * mask * lamp_k * (0.50 + 0.40 * texture(noise_tex, v_pos.xy * 0.33 + v_pos.z * 0.2).r);
		alb = mix(alb, vec3(0.030, 0.050, 0.075), hole * 0.85);
		gloss = max(gloss, hole * 0.8);
	}
#ifndef BELOW
	bool metal = kind == 3 || kind == 9;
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
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	v_snow = white ? 1.0 : snowed;
	if (white && sparkle > 0.01) {
		e += sparkle_color * crystals(v_pos.xz + v_pos.y * 0.37, 0.19) * sparkle * clamp(lit.r * 1.3, 0.0, 1.0);
	}
#ifdef CUT
	if (pane_ < 1.5) {                                                           // the cut face: a thin pale line, darker outside
		float line_ = smoothstep(1.0, 0.45, pane_);
		alb = mix(alb, vec3(0.0), line_);
		e = mix(e, cut_edge * (0.30 + dot(sky_light, vec3(0.33)) * 0.55), line_);
	}
#endif
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k) * used_to(lit.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
#endif
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		vec3 sun = ATTENUATION * sun_light;
		vec3 c = ALBEDO * mix(vec3(max(nl, 0.0)), on_snow(nl), v_snow) * sun;
		if (v_shine > 0.02 && nl > 0.0) {
			c += min(pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 60.0) * v_shine * 1.6, 2.0) * sun;
		}
		SPECULAR_LIGHT += sunlit(c);
	}
#endif
}
