shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Molten iron in the runner. UV = metres from the tap, -1..1 across; UV2.x = 0 trough, 1 basin, 2 falling stream.
// Cold: a dark crust with dull cracks. Warning: it pulses. Flowing: it rises and runs, brightest at the head.
#include "air.gdshaderinc"
uniform float front = 0.0;
uniform float tail = 0.0;
uniform float warn = 0.0;
varying float v_run;
varying float v_kind;
varying vec3 v_pos;

float filled(float s) { return clamp((front - s) * 1.6, 0.0, 1.0) * (1.0 - clamp((tail - s) * 0.8, 0.0, 1.0)); }

void vertex() {
	v_run = UV.x;
	v_kind = UV2.x;
	if (v_kind < 1.5) {
		VERTEX.y += mix(-0.045, 0.035, filled(UV.x));
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lv = filled(v_run);
	if (v_kind > 1.5 && lv < 0.15) {
		discard;
	}
	float speed = v_kind > 1.5 ? 2.8 : 0.72;
	vec2 q = vec2(v_run * (v_kind > 1.5 ? 0.45 : 1.0), UV.y * 0.30) - vec2(TIME * speed * smoothstep(0.0, 0.5, lv), 0.0);
	float w = soft(q * vec2(0.35, 0.9)) - 0.5;
	float a = soft(q * vec2(0.42, 1.1) + 0.1 + w * 0.10);
	float b = soft(q * vec2(1.25, 2.6) + vec2(0.4, TIME * 0.02) + w * 0.12);
	float skin = a * 0.6 + b * 0.4;
	float edge = smoothstep(0.45, 1.0, abs(UV.y));
	float heat = 0.56 + (skin - 0.5) * 2.6 - edge * 0.45 + 0.4 * smoothstep(1.0, 0.0, abs(front - v_run)) * step(v_run, front);
	vec3 c = mix(vec3(0.24, 0.018, 0.006), vec3(1.3, 0.16, 0.014), smoothstep(0.08, 0.40, heat));
	c = mix(c, vec3(2.5, 0.68, 0.075), smoothstep(0.36, 0.64, heat));
	c = mix(c, vec3(4.2, 2.1, 0.62), smoothstep(0.66, 0.98, heat));
	float crack = smoothstep(0.045, 0.0, abs(a - 0.50)) + 0.6 * smoothstep(0.030, 0.0, abs(b - 0.50));
	float pulse = 0.5 + 0.5 * sin(TIME * 9.0 - v_run * 1.6);
	vec3 cold = vec3(0.016, 0.011, 0.010) * (0.6 + a) + vec3(0.85, 0.085, 0.010) * crack * (0.30 + 0.14 * sin(TIME * 1.3 + v_run)) * (1.0 - edge * 0.7);
	cold += vec3(1.7, 0.18, 0.02) * (crack * 1.1 + 0.2) * warn * (0.35 + 0.65 * pulse);
	ALBEDO = mix(cold, c, smoothstep(0.05, 0.55, lv));
}
