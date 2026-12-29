shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The Tripo models of assets/props: their own colours, one array layer each, lit by the same baked light as the masonry.
#include "common.gdshaderinc"
#include "baked.gdshaderinc"
#include "cut.gdshaderinc"
uniform sampler2DArray prop_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tone = vec3(1.0);                 // the opened chest is dark
uniform float gone = 0.0;                      // the broken barricade
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_bake;
varying flat float v_layer;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_bake = CUSTOM0 * CUSTOM0 * light_scale;
	v_layer = floor(CUSTOM1.w * 255.0 + 0.5);
}

void fragment() {
	float dots = bayer4(FRAGCOORD.xy);
	if (gone > dots || (!IN_SHADOW_PASS && windowed(v_pos, CAMERA_POSITION_WORLD, dots) < 0.0)) {
		discard;
	}
	vec3 t = texture(prop_tex, vec3(UV, v_layer)).rgb;
	t = mix(t, vec3(dot(t, vec3(0.3, 0.55, 0.15))), 0.24);
	vec3 alb = t * t * (0.3 * t + 0.7) * COLOR.rgb * 2.0 * 1.15 * tone;
	vec3 lit = alb * ((v_bake.x * sky_light + v_bake.y * bounce_light) * evening + firelight(v_bake.z) + spell(v_pos, v_nor) * 1.6);
	vec2 h = veil(v_pos);
	vec3 dim = dusk_at(v_pos);
	EMISSION = veiled(lit, v_pos, h) * dim;
	ALBEDO = alb * (1.0 - h.x) * (1.0 - h.y) * dim;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR * ATTENUATION / PI;
}
