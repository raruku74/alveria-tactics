shader_type canvas_item;
render_mode unshaded;

// Alveria Tactics — painted twilight valley behind the diorama (sky, crescent moon, lit clouds,
// three ridge layers, far watchtower, valley fog). Runs in its own tiny SubViewport, on a pixel grid;
// the compositor upsamples it softly, so ONLY the far distance is out of focus.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 u_grid = vec2(480.0, 270.0);
uniform vec2 u_pan = vec2(0.0);           // camera parallax, screen units
uniform float u_horizon = 0.235;          // screen Y of the valley fog line
uniform vec3 sky_top : source_color = vec3(0.075, 0.085, 0.205);
uniform vec3 sky_mid : source_color = vec3(0.285, 0.215, 0.420);
uniform vec3 sky_low : source_color = vec3(0.900, 0.480, 0.360);
uniform vec3 fog_col : source_color = vec3(0.400, 0.310, 0.460);
uniform vec3 abyss_col : source_color = vec3(0.085, 0.085, 0.175);
uniform vec2 moon_uv = vec2(0.245, 0.085);
uniform float moon_radius = 0.030;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ridge(float x, float freq, float seed) {
	float a = texture(noise_tex, vec2(x * freq + seed, seed * 0.37)).r;
	float b = texture(noise_tex, vec2(x * freq * 3.1 + seed * 2.0, seed * 0.71)).r;
	float c = texture(noise_tex, vec2(x * freq * 9.0 + seed, seed * 0.13)).r;
	return a * 0.62 + b * 0.28 + c * 0.10;
}

void fragment() {
	vec2 cell = floor(UV * u_grid);
	vec2 uv = (cell + 0.5) / u_grid;
	float aspect = u_grid.x / u_grid.y;
	float dither = (mod(cell.x + cell.y, 2.0) - 0.5) * 0.02;
	float t = clamp(uv.y / u_horizon + dither, 0.0, 1.0);

	vec3 col = mix(sky_top, sky_mid, smoothstep(0.0, 0.62, t));
	col = mix(col, sky_low, smoothstep(0.50, 1.02, t) * 0.85);

	// Stars, only in the dark upper sky
	float star = step(0.9982, hash(cell)) * (1.0 - smoothstep(0.25, 0.60, t));
	col += vec3(0.75, 0.80, 1.0) * star * (0.35 + 0.35 * sin(TIME * 1.7 + hash(cell.yx) * 40.0));

	// Crescent moon + halo
	vec2 m = (uv - moon_uv - u_pan * 0.05) * vec2(aspect, 1.0);
	float disc = step(length(m), moon_radius) * step(moon_radius * 0.92, length(m - vec2(0.55, -0.28) * moon_radius));
	col += vec3(0.55, 0.62, 0.90) * exp(-dot(m, m) * 160.0) * 0.30;
	col = mix(col, vec3(1.0, 0.97, 0.86), disc);

	// Long evening clouds, under-lit by the afterglow (3 flat tones)
	vec2 cuv = vec2(uv.x * 0.55 + u_pan.x * 0.10 + TIME * 0.0012, uv.y * 3.2);
	float cl = texture(noise_tex, cuv).r * 0.7 + texture(noise_tex, cuv * vec2(2.7, 2.1) + 0.3).r * 0.3;
	float cl_mask = smoothstep(0.10, 0.45, t) * (1.0 - disc);
	vec3 cloud_col = mix(vec3(0.34, 0.26, 0.47), vec3(1.0, 0.60, 0.46), smoothstep(0.35, 0.95, t));
	col = mix(col, cloud_col, step(0.56, cl) * cl_mask * 0.45);
	col = mix(col, cloud_col * 1.15, step(0.64, cl) * cl_mask * 0.45);

	// Ridges: far -> near, haze fades with distance
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float x = uv.x + u_pan.x * (0.15 + 0.15 * fi);
		float base = u_horizon + 0.006 + fi * 0.022;
		float amp = 0.150 - fi * 0.030;
		float top = base - amp * smoothstep(0.30, 0.78, ridge(x, 0.42 + fi * 0.30, 1.7 + fi * 3.1));
		if (uv.y > top) {
			vec3 rc = mix(vec3(0.44, 0.31, 0.50), vec3(0.135, 0.120, 0.235), fi * 0.5);
			float lit = step(top + 0.0045, uv.y) < 0.5 ? 1.22 : 1.0; // rim-lit crest
			float haze = smoothstep(top, base + 0.045, uv.y);
			col = mix(rc * lit * 0.86, fog_col, haze * (0.75 - fi * 0.18));
		}
	}

	// Far watchtower with a lit window: gives the void a destination
	vec2 tw = (uv - vec2(0.752 + u_pan.x * -0.25, u_horizon - 0.045)) * vec2(aspect, 1.0);
	bool tower = abs(tw.x) < 0.0085 && tw.y > -0.040 && tw.y < 0.055;
	bool head = abs(tw.x) < 0.0125 && tw.y > -0.050 && tw.y < -0.030;
	bool roof = tw.y > -0.080 && tw.y <= -0.050 && abs(tw.x) < (tw.y + 0.080) * 0.45;
	if (tower || head || roof) {
		col = mix(vec3(0.150, 0.125, 0.235), fog_col, smoothstep(-0.02, 0.055, tw.y) * 0.8);
		if (abs(tw.x) < 0.0030 && abs(tw.y + 0.038) < 0.0055) {
			col = vec3(1.0, 0.76, 0.38);
		}
	}

	// Valley fog bank, sinking into darkness below the cliff
	float n = texture(noise_tex, vec2(uv.x * 0.9 + TIME * 0.004 + u_pan.x * 0.3, uv.y * 1.6)).r;
	float fog = smoothstep(u_horizon - 0.035, u_horizon + 0.030, uv.y + (n - 0.5) * 0.09);
	col = mix(col, fog_col * (0.82 + 0.36 * n), fog * 0.88);
	col = mix(col, abyss_col, smoothstep(u_horizon + 0.05, u_horizon + 0.32, uv.y));

	COLOR = vec4(col, 1.0);
}
