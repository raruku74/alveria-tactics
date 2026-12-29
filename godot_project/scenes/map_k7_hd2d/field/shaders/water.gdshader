shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The stream in the gorge: it runs west, breaks white at the stones and the piers and stays dark and cold. Opaque; the sky it mirrors
// is a colour, no picture is read.
#include "common.gdshaderinc"
uniform vec3 deep_color = vec3(0.030, 0.074, 0.092);
uniform vec3 sky_mirror = vec3(0.16, 0.19, 0.27);
uniform vec4 rings[16];
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	float t = TIME;
	return soft(p * vec2(0.10, 0.34) + vec2(t * 0.050, 0.0)) * 0.50 + soft(p * vec2(0.26, 0.80) + vec2(t * 0.105, 0.31)) * 0.32 + soft(p * vec2(0.70, 1.70) + vec2(t * 0.20, 0.7)) * 0.18;
}

void fragment() {
	vec2 p = v_pos.xz;
	float h = swell(p);
	vec2 s = vec2(swell(p + vec2(0.05, 0.0)) - h, swell(p + vec2(0.0, 0.05)) - h) / 0.05;
	vec3 n = normalize(vec3(-s.x * 0.34, 1.0, -s.y * 0.34));
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	float fres = 0.05 + 0.80 * pow(1.0 - max(dot(-d, n), 0.0), 3.2);
	vec3 c = mix(deep_color * (0.7 + 1.1 * h), sky_mirror * (0.6 + 0.9 * h) * evening, fres);
	float shore = min(p.y - 9.02, 10.98 - p.y);
	float pier = max(abs(p.x - 8.5) - 1.85, 0.0);
	float lace = soft(p * vec2(0.15, 0.80) + vec2(TIME * 0.045, 0.0)) * 0.6 + soft(p * vec2(0.42, 1.30) + vec2(TIME * 0.090, 0.4)) * 0.4;
	float fall = smoothstep(1.2, -2.4, p.x);                                       // faster and whiter towards the edge
	float foam = smoothstep(0.58, 0.86, lace + 0.17 * smoothstep(0.42, 0.0, shore) + 0.13 * smoothstep(0.55, 0.0, pier) + 0.24 * fall);
	float thread = smoothstep(0.58, 0.74, h) * 0.22;
	for (int i = 0; i < 16; i++) {
		if (rings[i].z >= 0.0) {
			float r = length(p - rings[i].xy) - rings[i].z * 0.9;
			foam += smoothstep(0.10, 0.0, abs(r)) * rings[i].w * max(0.0, 1.0 - rings[i].z * 0.7);
		}
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 white = vec3(0.40, 0.45, 0.52);
	c = mix(c, white * 0.62 * evening, clamp(foam + thread * 0.6, 0.0, 1.0) * 0.72);
	c += spell(v_pos, n) * 0.16;
	vec2 a = veil(v_pos);
	vec3 dim = dusk_at(v_pos);
	EMISSION = veiled(c, v_pos, a) * dim;
	ALBEDO = mix(vec3(0.02), white * 0.55, clamp(foam, 0.0, 1.0)) * (1.0 - a.x) * (1.0 - a.y) * dim;
	ROUGHNESS = 1.0;
}
