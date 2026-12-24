shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Square sparks, drops and petals locked to the world's pixel grid. INSTANCE_CUSTOM: x = size in pixels, y = solidity
// (0 = pure light), z = shape (0 square, 1 diamond, 2 streak along the fall)

varying vec4 v_info;

void vertex() {
	v_info = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec2 half_vp = VIEWPORT_SIZE * 0.5;
	vec2 p = floor(c.xy / c.w * half_vp + half_vp) - half_vp;
	vec2 size = vec2(INSTANCE_CUSTOM.x);
	if (INSTANCE_CUSTOM.z > 1.5) {
		size.y *= 3.0;
	}
	POSITION = vec4((p + (UV - 0.5) * size + mod(size, 2.0) * 0.5) / half_vp * c.w, c.z, c.w);
}

void fragment() {
	if (v_info.z > 0.5 && v_info.z < 1.5 && abs(UV.x - 0.5) + abs(UV.y - 0.5) > 0.58) {
		discard;
	}
	ALBEDO = COLOR.rgb * COLOR.a;
	ALPHA = COLOR.a * v_info.y;
}
