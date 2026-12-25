shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Where feet meet the ground: a tight dark core and a wide soft shade.
uniform vec3 shade_floor = vec3(0.1);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float wide = pow(max(1.0 - r, 0.0), 1.4);
	float core = smoothstep(0.52, 0.10, length(p * vec2(1.0, 1.25)));
	ALBEDO = shade_floor;
	ALPHA = clamp(wide * 0.62 + core * 0.46, 0.0, 0.88);
}
