shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Sparks, drops, shards and petals. INSTANCE_CUSTOM: x = size in 1/270 of the picture's height, y = solidity
// (0 = pure light), z = shape (0 round, 1 shard, 2 streak along the fall)

varying vec4 v_info;

void vertex() {
	v_info = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	float s = INSTANCE_CUSTOM.x * (INSTANCE_CUSTOM.z > 0.5 ? 1.7 : 1.9) / 135.0;
	vec2 q = UV - 0.5;
	if (INSTANCE_CUSTOM.z > 0.5 && INSTANCE_CUSTOM.z < 1.5) {      // every shard tumbles in its own way
		float t = TIME * 7.0 + at.x * 5.0 + at.z * 9.0 + float(INSTANCE_ID);
		q = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * (q * vec2(1.0, 0.62 + 0.38 * sin(t * 1.7)));
	} else if (INSTANCE_CUSTOM.z > 1.5) {
		q.y *= 3.0;
	}
	POSITION = vec4(c.xy + q * s * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * c.w, c.z, c.w);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float k;
	vec3 c = COLOR.rgb;
	if (v_info.z > 0.5 && v_info.z < 1.5) {
		float d = abs(q.x) * 0.92 + abs(q.y) + q.x * q.y * 0.35;
		k = 1.0 - smoothstep(0.84, 0.98, d);
		c *= q.x + q.y * 0.6 > 0.0 ? 0.70 : 1.15;
	} else {
		float r = length(q);
		k = mix(pow(max(1.0 - r, 0.0), 1.7) * 1.5, 1.0 - smoothstep(0.62, 0.86, r), v_info.y);
		c = mix(c, vec3(1.0), (1.0 - v_info.y) * smoothstep(0.45, 0.0, r) * 0.6);
	}
	if (k <= 0.004) {
		discard;
	}
	ALBEDO = c * COLOR.a * k;
	ALPHA = clamp(COLOR.a * v_info.y * k, 0.0, 1.0);
}
