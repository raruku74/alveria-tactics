shader_type spatial;
render_mode blend_mix, depth_draw_never, ambient_light_disabled, specular_disabled, cull_disabled;
// The channels. How full and how deep a tile is comes from state_tex. Deep reaches are dark blue and hide their bed; fords are pale, one looks
// down on the stones and folded sunlight runs over them. The sky it mirrors is a colour: no screen and no depth texture is read.
#include "common.gdshaderinc"
uniform vec3 deep_color = vec3(0.014, 0.150, 0.290);
uniform vec3 ford_color = vec3(0.170, 0.560, 0.560);
uniform vec3 sky_mirror = vec3(0.30, 0.48, 0.66);
uniform vec4 rings[16];
uniform float barred = 0.0;                    // thin bars on what nobody can enter
varying vec3 v_pos;
varying flat float v_full;

void vertex() {
	v_full = ground_state(UV).x;
	VERTEX.y -= 0.17 * (1.0 - v_full);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 along(vec2 p) {                           // down the channel, across it
	return abs(p.x - 10.5) < 0.5 && abs(p.y - 4.5) > 0.5 && abs(p.y - 10.5) > 0.5 ? p.yx : p;
}

float swell(vec2 p) {
	float t = TIME;
	return soft(p * vec2(0.13, 0.30) + vec2(-t * 0.028, 0.0)) * 0.50 + soft(p * vec2(0.33, 0.72) + vec2(-t * 0.060, 0.31)) * 0.32 + soft(p * vec2(0.9, 1.6) + vec2(-t * 0.11, 0.7)) * 0.18;
}

void fragment() {
	if (v_full < 0.02) {
		discard;
	}
	vec2 p = along(v_pos.xz);
	vec3 state = ground_state(v_pos.xz);
	float deep = smoothstep(0.34, 0.66, state.y);
	float h = swell(p);
	vec2 s = vec2(swell(p + vec2(0.05, 0.0)) - h, swell(p + vec2(0.0, 0.05)) - h) / 0.05;
	vec3 n = normalize(vec3(-s.x * 0.20, 1.0, -s.y * 0.20));
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	float fres = min(0.03 + 0.55 * pow(1.0 - max(dot(-d, n), 0.0), 3.0), 0.30);        // it never mirrors so much that the depth is lost
	float side = abs(fract(p.y) - 0.5) * 2.0;                                       // 0 in the middle of the channel, 1 at its walls
	vec3 c = mix(ford_color, deep_color * (0.80 + 0.55 * h), deep);
	float light = caustic(v_pos.xz * 0.42 + s * 0.02, TIME * 0.55 + 20.0);
	c += vec3(0.62, 0.86, 0.80) * light * mix(0.80, 0.012, deep);
	float foam = 0.0;
	float lace = soft(p * vec2(0.42, 1.10) + vec2(-TIME * 0.060, 0.0));
	foam += smoothstep(0.62, 0.80, lace) * (1.0 - deep) * 0.40;                                              // ripples over the stones
	foam += smoothstep(0.90, 1.0, side) * smoothstep(0.40, 0.70, lace) * 0.24 * deep;
	foam += smoothstep(0.05, 0.0, abs(state.y - 0.5) - 0.02) * smoothstep(0.40, 0.75, lace) * 0.20;          // where it shallows
	for (int i = 0; i < 16; i++) {
		if (rings[i].z >= 0.0) {
			float r = length(v_pos.xz - rings[i].xy) - rings[i].z * 0.9;
			foam += smoothstep(0.07, 0.0, abs(r)) * rings[i].w * max(0.0, 1.0 - rings[i].z * 0.7);
		}
	}
	if (barred > 0.0) {
		float w = fwidth(v_pos.x + v_pos.z) + 1e-4;
		float b = abs(fract((v_pos.x + v_pos.z) * 3.0) - 0.5) / 3.0;
		c = mix(c, vec3(0.005, 0.022, 0.060), deep * barred * (1.0 - smoothstep(0.030, 0.030 + w, b)) * 0.62);
	}
	vec3 dim = dusk_at(v_pos);
	c = mix(c, vec3(0.62, 0.76, 0.80), clamp(foam, 0.0, 1.0) * 0.70);
	float glint = smoothstep(0.60, 0.80, h) * 0.05;
	vec2 a = veil(v_pos);
	EMISSION = veiled(c * 0.42 + sky_mirror * fres * (0.7 + 0.6 * h) + spell(v_pos, n) * 0.16, v_pos, a) * dim;
	ALBEDO = (c * 0.30 + vec3(glint)) * (1.0 - a.x) * dim;                             // the sunlit half: shadows of houses stay readable on it
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(mix(0.46 + light * 0.30, 0.965, deep) + foam * 0.35 + fres * 0.4, 0.0, 1.0) * smoothstep(0.0, 0.22, v_full);
	ROUGHNESS = 1.0;
}
