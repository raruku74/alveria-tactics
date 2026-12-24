shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Tile cursor: four gold brackets that breathe, and a thin lozenge of light underfoot.

uniform vec3 tone = vec3(1.0, 0.86, 0.46);
uniform float bias = 0.05;
uniform float locked = 0.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - bias / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float px = fwidth(q.x) + 1e-5;
	float py = fwidth(q.y) + 1e-5;
	float s = mix(0.90 + 0.05 * sin(TIME * 5.0), 0.86, locked);
	float d = max(q.x, q.y);
	float in_box = step(d, s);
	float ring = in_box * max(step(s - px * 2.4, q.x), step(s - py * 2.4, q.y));
	float corner = step(s - 0.42, q.x) * step(s - 0.42, q.y);
	float halo = in_box * smoothstep(0.55, 1.0, d) * 0.30;
	float k = max(ring * corner, ring * 0.28 * locked);
	ALBEDO = mix(tone, vec3(1.0, 0.98, 0.90), k * 0.6);
	ALPHA = max(k, halo);
	if (ALPHA < 0.02) {
		discard;
	}
}
