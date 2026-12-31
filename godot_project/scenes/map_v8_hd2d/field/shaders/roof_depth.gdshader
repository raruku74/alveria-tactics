shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

// Lays down the depth of an open house and nothing else, after everything that is seen through it and right before its film.

#include "roof.gdshaderinc"
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (roof_share(v_pos) <= 0.0) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
