shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The glow round a lamp in dusty air. The flame itself gets its bloom in the finishing pass.
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform float strength = 0.2;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.4) * (p.y > cut_y ? 0.0 : 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.6);
	ALBEDO = lamp_light * strength * (a + (bayer4(FRAGCOORD.xy) - 0.5) * 0.004);
}
