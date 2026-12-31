shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;   // never paints over a unit

// A tile that can be reached but lies behind a house: only its contour, thin and quiet, seen through the wall. INSTANCE_CUSTOM.x = kind (tiles.gd).

uniform vec3 tone[8];
uniform float shown = 1.0;
varying flat float v_kind;

void vertex() {
	v_kind = INSTANCE_CUSTOM.x;
	if (v_kind < 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float d = max(q.x, q.y);
	float w = max(0.050, fwidth(d) * 1.6);
	float line = step(d, 0.90) * step(0.90 - w, d);
	float corner = step(0.52, min(q.x, q.y));
	vec3 c = mix(tone[int(v_kind + 0.5)], vec3(1.0), 0.45);
	float a = (line * mix(0.55, 0.92, corner) + step(d, 0.90) * 0.07) * shown;
	if (v_kind < 0.5 || a < 0.01) {
		discard;
	}
	ALBEDO = c;
	ALPHA = a;
}
