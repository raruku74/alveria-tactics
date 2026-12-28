// Everything solid. One material for the whole bay: the kind of stuff rides in UV.x (64 per kind), so a chunk is one draw.
// COLOR = tint + mask, CUSTOM0 = baked light (sky, sun bounce, lanterns, sea).
// 0 stone 1 paving 2 wood 3 iron 4 lacquer 5 sand 6 roof tiles 7 plaster 8 cloth 9 gold 10 lit paper 11 rock 12 bark 13 charred cedar
// 14 straw 15 forest floor; 16 = painted tiles of roofs that stay far away
// OPEN = this version never thins out (the ground); BELOW = the version the mirror picture uses: no relief, no second sun.

#include "air.gdshaderinc"
#include "tide.gdshaderinc"
uniform float close_by = 0.0;                // whatever comes this close to the camera (metres) fades out

uniform sampler2DArray skin_tex : filter_linear_mipmap_anisotropic, repeat_enable;       // colour (170 = the tint itself), height
uniform sampler2DArray relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;     // slopes, gloss, hollows
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_disable;          // the painting on the ground of the board
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_disable;         // its slopes, puddles, grit
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-1.0, -1.0, 30.0, 18.0);
uniform float lamp_k = 0.0;                  // how brightly the paper of the lanterns glows

const float REPEAT = 0.2109375;              // 108 / 512: two texels for each pixel of a figure

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (v_kind == 8 && COLOR.a > 0.004) {
		float t = COLOR.a;
		float ph = TIME * 1.9 + w.x * 2.7 + w.z * 2.1 - t * 4.6;
		VERTEX += NORMAL * sign(NORMAL.x + NORMAL.z * 2.0 + 0.001) * (0.050 * sin(ph) + 0.020 * sin(ph * 2.3 + 1.0) + 0.02) * t;
		VERTEX.x += 0.03 * sin(ph * 0.6) * t * t;
	}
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
#else
#ifndef OPEN
	if (!IN_SHADOW_PASS && distance(v_pos, eye) < close_by * (0.92 + 0.16 * bayer4(FRAGCOORD.xy))) {
		discard;
	}
#endif
#endif
	vec3 n = v_nor / max(length(v_nor), 0.001);
	int kind = v_kind == 6 && COLOR.a > 0.8 ? 16 : v_kind;
	float depth = level - v_pos.y;
	vec2 uv = kind == 5 ? v_pos.xz : (kind == 15 ? (v_pos.xz + v_pos.y * vec2(0.62, 0.38)) * 1.7 : UV);
#ifndef BELOW
	if (depth > 0.02 && (kind == 5 || kind == 1)) {                              // the moving surface bends what lies on the bed
		uv += swell(v_pos.xz) * min(depth, 0.8) * 0.16;
	}
#endif
	vec4 s = texture(skin_tex, vec3(uv * REPEAT, float(kind)));
	vec3 tint = lin(COLOR.rgb);
	float mask = COLOR.a;
	vec3 grain = lin(s.rgb) * 2.482;                                         // 1 where the drawing shows the tint itself
	vec3 alb = tint * grain;
	float gloss = 0.0;                                                          // 0 dry .. 1 a film of water
	bool tread = n.y > 0.6;
	float broad = texture(noise_tex, v_pos.xz * 0.031 + v_pos.y * 0.013).r;
	vec4 lit = open_light(v_light);
	float grit = s.a;
#ifndef BELOW
	vec4 b = texture(relief_tex, vec3(uv * REPEAT, float(kind)));
	vec2 slope = (b.rg - 0.5) * 4.0;                                            // points downhill
	float hollow = b.a;
	gloss = b.b;
	// how u and v run along the surface
	vec3 dpx = dFdx(v_pos), dpy = dFdy(v_pos);
	vec3 r1 = cross(dpy, n), r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	det = abs(det) < 1e-9 ? 1e-9 : det;
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 gu = (r1 * ux.x + r2 * uy.x) / det;
	vec3 gv = (r1 * ux.y + r2 * uy.y) / det;
	float gl = max(length(gu), length(gv));
	float tame = gl > 1.6 ? 1.6 / gl : 1.0;
	gu *= tame;
	gv *= tame;
	float relief = 0.80;
#endif
	if (kind == 5 || kind == 1 || kind == 15) {                                // the ground of the board is painted from above
		vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
		if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0 && (tread || kind == 5)) {
			vec2 e_ = min(fuv, 1.0 - fuv) * floor_rect.zw;
			float in_ = clamp(min(e_.x, e_.y) * 2.0, 0.0, 1.0);
#ifndef BELOW
			fuv += (uv - v_pos.xz) * (kind == 1 ? 0.0 : 1.0) / floor_rect.zw;
			vec4 g = texture(ground_tex, fuv);
			slope = slope * (kind == 5 ? 0.6 : 1.0) + (g.rg - 0.5) * 2.0 * in_;
			grit = mix(grit, g.a, 0.6);
			vec4 paint = texture(paint_tex, fuv);
#else
			vec4 paint = textureLod(paint_tex, fuv, 2.0);
#endif
			float k = paint.a * in_;
			alb = mix(alb, lin(paint.rgb) * mix(vec3(1.0), grain, 0.55), k);
			lit = mix(lit, open_light(texture(floorlight_tex, fuv)), in_);
		}
		alb *= mix(vec3(1.05, 1.0, 0.94), vec3(0.93, 0.98, 1.03), smoothstep(0.36, 0.66, broad));
	} else if (kind == 0 || kind == 11) {                                        // masonry and rock: streaks, moss, the marks of the sea
		float run = texture(noise_tex, vec2((v_pos.x + v_pos.z) * 0.33, v_pos.y * 0.030)).r;
		alb *= 1.0 - 0.34 * smoothstep(0.50, 0.70, run) * (tread ? 0.0 : 1.0);
		alb *= mix(vec3(1.07, 1.0, 0.92), vec3(0.92, 0.98, 1.05), smoothstep(0.38, 0.64, broad));
#ifndef BELOW
		float grow = min(mask, 0.5) + (texture(noise_tex, vec2(v_pos.x + v_pos.z * 0.8, v_pos.y + v_pos.z * 0.6) * 0.23).r - 0.5) * 2.2 + (0.5 - hollow) * 1.1 - 0.42 + (tread ? 0.16 : 0.0);
		float mk = smoothstep(0.02, 0.16, grow) * smoothstep(0.05, 0.35, v_pos.y);
		alb = mix(alb, mix(vec3(0.030, 0.046, 0.012), vec3(0.150, 0.190, 0.045), clamp(grit * 1.1, 0.0, 1.0)), mk * 0.80);
#endif
		tide_marks(alb, gloss, v_pos, smoothstep(0.55, 0.95, mask) * (kind == 11 ? smoothstep(0.86, 0.50, n.y) : 1.0), grit, alb * 0.70);
	} else if (kind == 2 || kind == 4) {                                         // timber, bare or lacquered
		tide_marks(alb, gloss, v_pos, mask, grit, kind == 4 ? vec3(0.150, 0.052, 0.032) : alb * 0.62);
	}
	if (kind == 6 || kind == 16) {                                               // smoked tiles: silver grey, not blue
		alb = mix(vec3(dot(alb, vec3(0.30, 0.45, 0.25))), alb, 0.55) * 1.12;
	}
	float wet = kind == 10 || kind == 8 ? 0.0 : soaked(v_pos, grit);
#ifndef BELOW
	float pool = 0.0;
	if (wet > 0.0) {
		alb = mix(alb, alb * alb * 0.75 + alb * vec3(0.40, 0.39, 0.39), wet * 0.80);
		if (kind == 5) {                                                          // hollows of the flats hold water
			vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
			bool on = fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0;
			pool = (on ? texture(ground_tex, fuv).b : smoothstep(0.52, 0.58, texture(noise_tex, v_pos.xz * 0.071).r)) * wet;
			gloss = max(gloss, wet * mix(0.30, 1.0, pool));
			slope *= 1.0 - 0.97 * pool;
			slope += swell(v_pos.xz * 1.6) * 0.05 * pool;
			alb = mix(alb, alb * vec3(0.50, 0.60, 0.62), pool * 0.85);
		} else {
			gloss = max(gloss, wet * 0.45);
		}
	}
	vec3 wn = normalize(n + (gu * slope.x + gv * slope.y) * relief);
	if (any(isnan(wn)) || any(isinf(wn))) {                                      // crumbs smaller than a pixel have no slopes to speak of
		wn = n;
	}
	float open_ = mix(1.0, smoothstep(0.05, 0.62, hollow), 0.55);
	// lanterns: which way the baked light grows tells where they hang
	vec3 way = (r1 * dFdx(lit.b) + r2 * dFdy(lit.b)) / det;
	way /= length(way) + 0.05 + 0.15 * lit.b;
	way = any(isnan(way)) ? vec3(0.0) : way;
	lit.r *= max(1.0 + 0.95 * dot(wn - n, vec3(-0.35, 0.80, 0.30)), 0.0) * open_;
	lit.g *= open_;
	lit.b *= max(1.0 + 1.1 * dot(wn - n, normalize(way + n * 0.6 + vec3(0.0, 0.251, 0.0007))), 0.0) * open_;
#else
	vec3 wn = n;
#endif
	vec3 amb = lit.r * sky_light + lit.g * bounce_light + fire(lit.b);
	if (depth < 0.02 && lit.a > 0.001) {
		amb += lit.a * glimmer * (0.40 + 1.3 * threads(vec2(v_pos.x + v_pos.y * 0.6, v_pos.z - v_pos.y * 0.7) * 1.1));      // light thrown up by the waves
	}
	amb += shade_floor * (0.55 + 0.45 * n.y);
	vec3 add = vec3(0.0);
	if (kind == 10) {                                                            // paper with a flame behind it
		float beat = 0.95 + 0.05 * sin(TIME * 2.3 + v_pos.x * 5.0 + v_pos.z * 3.0);
		add = tint * grain * mask * lamp_k * beat;
		alb = mix(tint, vec3(0.78, 0.70, 0.58), 0.55) * grain * mix(0.9, 0.35, clamp(lamp_k * 0.2, 0.0, 1.0));
	}
#ifndef BELOW
	if (gloss > 0.02 && depth < 0.02) {                                          // wet or polished things pick up sky, torii and lanterns
		vec3 rn = kind == 5 ? normalize(mix(vec3(0.0, 1.0, 0.0), wn, mix(0.75, 0.30, pool))) : wn;
		vec3 r = reflect(-to_eye, rn);
		float graze = pow(1.0 - clamp(dot(to_eye, rn), 0.0, 1.0), 3.0);
		vec3 m = sky_in(r) * clamp(lit.r * 1.1, 0.0, 1.0);
		float f = gloss * (kind == 5 ? mix(0.10, 0.42, pool) + 0.35 * graze : 0.05 + 0.45 * graze);
		if (kind == 5 && tread) {
			vec4 mir = mirrored_at(v_pos, VIEW_MATRIX, PROJECTION_MATRIX, vec2(wn.x, wn.z) * mix(0.030, 0.012, pool));
			m = mix(m, mir.rgb / max(mir.a, 0.05), clamp(mir.a, 0.0, 1.0));
		}
		alb *= 1.0 - f * 0.6;
		add += m * f;
		vec3 h = normalize(to_eye - sun_dir);
		add += sun_light * min(pow(max(dot(wn, h), 0.0), mix(18.0, 90.0, gloss)) * gloss * 0.22 * lit.r, 0.25);      // no second shadow here: open sky stands in for it
	}
#endif
	vec3 e = clamp(alb * amb + add, vec3(0.0), vec3(12.0));
#ifdef BELOW
	e += alb * sun_light * smoothstep(-0.02, 0.9, dot(wn, -sun_dir)) * smoothstep(0.35, 0.85, lit.r) * 0.8;
	v_sunk = vec2(0.0, 1.0);
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	v_sunk = drown(e, alb, v_pos, n, to_eye);
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, haze_color, k);
#endif
	ROUGHNESS = 1.0;
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		DIFFUSE_LIGHT += smoothstep(-0.04, 1.0, nl) * ATTENUATION * sun_light * drift(v_pos) * v_sunk.y * (1.0 + 1.3 * v_sunk.x);
	}
#endif
}
