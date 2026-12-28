shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The glow round a lantern in damp evening air.
#include "air.gdshaderinc"
uniform float strength = 0.2;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.6);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.2);
	a = floor(a * 14.0 + bayer4(FRAGCOORD.xy)) / 14.0;
	ALBEDO = lamp_light * strength * a;
}
