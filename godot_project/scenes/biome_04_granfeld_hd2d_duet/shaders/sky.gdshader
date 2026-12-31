shader_type sky;
// The sky over the range for Environment.BG_SKY. No clock in here: it is drawn anew only when the hour changes, never touches the
// depth buffer and is safe on every phone. It ends at the horizon in the colour of the haze, so peaks and clouds melt into it.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_color = vec3(0.8, 0.7, 0.6);
uniform vec3 haze_sun = vec3(0.0);
uniform vec3 sky_mid = vec3(0.4, 0.6, 0.8);
uniform vec3 sky_top = vec3(0.1, 0.3, 0.6);
uniform vec3 sun_dir = vec3(0.57, -0.77, -0.30);      // the way the light travels
uniform vec3 disc = vec3(8.0, 7.0, 5.0);              // colour of the sun
uniform float disc_size = 0.022;                      // radius in radians
uniform vec3 shade_floor = vec3(0.02);
uniform vec3 cloud = vec3(0.0);                       // fair-weather clouds in the light of the hour
uniform float cloud_k = 0.6;

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 c = mix(sky_mid, sky_top, smoothstep(0.10, 0.75, up));
	c = mix(haze_color, c, smoothstep(-0.02, 0.22, d.y + 0.02 * texture(noise_tex, d.xz * 0.4).r));
	float s = max(dot(d, -sun_dir), 0.0);
	c += haze_sun * (0.35 * s + 0.65 * pow(s, 6.0)) * mix(1.0, 0.45, smoothstep(0.0, 0.5, up));
	vec2 at = vec2(atan(d.x, -d.z), up);
	float puff = texture(noise_tex, vec2(at.x * 0.42, up * 2.1)).r * 0.55 + texture(noise_tex, vec2(at.x * 1.15 + 0.4, up * 4.6)).r * 0.30 + texture(noise_tex, vec2(at.x * 2.9, up * 9.0) + 0.2).r * 0.15;
	float bank = smoothstep(0.02, 0.10, up) * smoothstep(0.75, 0.30, up);
	float body = smoothstep(0.515, 0.600, puff) * bank * cloud_k;                 // white heaps, darker underneath
	float under = smoothstep(0.50, 0.62, texture(noise_tex, vec2(at.x * 0.42, up * 2.1 + 0.035)).r * 0.7 + puff * 0.3);
	c = mix(c, cloud * mix(1.0, 0.70, under), body);
	float a = acos(clamp(dot(d, -sun_dir), -1.0, 1.0));
	c += disc * (smoothstep(disc_size * 1.08, disc_size * 0.92, a) + 0.10 * exp(-a * 9.0) + 0.25 * exp(-a * 42.0));
	// far below the horizon lies the ground, so this can only show through a hair-fine crack between two stones: make it dark as a joint
	COLOR = mix(c, shade_floor * vec3(1.0, 1.2, 1.5), smoothstep(-0.07, -0.16, d.y));
}
