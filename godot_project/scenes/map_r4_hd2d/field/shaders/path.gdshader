shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// The route: chevrons of light running towards the goal. UV.x = metres along, UV.y = across, COLOR.r = arrow head.

uniform float total = 1.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.45 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float head = COLOR.r;
	float run = fract(UV.x * 2.0 - y * 0.35 - TIME * 1.5);
	float chev = step(run, 0.52);
	float edge = step(0.66, y);
	vec3 c = mix(vec3(0.60, 0.92, 1.0), vec3(1.0), chev * 0.8);
	float a = head > 0.5 ? 0.96 : max(chev * 0.92, 0.26) * step(y, 0.62);
	a *= smoothstep(0.10, 0.34, UV.x);
	if (head > 0.5) {
		c = vec3(1.0);
	} else if (edge > 0.5) {
		discard;
	}
	ALBEDO = c;
	ALPHA = a;
}
