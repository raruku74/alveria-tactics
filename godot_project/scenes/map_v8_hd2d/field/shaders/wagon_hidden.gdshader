shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// The shape of a wagon behind a house, in its own colour. Every pixel is drawn once: the stencil closes it.

uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 0.6);

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {
		discard;
	}
	float rim = 1.0 - clamp(abs(dot(normalize(VIEW), normalize(NORMAL))), 0.0, 1.0);
	ALBEDO = tone.rgb * mix(0.40, 1.1, smoothstep(0.35, 0.85, rim));
	ALPHA = tone.a * mix(0.62, 1.0, smoothstep(0.35, 0.85, rim));
}
