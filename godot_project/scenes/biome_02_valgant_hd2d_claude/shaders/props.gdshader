shader_type spatial;
render_mode ambient_light_disabled;
// The Tripo models of the project: their own colours, one array layer each, lit by the same baked light as the masonry.
#include "air.gdshaderinc"
uniform sampler2DArray prop_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_pos;
varying vec4 v_bake;
varying flat float v_layer;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_bake = CUSTOM0 * CUSTOM0 * light_scale;
	v_layer = floor(CUSTOM1.w * 255.0 + 0.5);
}

void fragment() {
	vec3 t = texture(prop_tex, vec3(UV, v_layer)).rgb;
	t = mix(t, vec3(dot(t, vec3(0.3, 0.55, 0.15))), 0.44);
	vec3 alb = t * t * (0.3 * t + 0.7) * COLOR.rgb * 2.0 * 1.10;
	vec3 warm = v_bake.z * fire_light + v_bake.w * pour_light;
	warm /= 1.0 + 0.16 * max(warm.r, warm.g);
	vec3 lit = alb * (v_bake.x * sky_light + v_bake.y * bounce_light + warm);
	vec2 h = air(v_pos);
	EMISSION = haze(lit, v_pos);
	ALBEDO = alb * (1.0 - h.x) * (1.0 - h.y);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR * ATTENUATION * drift(v_pos) / PI;
}
