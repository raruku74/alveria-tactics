shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "air.gdshaderinc"
uniform vec2 size = vec2(0.4, 0.6);
uniform float seed = 0.0;
uniform float cut_y = 100.0;

void vertex() {
	vec3 r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float hide = o.y > cut_y ? 0.0 : 1.0;
	o += r * VERTEX.x * size.x * 1.7 + vec3(0.0, (VERTEX.y + 0.40) * size.y * 1.45, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + normalize(INV_VIEW_MATRIX[2].xyz) * 0.12, 1.0) * hide;
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 3.2;
	float t = TIME * (0.42 + 0.10 / size.y);
	float n = soft(vec2(UV.x * 0.16 + seed, up * 0.20 - t * 0.55 + seed * 0.3));
	float m = soft(vec2(UV.x * 0.42 - seed, up * 0.40 - t * 0.95));
	float l = soft(vec2(UV.x * 0.95 + seed * 2.0, up * 0.70 - t * 1.6));
	x += ((n - 0.5) * 2.6 + (m - 0.5) * 1.3) * up;
	float w = (0.86 - 0.86 * pow(up, 1.25)) * (0.55 + 0.95 * m) * smoothstep(0.0, 0.14, up);
	float f = (w - abs(x)) + (l - 0.5) * 0.50 * up;
	float body = smoothstep(0.0, 0.22, f);
	float k = clamp(f * 1.7 + (0.40 - up) * 0.7, 0.0, 1.2);
	vec3 c = mix(vec3(0.95, 0.075, 0.006), vec3(2.3, 0.56, 0.05), smoothstep(0.05, 0.40, k));
	c = mix(c, vec3(3.6, 1.9, 0.52), smoothstep(0.42, 0.95, k));
	ALBEDO = c * body;
	ALPHA = body * 0.55;
}
