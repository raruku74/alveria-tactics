shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Heavy cloud over the empire; seen only when the camera looks up.
#include "air.gdshaderinc"
uniform vec3 sky_top = vec3(0.2);
uniform vec3 sky_edge = vec3(0.4);
varying vec3 v_dir;

void vertex() {
	v_dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 390.0, 1.0);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float y = max(d.y, 0.0);
	vec2 p = d.xz / (y + 0.16);
	float a = soft(p * 0.060 + vec2(TIME * 0.0012, 0.0));
	float b = soft(p * 0.17 + vec2(TIME * 0.0020, 0.1) + a * 0.12);
	float c = a * 0.6 + b * 0.4;
	vec3 s = mix(sky_edge, sky_top, smoothstep(0.0, 0.55, y));
	s *= mix(0.62, 1.45, smoothstep(0.30, 0.70, c));
	s = mix(haze_color + haze_glow * smoothstep(0.2, 1.0, dot(normalize(vec3(d.x, 0.0, d.z)), vec3(0.85, 0.0, -0.52))) * 0.8, s, smoothstep(0.0, 0.22, y));
	ALBEDO = s;
}
