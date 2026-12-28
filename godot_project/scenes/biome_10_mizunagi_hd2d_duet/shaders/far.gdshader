shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// Writes into the alpha of the picture how far away a pixel is: 1 on the board, falling to 0 out at sea. finish.gdshader blurs by it.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float blur_from = 40.0;
uniform float blur_len = 30.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z * 2.0 - 1.0, 1.0);
	float d = length(v.xyz / v.w);
	ALBEDO = vec3(1.0);
	ALPHA = 1.0 - clamp((d - blur_from) / blur_len, 0.0, 1.0);
}
