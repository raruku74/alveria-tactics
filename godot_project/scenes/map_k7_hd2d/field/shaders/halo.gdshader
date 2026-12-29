shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Lit air round a fire.
uniform vec3 fire_light = vec3(1.0, 0.40, 0.12);
uniform vec3 dusk = vec3(1.0);
uniform float strength = 0.2;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.8);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.4);
	a += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5) - 0.5) * 0.02 * step(0.002, a);
	ALBEDO = max(fire_light * strength * a, vec3(0.0)) * mix(vec3(1.0), dusk, 0.5);
}
