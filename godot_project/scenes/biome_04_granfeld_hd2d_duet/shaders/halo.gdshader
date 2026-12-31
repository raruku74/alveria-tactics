shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The glow round a lamp in the evening air. The flame itself gets its bloom in the finishing pass.
#include "air.gdshaderinc"
uniform float strength = 0.2;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.4);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 3.2) * 1.15;
	vec3 honey = mix(vec3(0.70, 1.0, 1.10), vec3(1.0), clamp(a * 2.5, 0.0, 1.0));          // the rim of the glow is the colour of the moon
	ALBEDO = lamp_light * honey * strength * (a + (bayer4(FRAGCOORD.xy) - 0.5) * 0.004);
}
