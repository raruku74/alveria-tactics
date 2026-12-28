shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// One dark pixel where a near thing ends in front of a far one, and a faint light one on the near side of a ledge.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float strength = 0.40;
uniform float reach = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float range(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float c = range(SCREEN_UV, INV_PROJECTION_MATRIX);
	float l = range(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = range(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = range(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = range(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float k = c * 0.0045;
	float behind = max(max(c - l, c - r), max(c - u, c - d));       // this pixel lies behind a neighbour
	float flat_ = abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c);
	float e = smoothstep(k * 1.0, k * 3.0, behind) * smoothstep(k * 0.8, k * 2.4, flat_);
	ALBEDO = vec3(1.0) - e * strength * smoothstep(58.0, 26.0, c) * vec3(1.0, 0.94, 0.84);
}
