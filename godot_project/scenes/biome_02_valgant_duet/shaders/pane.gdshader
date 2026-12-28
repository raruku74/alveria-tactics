shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;     // never over a figure

// INSTANCE_CUSTOM: kind (1 move, 2 strike, 3 announced pour), seconds since it appeared, unevenness of the ground.
#include "air.gdshaderinc"
uniform float hour = 0.0;
varying vec4 v_data;
varying vec3 v_pos;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - (0.04 + v_data.z) / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	int kind = int(v_data.x + 0.5);
	if (kind == 0) {
		discard;
	}
	float grow = clamp(v_data.y * 6.0, 0.0, 1.0);
	grow = 1.0 - (1.0 - grow) * (1.0 - grow);
	vec2 q = abs(UV - 0.5) * 2.0;
	vec2 px = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y)))) * 2.0 + 1e-5;
	float side = mix(0.3, 0.955, grow);
	if (max(q.x, q.y) > side) {
		discard;
	}
	float small = smoothstep(0.10, 0.16, px.x);                  // far away a rim of one pixel would eat the pane
	vec2 rim2 = step(vec2(side) - px * 1.02, q);
	float rim = max(rim2.x, rim2.y);
	float edge = smoothstep(0.35, 1.0, max(q.x, q.y) / side);
	float dim = mix(1.0, 0.80, hour);
	vec3 c;
	float a;
	if (kind == 1) {
		c = mix(vec3(0.020, 0.200, 0.86), vec3(0.10, 0.46, 1.0), edge);
		a = 0.50 + 0.14 * edge;
	} else if (kind == 2) {
		float bars = step(0.62, fract((UV.x + UV.y) * 3.0));
		c = mix(vec3(0.72, 0.012, 0.020), vec3(1.0, 0.13, 0.085), bars);
		a = 0.52 + 0.24 * bars;
	} else {
		float beat = 0.5 + 0.5 * sin(TIME * 9.0);
		float bars = step(0.5, fract((UV.x + UV.y) * 3.0 - TIME * 1.1));
		c = mix(vec3(0.85, 0.03, 0.01), vec3(1.0, 0.52, 0.06), bars * 0.75);
		a = 0.40 + 0.40 * beat;
		dim = 1.0;
	}
	c *= dim;
	vec3 white = vec3(0.93, 0.95, 0.98) * mix(1.0, 0.82, hour);
	c = mix(c, white, rim * mix(1.0, 0.45, small));
	a = max(a, rim * 0.94);
	ALBEDO = c;
	ALPHA = a;
}
