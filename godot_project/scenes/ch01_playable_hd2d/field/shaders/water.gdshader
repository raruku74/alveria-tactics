shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The flood. The stones below are already tinted by matter.gdshader; this sheet adds the mirror image of the
// cathedral, the glowing web of light, foam at every edge, coloured sun pools and the rings units leave behind.

#include "common.gdshaderinc"

uniform sampler2D mirror_tex : filter_linear, repeat_disable;
uniform sampler2D shore_tex : filter_linear, repeat_disable;   // rgb = sun that lands here, a = distance to stone
uniform vec4 shore_rect = vec4(-8.0, -5.0, 38.0, 26.0);
uniform float use_mirror = 1.0;
uniform vec3 sun_color = vec3(1.0, 0.73, 0.44);
uniform vec4 rings[16];     // x, z, age in seconds (negative = off), strength
uniform vec4 feet[20];      // x, z, radius, unused: who stands in the water
uniform int feet_count = 0;
uniform vec3 spouts[4];     // x, z, radius of falling water (radius 0 = none)
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return texture(noise_tex, p * 0.115 + vec2(TIME * 0.010, TIME * 0.016)).r * 0.6 + texture(noise_tex, p * 0.29 - vec2(TIME * 0.021, TIME * 0.009)).r * 0.4;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {
		discard;
	}
	vec2 p = v_pos.xz;
	float e = 0.10;
	float h = swell(p);
	vec2 slope = vec2(swell(p + vec2(e, 0.0)) - h, swell(p + vec2(0.0, e)) - h) / e;
	float crest = 0.0;
	for (int i = 0; i < 16; i++) {
		if (rings[i].z >= 0.0) {
			vec2 d = p - rings[i].xy;
			float r = length(d) + 1e-4;
			float age = rings[i].z;
			float front = age * 1.35;
			float x = (r - front) * 9.0;
			float w = exp(-x * x * 0.35) * rings[i].w * exp(-age * 1.9);
			slope += d / r * cos(x * 1.7) * w * 0.9;
			crest = max(crest, w * smoothstep(0.35, 1.0, cos(x * 1.7)));
		}
	}
	vec2 suv = (p - shore_rect.xy) / shore_rect.zw;
	vec4 shore = texture(shore_tex, suv);
	bool open_sea = suv.x < 0.0 || suv.y < 0.0 || suv.x > 1.0 || suv.y > 1.0;
	vec3 sun = open_sea ? vec3(0.22) : shore.rgb * 2.0;
	float edge = open_sea ? 1.0 : shore.a;
	for (int i = 0; i < feet_count; i++) {
		edge = min(edge, max(length((p - feet[i].xy) * vec2(1.0, 1.25)) - feet[i].z, 0.0) * 1.3);
	}
	float boil = 0.0;
	for (int i = 0; i < 4; i++) {
		if (spouts[i].z > 0.0) {      // where a spring falls in: foam that churns, rings that never stop
			vec2 d = (p - spouts[i].xy) * vec2(1.0, 1.2);
			float r = length(d) + 1e-4;
			float torn = texture(noise_tex, d * 1.1 - d / r * TIME * 0.22).r;
			boil = max(boil, smoothstep(spouts[i].z * 1.5, spouts[i].z * 0.5, r - (torn - 0.5) * 0.30));
			float w = exp(-r * 2.1) * smoothstep(0.1, 0.35, r);
			slope += d / r * cos(r * 19.0 - TIME * 8.0) * w * 0.55;
			crest = max(crest, w * 0.85 * smoothstep(0.72, 1.0, cos(r * 19.0 - TIME * 8.0)) * step(0.42, torn));
		}
	}
	vec3 eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	vec3 n = normalize(vec3(-slope.x * 0.42, 1.0, -slope.y * 0.42));
	float fres = 0.36 + 0.64 * pow(1.0 - max(dot(n, eye), 0.0), 3.2);

	// mirror image
	vec2 muv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(slope.x, -slope.y) * vec2(0.010, 0.026);
	vec3 sky = mix(vec3(0.10, 0.20, 0.26), vec3(0.78, 0.46, 0.27), pow(clamp(dot(normalize(vec3(-eye.x, 0.0, -eye.z)), normalize(vec3(-sun_dir.x, 0.0, -sun_dir.z))) * 0.5 + 0.5, 0.0, 1.0), 3.0) * 0.8);
	vec3 mir = use_mirror > 0.5 ? texture(mirror_tex, muv).rgb : pow(sky, vec3(0.4545));
	mir = pow(mir, vec3(2.2));

	// web of light, tinted by the glass where the sun comes through a window
	float lit = max(sun.r, max(sun.g, sun.b));
	float line = caustic(p * 0.215 + slope * 0.012, TIME * 0.42 + 20.0);
	float veil = smoothstep(0.40, 0.60, h);
	vec3 web_col = mix(vec3(0.42, 0.86, 0.88) * evening, sun * sun_color * 1.3 + 0.12, clamp(lit * 1.5, 0.0, 1.0));
	float web_a = line * mix(0.38 + 0.44 * veil, 1.0, clamp(lit * 1.4, 0.0, 1.0)) * (open_sea ? 0.35 : 1.0);

	// foam hugging every stone, breathing in and out
	float breath = edge + 0.035 * sin(TIME * 1.1 + p.x * 3.1 + p.y * 2.3) + (texture(noise_tex, p * 0.9 + TIME * 0.01).r - 0.5) * 0.16;
	float torn = texture(noise_tex, p * 1.9 - TIME * 0.013).r;
	float foam = (1.0 - smoothstep(0.020, 0.055, breath)) * 0.70 * smoothstep(0.34, 0.52, torn + 0.10) + (1.0 - smoothstep(0.006, 0.026, abs(breath - 0.15))) * 0.34 * step(0.04, edge) * smoothstep(0.42, 0.60, torn);
	if (!open_sea) {      // a joint between two stones is all edge: foam needs open water on one side
		vec2 o = 0.17 / shore_rect.zw;
		float open = max(max(texture(shore_tex, suv + vec2(o.x, 0.0)).a, texture(shore_tex, suv - vec2(o.x, 0.0)).a), max(texture(shore_tex, suv + vec2(0.0, o.y)).a, texture(shore_tex, suv - vec2(0.0, o.y)).a));
		foam *= smoothstep(0.07, 0.17, open);
	}
	vec3 foam_col = mix(vec3(0.42, 0.62, 0.64) * (0.4 + 0.6 * evening), vec3(1.0, 0.93, 0.80), clamp(lit, 0.0, 1.0));

	// glitter of the low sun
	float glint = pow(max(dot(reflect(-eye, normalize(vec3(-slope.x, 1.0, -slope.y))), -sun_dir), 0.0), 60.0) * clamp(lit, 0.0, 1.0);

	vec3 body = vec3(0.016, 0.255, 0.290) * mix(evening, vec3(0.55, 0.75, 1.0), hour * 0.5) + sun * sun_color * vec3(0.13, 0.17, 0.15);
	float depth_a = open_sea ? 0.80 : mix(0.22, 0.52, smoothstep(0.0, 1.0, edge));
	vec3 col = body;
	float a = depth_a;
	float shine = dot(mir, vec3(0.3, 0.5, 0.2));
	float ma = clamp(fres * mix(0.45, 1.25, smoothstep(0.02, 0.45, shine)), 0.0, 0.90);
	col = mix(col, mir * vec3(0.94, 1.0, 1.0), ma);
	a = max(a, mix(a, 1.0, ma));
	col = mix(col, web_col, web_a);
	a = mix(a, 1.0, web_a * 0.8);
	float f = clamp(foam + crest * 0.75 + boil, 0.0, 1.0);
	col = mix(col, foam_col, f);
	a = mix(a, 1.0, f);
	col += sun_color * glint * 1.4;
	ALBEDO = col * dusk_at(v_pos) + spell(v_pos, vec3(0.0, 1.0, 0.0)) * (0.25 + line * 0.8 + f * 0.5);
	ALPHA = clamp(a, 0.05, 1.0);
	ALBEDO += air(CAMERA_POSITION_WORLD, v_pos, FRAGCOORD.xy) / ALPHA;
}
