shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// The dark outline of a wagon behind a house: the same body a hand wider, drawn after its shape and only beside it.

uniform float loud = 0.0;
uniform float wide = 0.045;

void vertex() {
	VERTEX += NORMAL * wide;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {
		discard;
	}
	ALBEDO = vec3(0.004, 0.006, 0.018);
	ALPHA = 0.94 * loud;
}
