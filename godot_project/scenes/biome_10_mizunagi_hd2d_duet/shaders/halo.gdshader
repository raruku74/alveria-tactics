shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The glow round a lantern in damp evening air. The flame itself gets its bloom in the finishing pass.
#include "air.gdshaderinc"
uniform float strength = 0.2;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.5);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.6);
	ALBEDO = lamp_light * strength * (a + (bayer4(FRAGCOORD.xy) - 0.5) * 0.004) * 50.0;
	ALPHA = 0.02;                                                                // adds light, but hardly touches the alpha that far.gdshader needs
}
