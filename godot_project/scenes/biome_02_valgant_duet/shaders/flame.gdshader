shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// A flame drawn in three steps of colour on the same pixel grid as the figures.

#include "air.gdshaderinc"
uniform vec2 size = vec2(0.4, 0.6);
uniform float seed = 0.0;

void vertex() {
	vec3 r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + r * VERTEX.x * size.x + vec3(0.0, (VERTEX.y + 0.42) * size.y * 1.24, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + normalize(INV_VIEW_MATRIX[2].xyz) * 0.12, 1.0);
}

void fragment() {
	vec2 cells = max(floor(size * 40.0), vec2(6.0));
	vec2 p = (floor(UV * cells) + 0.5) / cells;
	float up = 1.0 - p.y;
	float x = (p.x - 0.5) * 2.0;
	float n = soft(vec2(p.x * 0.10 + seed, up * 0.11 - TIME * 0.19 + seed * 0.3));
	float m = soft(vec2(p.x * 0.22 - seed, up * 0.20 - TIME * 0.33));
	x += (n - 0.5) * 2.2 * up;
	float w = (0.80 - 0.80 * pow(up, 1.35)) * (0.60 + 0.9 * m) * smoothstep(-0.02, 0.14, up);
	float f = w - abs(x);
	if (f < 0.0) {
		discard;
	}
	float k = f * 2.2 + (0.42 - up) * 0.9;
	vec3 c = k > 0.72 ? vec3(1.0, 0.80, 0.34) : (k > 0.34 ? vec3(1.0, 0.50, 0.10) : vec3(0.86, 0.17, 0.03));
	ALBEDO = c * 1.18;
}
