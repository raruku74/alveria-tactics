shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Lit air round a fire.
#include "air.gdshaderinc"
uniform float strength = 0.2;
uniform float pour_share = 0.0;
uniform float heat = 0.0;
uniform float cut_y = 100.0;

void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xyz += vec3(VERTEX.xy, 0.0) + vec3(0.0, 0.0, 0.8);
	POSITION = PROJECTION_MATRIX * v * (c.y > cut_y ? 0.0 : 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.4);
	a += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5) - 0.5) * 0.02 * step(0.002, a);
	ALBEDO = max((fire_light * (1.0 + heat * 0.8) + pour_light * pour_share) * strength * a, vec3(0.0));
}
