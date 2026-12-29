shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_opaque;
// Falling leaves and sparks. INSTANCE_CUSTOM = phase, kind (0 leaf, 1 spark), size, hue.
#include "common.gdshaderinc"
varying vec3 v_col;
varying float v_kind;
varying float v_turn;

void vertex() {
	float ph = INSTANCE_CUSTOM.r;
	v_kind = INSTANCE_CUSTOM.g;
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.b;
	float spin = 0.0;
	if (v_kind < 0.5) {
		float a = fract(ph + TIME * 0.055 * (0.8 + 0.4 * INSTANCE_CUSTOM.a));
		c += vec3(5.5 * a + 0.35 * sin(a * 31.0 + ph * 50.0), -5.6 * a, -2.2 * a + 0.30 * cos(a * 26.0 + ph * 40.0));
		spin = a * 40.0 + ph * 20.0;
		v_col = mix(vec3(0.52, 0.17, 0.03), vec3(0.72, 0.42, 0.06), INSTANCE_CUSTOM.a) * evening * dusk;
		s *= 0.055 * smoothstep(0.0, 0.06, a) * smoothstep(1.0, 0.92, a);
	} else {
		float a = fract(ph + TIME * 0.55 * (0.7 + 0.6 * INSTANCE_CUSTOM.a));
		c += vec3(0.30 * a + 0.10 * sin(a * 9.0 + ph * 40.0), 1.3 * a, -0.1 * a + 0.08 * cos(a * 11.0 + ph * 30.0));
		v_col = vec3(2.4, 0.85, 0.20) * (1.0 - a);
		s *= 0.018 * (1.0 - a * 0.6);
	}
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v_turn = cos(spin);
	float an = spin * 0.4;
	v.xy += mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * (VERTEX.xy * vec2(s, s * mix(1.0, 0.35 + 0.65 * abs(v_turn), 1.0 - v_kind)));
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	if (v_kind < 0.5 ? abs(q.y) > 0.62 * (1.0 - q.x * q.x) : dot(q, q) > 1.0) {
		discard;
	}
	ALBEDO = v_col * (v_kind < 0.5 ? 0.72 + 0.4 * v_turn : 1.0);
}
