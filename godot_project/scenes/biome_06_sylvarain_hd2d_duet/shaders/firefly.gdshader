shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 蛍火: light insects that wander in slow loops over the marsh and glow in long breaths. INSTANCE_CUSTOM = a random place and number.
uniform vec3 box_mid = vec3(11.0, 1.0, 11.0);
uniform vec3 box_size = vec3(30.0, 2.2, 22.0);
uniform float fly_k = 0.0;                   // 0 none .. 1 all of them
varying float v_a;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 p = box_mid + (vec3(r.r, r.g * r.g, r.b) - vec3(0.5, 0.35, 0.5)) * box_size;
	float t = TIME * (0.16 + 0.20 * r.a) + r.a * 60.0;
	p += vec3(sin(t * 1.3 + r.r * 20.0) * 0.8 + sin(t * 3.1) * 0.2, sin(t * 1.9 + r.b * 20.0) * 0.28, cos(t * 1.1 + r.g * 20.0) * 0.8);
	float glow = pow(max(sin(TIME * (0.45 + 0.5 * r.b) + r.r * 60.0), 0.0), 1.6);
	v_a = glow * fly_k * step(r.g * 0.97 + 0.02, fly_k);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += VERTEX.xy * mix(0.26, 0.42, r.a);
	POSITION = v_a < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = smoothstep(0.17, 0.09, r);
	float halo = pow(max(1.0 - r, 0.0), 3.0);
	ALBEDO = (vec3(0.90, 1.0, 0.42) * core * 2.2 + vec3(0.42, 0.62, 0.16) * halo * 0.55) * v_a;
}
