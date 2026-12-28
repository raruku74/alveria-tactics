shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;     // never over a figure

// INSTANCE_CUSTOM: kind (0 none, 1 move, 2 strike, 3 a way that is under water now), seconds since it appeared, unevenness of the
// ground, waves (0 none, 1 quiet: sinks when the tide rises next, 2 loud: sinks now).
#include "air.gdshaderinc"
uniform float hour = 0.0;
varying vec4 v_data;
varying vec3 v_pos;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = max(v_pos.y, level + 0.015);                       // under water a mark floats on the surface
	vec4 v = VIEW_MATRIX * vec4(v_pos, 1.0);
	v.xyz *= 1.0 - (0.04 + v_data.z) / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

// Two crests across a tile; they run on from tile to tile.
float crest(vec2 p, float thick, float speed) {
	float y = p.y + 0.060 * sin(p.x * 12.566 + TIME * speed);
	return step(abs(fract(y * 2.0 + 0.25) - 0.5), thick * 2.0);
}

void fragment() {
	int kind = int(v_data.x + 0.5);
	int waves = int(v_data.w + 0.5);
	if (kind == 0 && waves == 0) {
		discard;
	}
	float grow = clamp(v_data.y * 6.0, 0.0, 1.0);
	grow = 1.0 - (1.0 - grow) * (1.0 - grow);
	vec2 q = abs(UV - 0.5) * 2.0;
	vec2 px = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y)))) * 2.0 + 1e-5;
	float small = smoothstep(0.10, 0.16, px.x);                  // far away a rim of one pixel would eat the pane
	float late = smoothstep(0.5, 1.0, hour);
	float dim = mix(1.0, 0.80, late);
	vec3 white = vec3(0.93, 0.95, 0.98) * mix(1.0, 0.82, late);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (kind == 1 || kind == 2) {
		float side = mix(0.3, 0.955, grow);
		if (max(q.x, q.y) <= side) {
			vec2 rim2 = step(vec2(side) - px * 1.02, q);
			float rim = max(rim2.x, rim2.y);
			float edge = smoothstep(0.35, 1.0, max(q.x, q.y) / side);
			if (kind == 1) {
				c = mix(vec3(0.020, 0.200, 0.86), vec3(0.10, 0.46, 1.0), edge);
				a = 0.50 + 0.14 * edge;
			} else {
				float bars = step(0.62, fract((UV.x + UV.y) * 3.0));
				c = mix(vec3(0.62, 0.008, 0.016), vec3(1.0, 0.15, 0.095), bars);
				a = 0.56 + 0.22 * bars;
			}
			c = mix(c * dim, white, rim * mix(1.0, 0.45, small));
			a = max(a, rim * 0.94);
		}
	} else if (kind == 3) {                                       // closed by the sea: a dark tile with a thin rim and a small cross
		if (max(q.x, q.y) <= 0.955) {
			vec2 rim2 = step(vec2(0.955) - px * 1.02, q);
			float rim = max(rim2.x, rim2.y);
			vec2 u = UV - 0.5;
			float cross_ = step(min(abs(u.x - u.y), abs(u.x + u.y)), max(0.030, max(px.x, px.y) * 0.42)) * step(max(q.x, q.y), mix(0.30, 0.40, small));
			c = mix(vec3(0.010, 0.050, 0.110), white * dim, max(rim * 0.8, cross_));
			a = max(0.30, max(rim * mix(0.46, 0.26, small), cross_ * 0.86)) * grow;
		}
	}
	if (waves > 0) {
		float loud = waves == 2 ? 0.62 + 0.38 * sin(TIME * 8.0) : 0.0;
		float t = max(0.020, px.y * 0.36);
		float w = crest(v_pos.xz, t, 1.6);
		float under = crest(v_pos.xz - vec2(0.0, t * 1.9), t, 1.6);
		vec3 wc = mix(vec3(0.03, 0.16, 0.30), mix(vec3(0.62, 0.88, 0.94), white, max(loud, kind > 0 ? 0.8 : 0.0)), w) * dim;
		float wa = mix(under * 0.22, (kind > 0 ? 0.80 : 0.40) * mix(1.0, 0.55, small), w);
		if (waves == 2) {
			wa = max(mix(kind > 0 ? 0.0 : 0.12 + 0.24 * loud, 0.95, w), under * 0.45);
			wc = mix(wc, vec3(0.10, 0.62, 0.90) * dim, 1.0 - max(w, under));
		}
		c = mix(c * a, wc, wa) / max(mix(a, 1.0, wa), 0.01);
		a = mix(a, 1.0, wa);
	}
	if (a < 0.01) {
		discard;
	}
	ALBEDO = c;
	ALPHA = a;
}
