shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// Alveria Tactics — 1-render-pixel dark contour, like hand-drawn sprite outlines, for 3D props.
// Raw depth is linear in screen space across any plane, so a second difference is exactly zero
// on floors/walls at any angle and only fires at silhouettes.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.45;
uniform float ink_threshold = 0.035;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float inv_dist(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return 1.0 / max(-v.z / v.w, 0.001);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float c = inv_dist(SCREEN_UV, INV_PROJECTION_MATRIX);
	float h = 2.0 * c - inv_dist(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - inv_dist(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float v = 2.0 * c - inv_dist(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - inv_dist(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float e = smoothstep(ink_threshold, ink_threshold * 2.0, max(h, v) / c);
	ALBEDO = mix(vec3(1.0), vec3(0.30, 0.26, 0.42), e * ink_strength);
}
