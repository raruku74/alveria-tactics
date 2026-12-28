shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The bloom of a fire in sooty air.
#include "air.gdshaderinc"
uniform float strength = 0.2;
uniform float pour_share = 0.0;
uniform float heat = 0.0;

void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.0) + vec3(0.0, 0.0, 0.8);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.2);
	a = floor(a * 14.0 + bayer4(FRAGCOORD.xy)) / 14.0;
	ALBEDO = (fire_light * (1.0 + heat * 0.8) + pour_light * pour_share) * strength * a;
}
