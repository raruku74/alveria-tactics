shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Only what lies far behind the battlefield loses a little sharpness, as distant things do.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float reach = 40.0;      // distance from the camera at which it starts
uniform float width = 2.2;       // pixels at 1080 lines

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float dist(vec2 uv, mat4 inv) {
	vec4 u = inv * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r * 2.0 - 1.0, 1.0);
	return -u.z / u.w;
}

void fragment() {
	float k = smoothstep(reach, reach * 2.1, dist(SCREEN_UV, INV_PROJECTION_MATRIX));
	if (k < 0.02) {
		discard;
	}
	vec2 px = width * k * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float w = 1.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 2.39996, r = sqrt((float(i) + 0.8) / 8.0);
		vec2 uv = SCREEN_UV + vec2(cos(a), sin(a)) * r * px;
		float q = smoothstep(reach * 0.9, reach * 1.2, dist(uv, INV_PROJECTION_MATRIX));      // nothing near bleeds into the distance
		c += texture(screen_tex, uv).rgb * q;
		w += q;
	}
	ALBEDO = c / w;
	ALPHA = 1.0;
}
