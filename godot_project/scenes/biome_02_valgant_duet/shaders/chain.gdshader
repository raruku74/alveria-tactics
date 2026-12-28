shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Links of the bridge chains: dark iron with the light of the place they hang in.
#include "air.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_nor;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 alb = vec3(0.105, 0.095, 0.092);
	vec4 c = vec4(0.62 + 0.3 * v_nor.y, 0.02, 0.22, 0.45 * exp(-abs(v_pos.x - 11.5)));
	ALBEDO = alb;
	EMISSION = alb * indoor(c) * 1.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_nor, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += smoothstep(-0.02, 0.8, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR * 1.6 / PI;
}
