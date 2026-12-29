shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Soft contact shade under a unit, round and without an edge.

uniform float strength = 0.62;
uniform vec3 tone = vec3(0.012, 0.022, 0.040);

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = tone;
	ALPHA = strength * pow(max(1.0 - r * r, 0.0), 1.3);
}
