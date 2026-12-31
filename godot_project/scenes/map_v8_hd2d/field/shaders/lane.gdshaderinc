// The way of one wagon on the floor. UV.x = metres along it, UV.y = across, COLOR.r = 1 on the part it will drive next, 0 on the rest.

uniform vec3 tone = vec3(1.0, 0.75, 0.3);
uniform float faint = 1.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - LIFT / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float a;
	float ink;
	if (COLOR.r > 0.5) {
		ink = step(y, 0.62);
		float run = fract(UV.x * 1.25 - TIME * 0.7);
		ink *= 0.80 + 0.35 * smoothstep(0.72, 1.0, run);
		a = max(step(y, 0.62) * 0.92, 0.48);
	} else {
		vec2 p = vec2((fract(UV.x / 0.30) - 0.5) * 0.30, (UV.y - 0.5) * 0.20);
		float r = length(p);
		float e = fwidth(r) + 1e-4;
		ink = 1.0 - smoothstep(0.050 - e, 0.050 + e, r);
		a = max(ink * 0.88, 0.36 * (1.0 - smoothstep(0.078 - e, 0.078 + e, r)));
	}
	a *= faint * SHOWN;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.03, 0.035, 0.05), mix(tone, vec3(1.0), 0.12), clamp(ink, 0.0, 1.0));
	ALPHA = a;
}
