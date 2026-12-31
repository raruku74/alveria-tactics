shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// What is left to see of an open house: its own roof and walls, half there. Nobody is painted over, because figures have written the stencil
// before; roof_depth.gdshader has laid down the depth, so only the foremost tile of every pixel is drawn.

#include "common.gdshaderinc"
#include "baked.gdshaderinc"
#include "roof.gdshaderinc"
uniform sampler2DArray skin_a : filter_linear_mipmap, repeat_enable;
uniform float film = 0.36;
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
	float s = roof_share(v_pos);
	if (s <= 0.0) {
		discard;
	}
	vec3 a = texture(skin_a, vec3(UV * 0.25, min(v_layer, 15.0))).rgb;
	vec3 tint = COLOR.rgb * 2.0;
	vec3 alb = a * a * (0.30 * a + 0.70) * tint * tint * 0.92;
	vec3 lit = alb * ((v_bake.x * sky_light + v_bake.y * bounce_light) * evening + max(dot(normalize(v_nor), -sun_dir), 0.0) * vec3(1.6, 1.25, 0.9));
	ALBEDO = lit * dusk;
	ALPHA = film * s;
}
