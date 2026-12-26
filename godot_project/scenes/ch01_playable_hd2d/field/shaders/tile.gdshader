shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;   // never paints over a unit

// Glass panes laid on the board: reach, threat, healing, danger and the boss's announced blow.
// INSTANCE_CUSTOM: x = kind, y = seconds since it appeared, z = danger hatch, w = unevenness of the ground (stairs, rubble)

uniform vec3 tone[8];
uniform float shown = 1.0;
varying vec4 v_data;
varying vec3 v_world;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - (0.03 + 0.42 * v_data.w) / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	int kind = int(v_data.x + 0.5);
	float grow = clamp(v_data.y * 5.0, 0.0, 1.0);
	grow = 1.0 - (1.0 - grow) * (1.0 - grow);
	vec2 q = abs(UV - 0.5) * 2.0;
	float half_side = mix(0.30, 0.93, grow);
	float d = max(q.x, q.y);
	float px = fwidth(d) + 1e-5;
	float inside = step(d, half_side);
	float rim = inside * step(half_side - 0.045, d);
	float cut = step(1.62, q.x / half_side + q.y / half_side);      // corners are cut like panes in lead
	float bevel = step(1.62 - 0.055, (q.x + q.y) / half_side) * inside;
	vec3 c = tone[kind];
	float sheen = smoothstep(0.93, 1.0, sin((v_world.x - v_world.z) * 1.1 + v_world.x * 0.35 - TIME * 1.6) * 0.5 + 0.5);
	float glow = smoothstep(0.35, 1.0, d / half_side);
	float a = 0.0;
	vec3 col = c;
	if (kind > 0) {
		a = (0.24 + 0.26 * glow * glow + 0.22 * sheen) * inside;
		col = c * (0.85 + 0.5 * glow) + sheen * 0.35;
		if (kind == 2) {     // a warm pane on warm stone needs more body than a cool one
			a = (0.40 + 0.26 * glow * glow + 0.20 * sheen) * inside;
			col = mix(vec3(1.0, 0.30, 0.06), vec3(1.0, 0.56, 0.18), glow) + sheen * 0.30;
		}
		if (kind == 5) {     // the announced blow: burning, urgent
			float beat = 0.5 + 0.5 * sin(TIME * 7.0);
			float bars = step(0.5, fract((UV.x + UV.y) * 3.0 - TIME * 0.9));
			a = (0.34 + 0.18 * bars + 0.16 * beat) * inside;
			col = mix(c, vec3(1.0, 0.62, 0.16), bars * 0.55 + 0.25 * beat);
		}
		float line = max(rim, bevel);
		col = mix(col, mix(c, vec3(1.0), 0.62) * 1.25, line);
		a = max(a, line * 0.95);
		a *= 1.0 - cut;
	}
	if (v_data.z > 0.5) {    // somebody could strike here
		float h = step(0.72, fract((UV.x - UV.y) * 3.0 + 0.1)) * step(d, 0.90);
		float e = step(d, 0.90) * step(0.90 - 0.035, d);
		float k = max(max(h * 0.62, e * 0.95), 0.20 * step(d, 0.90)) * (kind == 0 ? 1.0 : 0.70);
		col = mix(col, vec3(1.0, 0.16, 0.24) * (1.0 + 0.35 * e), kind == 0 ? 1.0 : k);
		a = max(a, k * 0.90);
	}
	if (a * shown < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a * shown;
}
