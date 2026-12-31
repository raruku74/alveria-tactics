shader_type spatial;
render_mode blend_mix, depth_draw_never, ambient_light_disabled, specular_disabled, cull_disabled;
// The canal and the sea, 0.8 m below the quays. How far a place is from the nearest wall is reckoned from the plan of the harbour, so foam, shallows
// and the green light over the stones need no depth texture; what it mirrors is found by following the mirrored ray to a few plain boxes, so no screen
// texture is read either.
#include "common.gdshaderinc"
uniform vec3 deep_color = vec3(0.016, 0.135, 0.150);
uniform vec3 shoal_color = vec3(0.085, 0.330, 0.300);
uniform vec3 sky_low = vec3(0.86, 0.80, 0.70);
uniform vec3 sky_mirror = vec3(0.40, 0.54, 0.66);
uniform vec4 rings[16];
const float LEVEL = -0.80;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float box(vec2 p, vec2 lo, vec2 hi) {          // metres outside a rectangle, negative inside
	vec2 d = max(lo - p, p - hi);
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float shore(vec2 p) {                          // metres to the nearest wall
	float canal = min(p.x - 10.0, 12.0 - p.x);
	float land = min(box(p, vec2(-99.0, -99.0), vec2(20.0, 14.0)), box(p, vec2(35.0, -99.0), vec2(199.0, 199.0)));
	land = min(land, p.y + 26.0);
	if (p.x > 9.99 && p.x < 12.01) {
		return p.y < 14.0 ? (p.y > 3.0 ? min(canal, p.y - 3.0) : canal) : max(land, min(length(p - vec2(10.0, 14.0)), length(p - vec2(12.0, 14.0))));
	}
	return land;
}

float swell(vec2 p) {
	float t = TIME;
	return soft(p * vec2(0.16, 0.22) + vec2(-t * 0.016, t * 0.010)) * 0.50 + soft(p * vec2(0.41, 0.56) + vec2(-t * 0.034, 0.31)) * 0.32 + soft(p * vec2(1.05, 1.35) + vec2(t * 0.050, 0.7 - t * 0.03)) * 0.18;
}

// The share of a mirrored box, met by the ray o + d t; its colour fades with the height at which it is met.
float hit(vec3 o, vec3 d, vec3 lo, vec3 hi) {
	vec3 a = (lo - o) / d, b = (hi - o) / d;
	vec3 n = min(a, b), f = max(a, b);
	float near = max(max(n.x, n.y), n.z), far = min(min(f.x, f.y), f.z);
	return near < far && far > 0.0 ? 1.0 : 0.0;
}

void fragment() {
	vec2 p = v_pos.xz;
	float s = shore(p);
	float open = smoothstep(0.2, 3.0, s);
	float h = swell(p);
	vec2 g = vec2(swell(p + vec2(0.05, 0.0)) - h, swell(p + vec2(0.0, 0.05)) - h) / 0.05;
	vec3 n = normalize(vec3(-g.x * 0.16, 1.0, -g.y * 0.16));
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	float fres = min(0.05 + 0.75 * pow(1.0 - max(dot(-d, n), 0.0), 3.2), 0.60);
	vec3 r = reflect(d, normalize(vec3(-g.x * 0.055, 1.0, -g.y * 0.055)));
	r.y = max(r.y, 0.02);
	// the mirror: sky, then what stands along the shores
	vec3 m = mix(sky_low, sky_mirror, smoothstep(0.05, 0.70, r.y));
	vec2 way = normalize(r.xz + vec2(1e-5));
	m += vec3(0.32, 0.20, 0.08) * pow(max(dot(way, -normalize(sun_dir.xz)), 0.0), 3.0);
	vec3 o = vec3(p.x, LEVEL, p.y);
	float wall = p.x < 12.02 && p.y < 14.0 ? step(LEVEL + r.y * (12.0 - p.x) / max(r.x, 0.05), 0.0) : 0.0;
	m = mix(m, vec3(0.20, 0.19, 0.15), wall * 0.85);
	if (p.x > 19.0) {
		m = mix(m, vec3(0.46, 0.41, 0.35), hit(o, r, vec3(36.4, -1.0, -60.0), vec3(40.4, 3.4, 40.0)) * 0.75);
		m = mix(m, vec3(0.48, 0.24, 0.15), hit(o, r, vec3(36.8, 3.4, -60.0), vec3(40.0, 4.3, 40.0)) * 0.75);
		m = mix(m, vec3(0.44, 0.40, 0.34), hit(o, r, vec3(19.5, -1.0, -31.4), vec3(36.0, 3.6, -27.4)) * 0.75);
		m = mix(m, vec3(0.16, 0.12, 0.085), hit(o, r, vec3(24.5, -1.0, 3.5), vec3(26.8, 0.25, 11.8)) * 0.85);
		m = mix(m, vec3(0.10, 0.085, 0.06), hit(o, r, vec3(20.0, -0.1, 7.0), vec3(24.0, 0.05, 9.0)) * 0.85);
	}
	// the body: green over the stones at a wall, darker outside
	vec3 c = mix(shoal_color, deep_color * (0.75 + 0.55 * h), smoothstep(0.0, 1.9, s + (h - 0.5) * 0.5));
	float light = caustic(p * 0.30 + g * 0.02, TIME * 0.42 + 20.0);
	c += vec3(0.42, 0.62, 0.50) * light * mix(0.40, 0.035, smoothstep(0.0, 1.6, s));
	float lace = soft(p * vec2(0.52, 0.60) + vec2(-TIME * 0.020, TIME * 0.013));
	float foam = smoothstep(0.17, 0.02, s + (lace - 0.5) * 0.22) * smoothstep(0.30, 0.62, lace) * 0.62;
	foam += smoothstep(0.71, 0.78, lace * 0.6 + h * 0.42) * 0.14 * open;
	for (int i = 0; i < 16; i++) {
		if (rings[i].z >= 0.0) {
			float q = length(p - rings[i].xy) - rings[i].z * 0.9;
			foam += smoothstep(0.07, 0.0, abs(q)) * rings[i].w * max(0.0, 1.0 - rings[i].z * 0.7);
		}
	}
	// the path of the sun: single glints on the crests
	vec3 hv = normalize(-normalize(sun_dir) - d);
	float sun = pow(max(dot(normalize(vec3(-g.x * 0.34, 1.0, -g.y * 0.34)), hv), 0.0), 90.0);
	float glint = sun * smoothstep(0.44, 0.62, h) * 1.5;
	vec3 dim = dusk_at(v_pos);
	c = mix(c, vec3(0.66, 0.74, 0.70), clamp(foam, 0.0, 1.0) * 0.72);
	vec2 a = veil(v_pos);
	EMISSION = veiled(c * 0.46 + m * fres * (0.72 + 0.4 * h) + spell(v_pos, n) * 0.16, v_pos, a) * dim;
	ALBEDO = (c * 0.34 + vec3(1.0, 0.86, 0.62) * glint) * (1.0 - a.x) * dim;      // the sunlit half: shadows of houses stay readable on it
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(mix(0.80, 0.975, smoothstep(0.0, 1.0, s)) + foam * 0.3 + fres * 0.3, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
