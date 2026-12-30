shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 麦を焼く炎: a MultiMesh of cards, the same fire as flame.gdshader. INSTANCE_CUSTOM = random number, size, how strong it burns.
#include "air.gdshaderinc"
uniform float flame_k = 3.0;
varying vec3 v_who;

void vertex() {
	v_who = INSTANCE_CUSTOM.rgb;
	VERTEX = vec3(VERTEX.x * 0.92, VERTEX.y * 1.35, 0.0) * v_who.y * mix(0.3, 1.0, v_who.z);
}

void fragment() {
	float size = v_who.y;
	vec2 cells = floor(vec2(0.92, 1.35) * size * 54.0);
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	float h = 1.0 - uv.y;
	float x = (uv.x - 0.5) * 2.0;
	float t = floor(TIME * 14.0) / 14.0 + v_who.x * 37.0;
	float a = texture(noise_tex, vec2(uv.x * 0.30 * size + v_who.x, uv.y * 0.30 * size + t * 0.33)).r;
	float b = texture(noise_tex, vec2(uv.x * 0.80 * size - v_who.x, uv.y * 0.62 * size + t * 0.66)).r;
	x += (a - 0.5) * 1.6 * h;
	float body = 1.0 - abs(x) / (0.86 * pow(max(1.0 - h, 0.0), 0.70) * smoothstep(-0.10, 0.10, h) + 0.02);
	float v = body * 0.62 + (b - 0.46) * 2.6 - h * 0.62 + 0.24;
	if (v < 0.12 || v_who.z < 0.02) {
		discard;
	}
	vec3 c = v > 0.92 ? vec3(1.0, 0.84, 0.42) : (v > 0.58 ? vec3(1.0, 0.52, 0.11) : (v > 0.30 ? vec3(0.95, 0.24, 0.03) : vec3(0.50, 0.07, 0.012)));
	ALBEDO = c * flame_k * mix(0.8, 1.6, smoothstep(0.3, 1.0, v));
	ALPHA = 0.94 * smoothstep(0.0, 0.35, v_who.z);
}
