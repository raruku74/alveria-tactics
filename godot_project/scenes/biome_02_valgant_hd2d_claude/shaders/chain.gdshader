shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Links of the bridge chains.
#include "air.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_nor;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 alb = vec3(0.085, 0.078, 0.074);
	float up = 0.55 + 0.45 * v_nor.y;
	ALBEDO = alb;
	EMISSION = alb * (sky_light * up * 0.8 + fire_light * 0.20 + pour_light * 0.5 * exp(-abs(v_pos.x - 12.0))) + sky_light * 0.05 * pow(up, 6.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_nor, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR * 1.7 / PI;
}
