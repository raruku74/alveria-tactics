shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec2 strip; // frame, count
uniform bool mirrored;
uniform vec3 tint : source_color = vec3(1.0);
uniform float flash;
uniform float flap; // metres, zero bypasses deformation
uniform bool far_wing;
uniform vec2 saddle;
uniform bool seat;
uniform sampler2D boots : source_color, filter_nearest, repeat_disable;
uniform float waist;
uniform bool axe_release;
uniform bool thrust;

void vertex() {
	if (flap != 0.0) {
		vec2 p = vec2(mirrored ? 1.0 - UV.x : UV.x, UV.y) * vec2(144.0,96.0);
		// Pin the saddle, neck and legs. Only the outer flight feathers fan out.
		float rear = smoothstep(12.0,54.0,saddle.x-p.x) * (1.0-smoothstep(29.0,59.0,p.y));
		float front = far_wing ? smoothstep(38.0,61.0,p.x-saddle.x) * (1.0-smoothstep(35.0,68.0,p.y)) : 0.0;
		VERTEX.y += flap * (rear + front*0.83);
		VERTEX.x += (mirrored ? -1.0 : 1.0) * flap * (front-rear) * 0.15;
	}
}

void fragment() {
	vec2 uv = vec2(mirrored ? 1.0-UV.x : UV.x, UV.y);
	vec4 alb = texture(atlas, vec2((uv.x + strip.x) / strip.y, uv.y));
	if (seat) {
		// Keep the near leg only. Bend the knee forward and fold the shin
		// back towards the stirrup, always using the rider's own boot.
		vec2 px = floor(uv * 64.0);
		// Hand the blade off to the 3D strike instead of showing two weapons.
		if (axe_release && (px.y < 9.0 || (px.y < 16.0 && px.x < 20.0))) { discard; }
		if (thrust && px.x > 44.0) { discard; }
		float h = px.y - 39.0;
		if (h > 0.0) {
			float knee = min(h * 0.72, 6.0) - max(0.0, h - 9.0) * 0.32;
			float dx = px.x - waist - floor(knee);
			if (dx < -4.0 || dx > 4.0 || h > 17.0) { discard; }
			alb = texture(boots, vec2((28.5+dx)/256.0, (40.5+floor(h*1.15))/64.0));
		}
	}
	if (alb.a < 0.5) { discard; }
	ALBEDO = mix(alb.rgb * tint, vec3(1.0), flash);
}
