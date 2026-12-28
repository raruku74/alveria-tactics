shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Molten iron in the runner. UV = metres from the tap, -1..1 across; UV2.x = 0 trough, 1 basin, 2 falling slag.
// Cold: a dark crust with dull cracks under the bars. Warning: it pulses red. Flowing: it rises over the bars and runs.

#include "air.gdshaderinc"

uniform float front = 0.0;
uniform float tail = 0.0;
uniform float warn = 0.0;
varying float v_run;
varying float v_kind;
varying float v_level;
varying vec3 v_pos;

float filled(float s) {
	return clamp((front - s) * 1.6, 0.0, 1.0) * (1.0 - clamp((tail - s) * 0.8, 0.0, 1.0));
}

void vertex() {
	v_run = UV.x;
	v_kind = UV2.x;
	v_level = filled(UV.x);
	if (v_kind < 1.5) {
		VERTEX.y += mix(-0.17, v_kind > 0.5 ? 0.06 : 0.022, v_level) - 0.02 * abs(UV.y) * v_level;
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lv = filled(v_run);
	if (v_kind > 1.5 && lv < 0.15) {
		discard;
	}
	float speed = v_kind > 1.5 ? 2.6 : (v_kind > 0.5 ? 0.12 : 0.62);
	vec2 p = vec2(v_run, UV.y * 0.31);
	p = floor(p * 40.0 + 0.5) / 40.0;
	vec2 q = p - vec2(TIME * speed * smoothstep(0.0, 0.5, lv), 0.0);
	float a = soft(q * vec2(0.23, 0.62) + 0.1);
	float b = soft(q * vec2(0.75, 1.5) + vec2(0.4, TIME * 0.02));
	float skin = a * 0.62 + b * 0.38;
	float edge = smoothstep(0.55, 1.0, abs(UV.y));
	float heat = 0.5 + (skin - 0.5) * 2.4 - edge * 0.38;
	heat += 0.35 * smoothstep(0.9, 0.0, abs(front - v_run)) * step(v_run, front);        // the bright head of the stream
	vec3 c = mix(vec3(0.30, 0.035, 0.012), vec3(0.92, 0.17, 0.022), smoothstep(0.12, 0.42, heat));
	c = mix(c, vec3(1.0, 0.40, 0.055), smoothstep(0.38, 0.62, heat));
	c = mix(c, vec3(1.0, 0.70, 0.22), smoothstep(0.66, 0.92, heat));
	c *= 1.22;
	float crack = smoothstep(0.050, 0.0, abs(a - 0.50)) + 0.6 * smoothstep(0.035, 0.0, abs(b - 0.52));
	float pulse = 0.5 + 0.5 * sin(TIME * 9.0 - v_run * 1.6);
	vec3 cold = vec3(0.020, 0.013, 0.012) + vec3(0.62, 0.085, 0.015) * crack * (0.28 + 0.12 * sin(TIME * 1.3 + v_run));
	cold += (vec3(0.95, 0.12, 0.02) * (crack * 1.1 + 0.24)) * warn * (0.35 + 0.65 * pulse);
	c = mix(cold, c, smoothstep(0.05, 0.55, lv));
	ALBEDO = c;
}
