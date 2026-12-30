shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_add;
// Dust in the morning sun, slow and faint. INSTANCE_CUSTOM = phase, -, size, speed.
#include "common.gdshaderinc"
varying float v_k;

void vertex() {
	float a = fract(INSTANCE_CUSTOM.r + TIME * 0.035 * (0.7 + 0.6 * INSTANCE_CUSTOM.a));
	float ph = INSTANCE_CUSTOM.r * 40.0;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(-2.6 * a + 0.25 * sin(a * 9.0 + ph), 0.25 * sin(a * 6.0 + ph * 1.7), -0.8 * a + 0.2 * cos(a * 8.0 + ph));
	v_k = smoothstep(0.0, 0.2, a) * smoothstep(1.0, 0.8, a) * (0.55 + 0.45 * sin(TIME * 1.3 + ph));
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xy += VERTEX.xy * 0.040 * INSTANCE_CUSTOM.b;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	ALBEDO = vec3(0.30, 0.26, 0.18) * smoothstep(1.0, 0.1, r) * v_k * dusk;
}
