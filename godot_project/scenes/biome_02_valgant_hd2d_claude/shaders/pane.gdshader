shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;     // never over a figure
// Tile panes. INSTANCE_CUSTOM: kind (1 move, 2 strike, 3 announced pour), seconds since it appeared, unevenness of the ground.
#include "air.gdshaderinc"
varying vec4 v_data;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - (0.05 + v_data.z) / length(v.xyz);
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
	vec2 px = fwidth(UV) * 2.0 + 1e-5;
	float side = mix(0.3, 0.945, grow);
	vec2 gap = (side - q) / px;                                 // pixels to the edge of the pane
	float inside = clamp(min(gap.x, gap.y) + 0.5, 0.0, 1.0);
	float line = max(0.036 / max(px.x, px.y), 1.15);
	float rim = 1.0 - clamp(min(gap.x, gap.y) - line + 0.5, 0.0, 1.0);
	float edge = smoothstep(0.30, 1.0, max(q.x, q.y) / side);
	float dim = mix(1.0, 0.72, hour);
	vec3 c;
	float a;
	if (kind == 1) {
		c = mix(vec3(0.015, 0.13, 0.62), vec3(0.06, 0.36, 1.0), edge);
		a = 0.40 + 0.20 * edge;
	} else if (kind == 2) {
		float w = fwidth(UV.x + UV.y) * 5.0;
		float f = abs(fract((UV.x + UV.y) * 5.0) - 0.5);
		float bars = smoothstep(0.33 - w, 0.33 + w, f) * smoothstep(0.5, 0.2, w);
		c = mix(vec3(0.60, 0.008, 0.014), vec3(1.0, 0.10, 0.07), max(bars, edge * 0.6));
		a = 0.40 + 0.18 * bars + 0.14 * edge;
	} else {
		float beat = 0.5 + 0.5 * sin(TIME * 9.0);
		float bars = smoothstep(0.42, 0.58, abs(fract((UV.x + UV.y) * 3.0 - TIME * 1.1) - 0.5) * 2.0);
		c = mix(vec3(0.85, 0.03, 0.01), vec3(1.0, 0.45, 0.05), bars * 0.75);
		a = 0.36 + 0.36 * beat;
		dim = 1.0;
	}
	c = mix(c, kind == 1 ? vec3(0.62, 0.84, 1.0) : vec3(1.0, 0.74, 0.62), rim * 0.85) * dim;
	a = max(a, rim * 0.80);
	ALBEDO = c;
	ALPHA = a * inside;
}
