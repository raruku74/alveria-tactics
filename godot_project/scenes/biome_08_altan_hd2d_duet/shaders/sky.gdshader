shader_type sky;
// The sky over the steppe for Environment.BG_SKY. No clock in here: it is drawn anew only when the hour changes, never touches the
// depth buffer and is safe on every phone. It ends at the horizon in the colour of the haze, so hills and thunderheads melt into it.
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_disable;       // 入道雲: how dense, lit from the left, from the right, from above; see tools/skin.py
uniform vec2 sky_span = vec2(150.0, 37.5);           // degrees the picture covers, round the way the camera looks
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_color = vec3(0.8, 0.7, 0.6);
uniform vec3 haze_sun = vec3(0.0);
uniform vec3 sky_mid = vec3(0.4, 0.6, 0.8);
uniform vec3 sky_top = vec3(0.1, 0.3, 0.6);
uniform vec3 sun_dir = vec3(0.57, -0.77, -0.30);      // the way the light travels
uniform vec3 disc = vec3(8.0, 7.0, 5.0);              // colour of the sun
uniform float disc_size = 0.022;                      // radius in radians
uniform vec3 shade_floor = vec3(0.02);
uniform vec3 cloud = vec3(0.0);                       // thin high clouds in the light of the hour
uniform vec3 cloud_lit = vec3(1.0);                   // thunderheads in the sun and in their own shade
uniform vec3 cloud_dim = vec3(0.5);
uniform float veil_k = 0.5;

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 c = mix(sky_mid, sky_top, smoothstep(0.10, 0.75, up));
	c = mix(haze_color, c, smoothstep(-0.02, 0.22, d.y + 0.02 * texture(noise_tex, d.xz * 0.4).r));
	float s = max(dot(d, -sun_dir), 0.0);
	c += haze_sun * (0.35 * s + 0.65 * pow(s, 6.0)) * mix(1.0, 0.45, smoothstep(0.0, 0.5, up));
	float to_right = dot(d, vec3(0.866, 0.0, 0.5)), ahead = dot(d, vec3(0.5, 0.0, -0.866));
	vec2 at = vec2(atan(to_right, ahead), asin(clamp(d.y, -1.0, 1.0))) * 57.29578;
	float thin = texture(noise_tex, vec2(at.x * 0.0052, at.y * 0.021) + 0.13).r * 0.6 + texture(noise_tex, vec2(at.x * 0.017, at.y * 0.070)).r * 0.4;
	c = mix(c, cloud, smoothstep(0.46, 0.72, thin) * smoothstep(3.0, 14.0, at.y) * veil_k);
	vec2 uv = vec2(at.x / sky_span.x + 0.5, 1.0 - (at.y + 2.0) / sky_span.y);
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		vec4 w = texture(cloud_tex, uv);
		vec2 e = min(uv, 1.0 - uv) * vec2(8.0, 12.0);
		float body = w.r * clamp(e.x, 0.0, 1.0) * clamp((1.0 - uv.y > 0.5 ? e.y : 1.0), 0.0, 1.0);
		vec3 sun = -sun_dir;
		float side = dot(sun, vec3(0.866, 0.0, 0.5)), front = dot(sun, vec3(0.5, 0.0, -0.866));        // -1 the sun stands left .. 1 right; front > 0: behind the clouds
		float lit = (side > 0.0 ? w.b : w.g) * abs(side) + w.a * max(sun.y, 0.0) * 0.9 + (w.g + w.b) * 0.30 * max(-front, 0.0);
		lit /= abs(side) + max(sun.y, 0.0) * 0.9 + 0.60 * max(-front, 0.0) + 0.05;
		vec3 heap = mix(cloud_dim, cloud_lit, smoothstep(0.22, 0.92, lit));
		heap = mix(heap, haze_color + haze_sun * pow(s, 6.0), 0.75 * smoothstep(9.0, 0.5, at.y));        // their feet stand in the haze of the plain
		c = mix(c, heap, body);
	}
	float a = acos(clamp(dot(d, -sun_dir), -1.0, 1.0));
	c += disc * (smoothstep(disc_size * 1.08, disc_size * 0.92, a) + 0.10 * exp(-a * 9.0) + 0.25 * exp(-a * 42.0));
	// far below the horizon lies the ground, so this can only show through a hair-fine crack between two stones: make it dark as a joint
	COLOR = mix(c, shade_floor * vec3(1.0, 1.2, 1.5), smoothstep(-0.07, -0.16, d.y));
}
