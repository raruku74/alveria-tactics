shader_type sky;
// The sky over the snow country for Environment.BG_SKY. No clock in here: it is drawn anew only when the hour changes, never touches the
// depth buffer and is safe on every phone. It ends at the horizon in the colour of the haze, so far hills melt into it.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_color = vec3(0.8, 0.7, 0.6);
uniform vec3 haze_sun = vec3(0.0);
uniform vec3 sky_mid = vec3(0.4, 0.6, 0.8);
uniform vec3 sky_top = vec3(0.1, 0.3, 0.6);
uniform vec3 sun_dir = vec3(0.57, -0.77, -0.30);      // the way the light travels
uniform vec3 disc = vec3(8.0, 7.0, 5.0);              // colour of the sun or the moon
uniform float disc_size = 0.022;                      // radius in radians
uniform vec3 shade_floor = vec3(0.02);
uniform float star_k = 0.0;                           // stars and milky way
uniform vec3 cloud = vec3(0.0);                       // thin high clouds in the light of the hour

float dot_star(vec3 d, float cells, float share) {
	vec3 a = abs(d);
	vec3 q = a.x > a.y && a.x > a.z ? vec3(d.yz / a.x, sign(d.x)) : (a.y > a.z ? vec3(d.xz / a.y, sign(d.y) * 2.0) : vec3(d.xy / a.z, sign(d.z) * 3.0));
	vec2 g = q.xy * cells;
	vec2 i = floor(g);
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9)), dot(i, vec2(97.3, 157.9))) + q.z * 17.0) * 43758.5453);
	vec2 p = abs(g - i - 0.2 - 0.6 * r.xy);
	float size = 0.018 + 0.020 * r.w * r.w;
	return r.z < share ? smoothstep(size * 1.25, size * 0.55, length(p)) * (0.25 + r.w * r.w * 1.6) : 0.0;
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 c = mix(sky_mid, sky_top, smoothstep(0.10, 0.75, up));
	c = mix(haze_color, c, smoothstep(-0.02, 0.22, d.y + 0.02 * texture(noise_tex, d.xz * 0.4).r));
	float s = max(dot(d, -sun_dir), 0.0);
	c += haze_sun * (0.35 * s + 0.65 * pow(s, 6.0)) * mix(1.0, 0.45, smoothstep(0.0, 0.5, up));
	float veil_ = texture(noise_tex, vec2(atan(d.x, -d.z) * 0.55, up * 1.7)).r * 0.6 + texture(noise_tex, vec2(atan(d.x, -d.z) * 1.6 + 0.4, up * 5.5)).r * 0.4;
	c = mix(c, c * 0.55 + cloud, smoothstep(0.50, 0.78, veil_) * smoothstep(0.03, 0.12, up) * smoothstep(0.62, 0.22, up) * 0.75);      // thin streaks of high ice
	if (star_k > 0.0) {
		float band = exp(-pow(dot(d, normalize(vec3(0.55, 0.42, 0.72))) * 3.2, 2.0));
		float cloudy = texture(noise_tex, d.xy * 0.9 + d.z).r;
		vec3 milk = mix(vec3(0.08, 0.12, 0.26), vec3(0.20, 0.23, 0.36), smoothstep(0.4, 0.7, cloudy)) * band * smoothstep(0.30, 0.70, cloudy + band * 0.15);
		float st = dot_star(d, 30.0, 0.30) + dot_star(d.yzx, 62.0, 0.30 + 0.45 * band) * 0.55;
		c += (milk * 0.34 + vec3(0.85, 0.92, 1.10) * st) * star_k * smoothstep(0.0, 0.20, d.y);
	}
	float a = acos(clamp(dot(d, -sun_dir), -1.0, 1.0));
	c += disc * (smoothstep(disc_size * 1.08, disc_size * 0.92, a) + 0.10 * exp(-a * 9.0) + 0.25 * exp(-a * 42.0));
	// far below the horizon lies the ground, so this can only show through a hair-fine crack between two stones: make it dark as a joint
	COLOR = mix(c, shade_floor * vec3(1.0, 1.2, 1.5), smoothstep(-0.07, -0.16, d.y));
}
