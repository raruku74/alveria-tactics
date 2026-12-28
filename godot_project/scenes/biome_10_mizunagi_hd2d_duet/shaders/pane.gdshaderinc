// INSTANCE_CUSTOM: kind (0 none, 1 move, 2 strike, 3 a way that is under water now), seconds since it appeared, unevenness of the
// ground, waves (0 none, 1 quiet: sinks when the tide rises next, 2 loud: sinks now).
#include "air.gdshaderinc"
uniform float hour = 0.0;
uniform float exposure = 1.0;
varying vec4 v_data;
varying vec3 v_pos;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = max(v_pos.y, level + 0.02);                        // under water a mark floats on the surface
	vec4 v = VIEW_MATRIX * vec4(v_pos, 1.0);
	v.xyz *= 1.0 - (0.05 + v_data.z) / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

float line(float d, float half_width, float w) {                     // a line with soft edges, never thinner than a pixel
	float h = max(half_width, w * 0.55);
	return 1.0 - smoothstep(h - w * 0.5, h + w * 0.5, abs(d));
}

void fragment() {
	int kind = int(v_data.x + 0.5);
	int waves = int(v_data.w + 0.5);
	if (kind == 0 && waves == 0) {
		discard;
	}
	float grow = clamp(v_data.y * 5.0, 0.0, 1.0);
	grow = 1.0 - (1.0 - grow) * (1.0 - grow);
	vec2 q = abs(UV - 0.5) * 2.0;
	vec2 px = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y)))) * 2.0 + 1e-5;
	float late = smoothstep(0.5, 1.0, hour);
	vec3 white = vec3(0.86, 0.92, 1.0) * mix(1.0, 0.70, late);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (kind == 1 || kind == 2) {
		float side = mix(0.3, 0.955, grow);
		vec2 in2 = vec2(side) - q;
		float body = min(smoothstep(0.0, px.x, in2.x), smoothstep(0.0, px.y, in2.y));
		if (body > 0.0) {
			float rim = max(line(in2.x - 0.020, 0.018, px.x), line(in2.y - 0.020, 0.018, px.y));
			float edge = smoothstep(0.30, 1.0, max(q.x, q.y) / side);
			if (kind == 1) {
				c = mix(vec3(0.006, 0.055, 0.62), vec3(0.030, 0.250, 1.0), edge);
				a = 0.36 + 0.24 * edge;
			} else {
				float w = fwidth(UV.x + UV.y) * 4.0;
				float s = abs(fract((UV.x + UV.y) * 4.0) - 0.5) * 2.0;
				float bars = smoothstep(0.55 - w, 0.55 + w, s);
				c = mix(vec3(0.36, 0.002, 0.006), vec3(1.0, 0.045, 0.024), bars);
				a = 0.42 + 0.24 * bars;
			}
			c = mix(c * mix(1.0, 0.70, late), white, rim);
			a = max(a, rim * 0.95) * body;
		}
	} else if (kind == 3) {                                       // closed by the sea: a dark tile with a thin rim and a small cross
		vec2 in2 = vec2(0.955) - q;
		float body = min(smoothstep(0.0, px.x, in2.x), smoothstep(0.0, px.y, in2.y));
		if (body > 0.0) {
			float rim = max(line(in2.x - 0.016, 0.012, px.x), line(in2.y - 0.016, 0.012, px.y));
			vec2 u = UV - 0.5;
			float cross_ = line(min(abs(u.x - u.y), abs(u.x + u.y)), 0.020, max(px.x, px.y) * 0.7) * step(max(q.x, q.y), 0.30);
			c = mix(vec3(0.002, 0.010, 0.030), white, max(rim * 0.8, cross_));
			a = max(0.30, max(rim * 0.44, cross_ * 0.85)) * grow * body;
		}
	}
	if (waves > 0) {                                              // two crests across a tile; they run on from tile to tile
		float loud = waves == 2 ? 0.62 + 0.38 * sin(TIME * 8.0) : 0.0;
		float y = v_pos.z + 0.060 * sin(v_pos.x * 12.566 + TIME * 1.6);
		float s = (fract(y * 2.0 + 0.25) - 0.5) * 0.5;
		// Quiet ones are short brush strokes, two rows to a tile and set apart like tiles in a wall; loud ones are unbroken.
		float along = v_pos.x + 0.5 * mod(floor(y * 2.0 + 0.25), 2.0) + 0.02 * TIME;
		float brush = waves == 2 || kind > 0 ? 1.0 : smoothstep(0.10, 0.80, sin(fract(along) * 3.14159));
		float w = line(s, (waves == 2 || kind > 0 ? 0.018 : 0.012) * brush, px.y * 0.5) * smoothstep(0.0, 0.35, brush);
		float under = line(s - 0.040, 0.026, px.y * 0.5) * (waves == 2 || kind > 0 ? 1.0 : 0.7 * brush);
		vec3 wc = mix(vec3(0.002, 0.030, 0.080), mix(vec3(0.42, 0.80, 0.92), white, max(loud, kind > 0 ? 0.8 : 0.0)), w);
		float wa = mix(under * 0.30, kind > 0 ? 0.90 : mix(0.50, 0.30, late) * mix(1.0, 0.75, smoothstep(0.012, 0.020, px.y)), w);
		if (waves == 2) {
			wa = max(mix(kind > 0 ? 0.0 : 0.12 + 0.26 * loud, 0.96, w), under * 0.45);
			wc = mix(wc, vec3(0.010, 0.34, 0.80), 1.0 - max(w, under));
		}
		c = mix(c * a, wc, wa) / max(mix(a, 1.0, wa), 0.01);
		a = mix(a, 1.0, wa);
	}
#ifdef HIDDEN
	a *= 0.30;
#endif
	if (a < 0.01) {
		discard;
	}
	ALBEDO = c / exposure;
	ALPHA = a;
}
