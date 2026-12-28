shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The moat. Instead of a second camera it mirrors what is already on the screen: the wall planes behind the water are
// known, so the reflected ray is met with them and the picture is read at that place.

#include "air.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 water_deep = vec3(0.03, 0.06, 0.07);
uniform vec3 water_sky = vec3(0.35, 0.4, 0.47);
uniform float bridge = 1.0;                  // 1 = the drawbridge lies over the water
uniform vec3 lip = vec3(11.5, 18.9, 0.0);    // where the slag comes down: x, z
uniform float spill = 0.0;
uniform float low = 0.0;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return soft(p * vec2(0.115, 0.15) + vec2(TIME * 0.007, TIME * 0.010)) * 0.6 + soft(p * vec2(0.31, 0.37) - vec2(TIME * 0.014, TIME * 0.006)) * 0.4;
}

void fragment() {
	vec2 p = floor(v_pos.xz * 40.0 + 0.5) / 40.0;
	float h = swell(p);
	vec2 s = vec2(swell(p + vec2(0.10, 0.0)) - h, swell(p + vec2(0.0, 0.10)) - h) * 5.5;
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 r = normalize(reflect(d, normalize(vec3(-s.x * 0.20, 1.0, -s.y * 0.20))));
	vec3 sky = water_sky * (0.62 + 0.75 * h);
	vec3 mir = sky;
	float shade = 1.0;
	// which wall does the mirrored ray meet?
	float t = 1e6;
	float top = 0.0;
	if (v_pos.z > 17.9 && r.z < -0.01) {
		t = (18.02 - v_pos.z) / r.z;
		top = 2.05 + 0.55 * step(abs(v_pos.x + r.x * t - 10.0), 2.0);
	} else if (r.x > 0.01) {
		t = (-0.32 - v_pos.x) / r.x;
		float z = v_pos.z + r.z * t;
		top = z < 5.0 ? 3.4 : (z < 11.4 ? 2.4 : 1.4);
	}
	vec3 hit = v_pos + r * t;
	float under = 0.0;
	float tb = (-0.12 - v_pos.y) / max(r.y, 0.01);
	vec2 q = v_pos.xz + r.xz * tb;
	under = max(under, bridge * step(abs(q.x - 10.0), 1.0) * step(18.0, q.y) * step(q.y, 21.0));
	under = max(under, step(abs(q.x - 2.5), 0.5) * step(18.0, q.y) * step(q.y, 21.0));
	if (t < 1e5 && hit.y < top && low > 0.5) {               // light mode: a flat dark wall instead of the mirrored picture
		mir = shade_floor * 0.10 + water_deep;
	} else if (t < 1e5 && hit.y < top) {
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hit, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 e = min(uv, 1.0 - uv);
		float ok = smoothstep(0.0, 0.05, min(e.x, e.y));
		mir = mix(water_sky * 0.25, texture(screen_tex, uv).rgb, ok) * vec3(0.86, 0.95, 1.0);
	}
	mir = mix(mir, water_deep * 1.2, under * 0.80);
	float fres = 0.42 + 0.30 * smoothstep(0.42, 0.66, h);
	vec3 c = mix(water_deep, mir, fres);
	c = mix(c, water_deep * 0.7, under * 0.45);
	// scum and foam along the stones
	float shore = min(abs(v_pos.z - 18.21) + step(v_pos.x, -0.2) * 9.0, abs(v_pos.z - 20.66) + step(v_pos.x, -5.2) * 9.0);
	shore = min(shore, abs(v_pos.x + 0.24) + step(18.2, v_pos.z) * 9.0);
	float foam = step(shore, 0.05 + 0.11 * smoothstep(0.42, 0.62, soft(p * 0.5 + vec2(TIME * 0.012, 0.0)))) * step(0.40, soft(p * 1.9));
	c = mix(c, water_sky * 0.62 + 0.02, foam * 0.55);
	float glint = step(0.675, h + 0.10 * soft(p * 1.3 + TIME * 0.02));
	c += water_sky * glint * 0.32 * (1.0 - under);
	// the slag: a glowing patch with rings
	float dl = length((v_pos.xz - lip.xy) * vec2(1.0, 1.25));
	c += pour_light * (exp(-dl * 1.5) * 0.55 + exp(-dl * 0.55) * 0.10) * (0.55 + 0.9 * smoothstep(0.40, 0.62, h));
	float ring = step(0.80, sin(dl * 15.0 - TIME * 7.0)) * smoothstep(1.7, 0.25, dl) * spill;
	c = mix(c, mix(water_sky, vec3(1.0, 0.55, 0.22), 0.6), ring * 0.50);
	c = mix(c, vec3(1.0, 0.62, 0.22), smoothstep(0.26, 0.10, dl) * spill * 0.9);
	ALBEDO = haze(c, v_pos, CAMERA_POSITION_WORLD);
	ALPHA = 1.0;
}
