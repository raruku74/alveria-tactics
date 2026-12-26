shader_type sky;

// Evening over the flooded land, as the engine's own sky (Environment.BG_SKY): also what the water mirrors.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 sun_dir;
uniform vec3 dusk = vec3(1.0);
uniform float hour = 0.0;        // 0 golden, 0.5 crimson, 1 the sun is gone

vec3 day(vec3 a, vec3 b, vec3 c) {
	return hour < 0.5 ? mix(a, b, hour * 2.0) : mix(b, c, hour * 2.0 - 1.0);
}

float ridge(float a, float s) {
	return textureLod(noise_tex, vec2(a * 0.62 + s, s * 0.37), 0.0).r * 0.6 + textureLod(noise_tex, vec2(a * 2.1 + s, s * 0.71), 0.0).r * 0.28 + textureLod(noise_tex, vec2(a * 6.4 + s, 0.3), 0.0).r * 0.12;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = -sun_dir;
	float up = d.y;
	float az = atan(d.x, -d.z);
	float toward = dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5;
	vec3 low = mix(day(vec3(0.30, 0.20, 0.34), vec3(0.26, 0.11, 0.27), vec3(0.055, 0.055, 0.15)), day(vec3(0.92, 0.50, 0.26), vec3(0.98, 0.27, 0.13), vec3(0.42, 0.15, 0.24)), pow(toward, 2.6));
	vec3 mid = mix(day(vec3(0.12, 0.17, 0.30), vec3(0.13, 0.10, 0.27), vec3(0.020, 0.035, 0.11)), day(vec3(0.44, 0.36, 0.40), vec3(0.45, 0.19, 0.31), vec3(0.11, 0.075, 0.21)), pow(toward, 2.0));
	vec3 top = day(vec3(0.035, 0.085, 0.165), vec3(0.035, 0.045, 0.14), vec3(0.006, 0.014, 0.055));
	float t = clamp(up, 0.0, 1.0);
	vec3 c = mix(mix(low, mid, smoothstep(0.0, 0.24, t)), top, smoothstep(0.16, 0.80, t));
	vec2 cp = d.xz / max(d.y + 0.16, 0.05);
	float cl = textureLod(noise_tex, cp * vec2(0.085, 0.16) + TIME * 0.0011, 0.0).r * 0.62 + textureLod(noise_tex, cp * vec2(0.23, 0.41) - TIME * 0.0014, 0.0).r * 0.38;
	vec3 cc = mix(day(vec3(0.34, 0.25, 0.36), vec3(0.32, 0.13, 0.28), vec3(0.05, 0.05, 0.13)), day(vec3(1.1, 0.66, 0.40), vec3(1.15, 0.34, 0.20), vec3(0.34, 0.13, 0.24)), pow(toward, 1.6));
	c = mix(c, cc * 0.85, smoothstep(0.50, 0.58, cl) * 0.42 * smoothstep(0.02, 0.14, up));
	c = mix(c, cc * 1.25, smoothstep(0.60, 0.68, cl) * 0.50 * smoothstep(0.02, 0.14, up));
	float a = max(dot(d, s), 0.0);
	vec3 cellv = floor(d * 190.0);
	float star = fract(sin(dot(cellv, vec3(12.99, 78.23, 37.72))) * 43758.55);
	c += vec3(0.75, 0.82, 1.0) * step(0.9972, star) * smoothstep(0.55, 1.0, hour) * smoothstep(0.10, 0.4, up) * (0.5 + 0.5 * sin(TIME * 2.0 + star * 900.0)) * 0.8;
	c += day(vec3(1.4, 0.80, 0.36), vec3(1.5, 0.42, 0.16), vec3(0.28, 0.08, 0.10)) * (pow(a, 9.0) * 0.16 + pow(a, 60.0) * 0.45);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float h = (0.145 - fi * 0.040) * smoothstep(0.32, 0.75, ridge(az * 0.55 + 3.0, 1.3 + fi * 2.7)) + 0.004;
		vec3 rc = mix(mix(day(vec3(0.40, 0.27, 0.36), vec3(0.30, 0.13, 0.28), vec3(0.05, 0.05, 0.12)), day(vec3(1.0, 0.52, 0.28), vec3(0.95, 0.26, 0.15), vec3(0.24, 0.09, 0.17)), pow(toward, 3.0)), day(vec3(0.075, 0.095, 0.125), vec3(0.06, 0.055, 0.11), vec3(0.012, 0.018, 0.045)), 0.16 + fi * 0.22);
		rc *= 0.94 + 0.12 * textureLod(noise_tex, vec2(az * 9.0, up * 22.0) + fi, 0.0).r;
		c = mix(c, rc, 1.0 - smoothstep(h - 0.0006, h + 0.0006, up));
	}
	c = mix(c, mix(day(vec3(0.17, 0.20, 0.25), vec3(0.17, 0.12, 0.22), vec3(0.03, 0.04, 0.10)), day(vec3(0.95, 0.52, 0.28), vec3(0.95, 0.27, 0.14), vec3(0.26, 0.10, 0.17)), pow(toward, 3.0)), smoothstep(0.035, -0.03, up) * 0.9);
	COLOR = c * mix(vec3(1.0), dusk, 0.8) + (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 220.0;
}
