shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

// Everything solid. One material for the whole bay: the kind of stuff rides in UV.x (64 per kind), so a chunk is one draw.
// COLOR = tint + mask, CUSTOM0 = baked light (sky, sun bounce, lanterns, sea).
// 0 stone 1 paving 2 wood 3 iron 4 lacquer 5 sand 6 smoked tiles 7 plaster 8 cloth 9 gold 10 lit paper 11 rock 12 needles 13 blossom

#include "air.gdshaderinc"
#include "sea.gdshaderinc"
#include "peek.gdshaderinc"

uniform sampler2D paint_tex : filter_nearest_mipmap, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 floor_rect = vec4(-1.0, -1.0, 30.0, 18.0);
uniform float low = 0.0;
uniform int part = 0;                        // 1 = ground and walls stone by stone, 2 = their calm version for the far view, 0 = everything else
uniform float swap = 0.0;                    // 0 = part 1 is shown, 1 = part 2; between them they change pixel by pixel
uniform float lamp_k = 0.0;                  // how brightly the paper of the lanterns glows

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0));
	UV.x -= float(v_kind) * 64.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (v_kind == 8 && COLOR.a > 0.004) {
		float t = COLOR.a;
		float ph = TIME * 1.9 + w.x * 2.7 + w.z * 2.1 - t * 4.6;
		VERTEX += NORMAL * sign(NORMAL.x + NORMAL.z * 2.0 + 0.001) * (0.050 * sin(ph) + 0.020 * sin(ph * 2.3 + 1.0) + 0.02) * t;
		VERTEX.x += 0.03 * sin(ph * 0.6) * t * t;
	} else if (v_kind >= 12) {
		float ph = TIME * 1.1 + w.x * 0.8 + w.z * 0.6;
		VERTEX.x += (0.020 * sin(ph) + 0.010 * sin(ph * 2.7 + w.y * 3.0)) * COLOR.a * 1.4;
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	float dither = bayer4(FRAGCOORD.xy);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	bool from_below = !IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y < 0.5;      // this is the mirror picture of the sea
	if (from_below) {
		if (v_pos.y < level - 0.02) {
			discard;
		}
	} else if (!IN_SHADOW_PASS && thinned(v_pos, to_eye, dither)) {
		discard;
	}
	if (!IN_SHADOW_PASS && ((part == 1 && dither < swap) || (part == 2 && dither >= swap))) {
		discard;
	}
	vec3 n = normalize(v_nor);
	vec3 an = abs(n);
	float layer = float(v_kind);
	vec4 g = texture(grain_tex, vec3((v_kind == 5 ? v_pos.xz : UV) * 0.15625, layer), part == 2 ? 1.0 : 0.0);   // 40 texels per metre, 256 wide
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float mask = COLOR.a;
	float lum = g.r / 0.82;
	vec3 alb = tint * pow(lum, 1.45);
	vec2 slope = (g.gb - 0.5) * 2.0;
	vec4 lit = open_light(v_light);
	vec3 add = vec3(0.0);
	float gloss = 0.0;                       // 0 dry .. 1 standing water
	bool tread = n.y > 0.6;
	float broad = soft(v_pos.xz * 0.055 + v_pos.y * 0.021);
	float relief = 0.62;
	if (v_kind == 1 || v_kind == 5) {                                        // floors
		vec2 fuv = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
		if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0 && (tread || v_kind == 5)) {
			vec4 paint = texture(paint_tex, fuv, part == 2 ? 0.8 : 0.0);
			paint.rgb = pow(paint.rgb, vec3(2.2));                                // Compatibility hands colours over as they are painted
			float k = paint.a;
			alb = mix(alb, paint.rgb * (0.50 + 0.50 * pow(lum, 1.4)), k);
			slope *= 1.0 - 0.5 * k;
			lit = open_light(textureLod(floorlight_tex, fuv, part == 2 ? 2.4 : 0.0));
		}
		alb *= mix(vec3(1.06, 1.0, 0.93), vec3(0.92, 0.98, 1.04), smoothstep(0.36, 0.66, broad));
	} else if (v_kind == 0 || v_kind == 11) {                                // masonry and rock: streaks, moss, the marks of the sea
		float run = texture(soft_tex, vec3((v_pos.x + v_pos.z) * 0.19, v_pos.y * 0.012, 0.0)).a;
		alb *= 1.0 - (part == 2 ? 0.12 : 0.24) * smoothstep(0.50, 0.68, run) * (tread ? 0.0 : 1.0) * (0.6 + 0.4 * dither);
		alb *= mix(vec3(1.08, 1.0, 0.91), vec3(0.92, 0.98, 1.05), smoothstep(0.38, 0.64, broad));
		float grow = min(mask, 0.5) * 1.0 + (g.a - 0.5) * 0.9 + (broad - 0.5) * 0.9 - 0.40 + (tread ? 0.10 : 0.0);
		float mk = floor(clamp(grow * 3.0, 0.0, 1.0) * 3.0 + dither * 0.7) / 3.0;
		alb = mix(alb, mix(vec3(0.045, 0.062, 0.022), vec3(0.165, 0.195, 0.062), clamp(lum * 1.3 - 0.6, 0.0, 1.0)), clamp(mk, 0.0, 1.0) * 0.78 * smoothstep(0.05, 0.35, v_pos.y));
		tide_marks(alb, gloss, v_pos, smoothstep(0.55, 0.95, mask) * (v_kind == 11 ? smoothstep(0.75, 0.45, n.y) : 1.0), g.r, dither, alb * 0.70);
	} else if (v_kind == 2 || v_kind == 4) {                                 // timber, bare or lacquered
		if (v_kind == 4) {
			float worn = smoothstep(0.55, 0.72, g.a * 0.7 + broad * 0.4);
			alb = mix(alb, alb * vec3(0.80, 0.66, 0.60) + vec3(0.016, 0.010, 0.008), worn * 0.55);
			gloss = 0.10;
		}
		tide_marks(alb, gloss, v_pos, mask, g.r, dither, v_kind == 4 ? vec3(0.185, 0.070, 0.045) : alb * 0.62);
	} else if (v_kind == 6) {                                                 // smoked tiles: a silver sheen on the crests
		alb *= mix(vec3(0.94, 0.98, 1.06), vec3(1.05, 1.0, 0.95), broad);
		relief = 0.95;
	} else if (v_kind == 7) {                                                 // plaster: faint streaks
		float run = texture(soft_tex, vec3((v_pos.x + v_pos.z) * 0.13, v_pos.y * 0.020, 0.0)).a;
		alb *= 1.0 - 0.13 * smoothstep(0.50, 0.70, run);
	} else if (v_kind == 9) {
		gloss = 0.5;
	}
	if (part == 2 && v_kind == 1 && tread) {                                    // from afar: the tile grid of the terrace, one even pixel wide
		vec2 near_line = abs(v_pos.xz - floor(v_pos.xz + 0.5)) / max(vec2(length(vec2(dFdx(v_pos.x), dFdy(v_pos.x))), length(vec2(dFdx(v_pos.z), dFdy(v_pos.z)))), 1e-5);
		alb *= 0.96 * mix(1.0, 0.66, clamp(1.05 - min(near_line.x, near_line.y), 0.0, 1.0));
	}
	float d = level - v_pos.y;                                                 // depth below the sea, metres
	float wet = max(soaked(v_pos, g.r) * (v_kind == 12 || v_kind == 13 || v_kind == 10 ? 0.0 : 1.0), 0.0);
	if (wet > 0.0) {
		alb = mix(alb, alb * alb * 0.55 + alb * vec3(0.44, 0.43, 0.43), wet * 0.85);
		if (v_kind == 5) {                                                     // hollows of the flats hold water
			float pool = smoothstep(0.500, 0.525, soft(v_pos.xz * vec2(0.098, 0.128) + 0.21) * 0.86 + g.a * 0.14 - max(v_pos.y + 0.60, 0.0) * 0.12);
			gloss = max(gloss, wet * mix(0.34, 1.0, pool));
			slope *= 1.0 - 0.95 * pool;
			alb = mix(alb, alb * vec3(0.62, 0.74, 0.76), pool * wet * 0.8);
		} else {
			gloss = max(gloss, wet * 0.35);
		}
	}
	vec3 wn = n;
	if (an.y > max(an.x, an.z)) {
		wn = normalize(n + vec3(slope.x, 0.0, slope.y) * relief);
	} else if (an.x > an.z) {
		wn = normalize(n + vec3(0.0, -slope.y, slope.x) * relief);
	} else {
		wn = normalize(n + vec3(slope.x, -slope.y, 0.0) * relief);
	}
	lit.r *= 1.0 + 0.9 * dot(wn - n, vec3(-0.35, 0.75, 0.30));
	vec3 amb = indoor(max(lit, vec4(0.0)));
	if (v_kind == 6) {                                                        // smoked clay stays silver-grey under a coloured sky
		amb = mix(vec3(dot(amb, vec3(0.30, 0.45, 0.25))), amb, 0.50);
	}
	float dance = threads(vec2(v_pos.x + v_pos.y * 0.6, v_pos.z - v_pos.y * 0.7) * 1.25);
	amb += lit.a * glimmer * (0.45 + 1.9 * dance) * step(0.0, -d + 0.02);      // light thrown up by the waves
	amb = sqrt(amb * amb + shade_floor * shade_floor * (0.55 + 0.45 * n.y) * (0.5 + 0.5 * lum));
	if (v_kind >= 12) {
		amb *= 1.0 + 0.25 * (mask - 0.4);
	}
	if (v_kind == 10) {                                                       // paper with a flame behind it
		float beat = 0.95 + 0.05 * sin(TIME * 2.3 + v_pos.x * 5.0 + v_pos.z * 3.0);
		add = tint * mask * lamp_k * beat * (0.70 + 0.55 * pow(lum, 2.0));
		alb = mix(tint, vec3(0.78, 0.70, 0.58), 0.55) * pow(lum, 1.2) * mix(1.0, 0.35, clamp(lamp_k, 0.0, 1.0));
	}
	if (gloss > 0.0 && d < 0.02 && !from_below) {                              // wet things pick up sky, torii and lanterns
		vec3 r = reflect(-to_eye, normalize(mix(vec3(0.0, 1.0, 0.0), wn, v_kind == 5 ? 0.35 : 1.0)));
		vec3 m = min(sky_in(r, broad), vec3(v_kind == 5 ? 9.0 : 0.8)) * lit.r;
		float f = gloss * (v_kind == 5 ? 0.52 : 0.16);
		if (v_kind == 5 && tread) {
			vec4 mir = mirrored_at(v_pos, VIEW_MATRIX, PROJECTION_MATRIX, vec2(slope.x, slope.y) * (1.0 - gloss) * 0.010, VIEWPORT_SIZE);
			m = mix(m, mir.rgb, clamp(mir.a, 0.0, 1.0));
			f *= mix(1.0, 1.25, mir.a);
		}
		alb *= 1.0 - f * 0.55;
		add += m * f + lit.b * lamp_light * gloss * 0.05;
	}
	vec3 e = alb * amb + add;
	v_threads = 0.0;
	v_dim = 1.0;
	if (d > 0.0 && !from_below) {
		vec3 through = pow(water_tint, vec3(d * 2.1));
		float far = smoothstep(16.0, 30.0, px_per_m);
		float th = threads(v_pos.xz + sun_dir.xz * d);
		v_threads = th * smoothstep(0.0, 0.12, d) * exp(-d * 0.9) * mix(0.35, 1.0, far) * smoothstep(0.2, 0.8, n.y);
		e *= 1.0 + 0.35 * v_threads;
		e = e * through + water_body * (1.0 - through) * 1.6;
		alb *= through;
		v_dim = 0.90;
	}
	if (from_below) {                                                          // no second sun and no second shadow map for the mirror
		e += alb * sun_light * smoothstep(-0.02, 0.8, dot(wn, -sun_dir)) * 0.20;
	}
	vec3 h = haze(vec3(0.0), v_pos, CAMERA_POSITION_WORLD);                  // the part of the air that lies in front of it
	float clear = haze(vec3(1.0), v_pos, CAMERA_POSITION_WORLD).r - h.r;
	ALBEDO = alb * clear;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 1.0;
	EMISSION = e * clear + h;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float k = v_kind >= 12 ? smoothstep(-0.45, 0.85, nl) : smoothstep(-0.02, 0.80, nl);
		DIFFUSE_LIGHT += k * ATTENUATION * LIGHT_COLOR * drift(v_pos) * v_dim * (1.0 + 1.15 * v_threads) / PI;
	}
}
