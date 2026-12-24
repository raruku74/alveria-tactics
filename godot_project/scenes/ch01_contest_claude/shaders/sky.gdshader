shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

// Evening over the flooded land, as a dome: also what the water mirrors.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 sun_dir;
uniform vec3 dusk = vec3(1.0);
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ridge(float a, float s) {
	return texture(noise_tex, vec2(a * 0.62 + s, s * 0.37)).r * 0.6 + texture(noise_tex, vec2(a * 2.1 + s, s * 0.71)).r * 0.28 + texture(noise_tex, vec2(a * 6.4 + s, 0.3)).r * 0.12;
}

void fragment() {
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 s = -sun_dir;
	float up = d.y;
	float az = atan(d.x, -d.z);
	float toward = dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5;
	vec3 low = mix(vec3(0.30, 0.20, 0.34), vec3(0.92, 0.50, 0.26), pow(toward, 2.6));
	vec3 mid = mix(vec3(0.12, 0.17, 0.30), vec3(0.44, 0.36, 0.40), pow(toward, 2.0));
	vec3 top = vec3(0.035, 0.085, 0.165);
	float t = clamp(up, 0.0, 1.0);
	vec3 c = mix(mix(low, mid, smoothstep(0.0, 0.24, t)), top, smoothstep(0.16, 0.80, t));
	vec2 cp = d.xz / max(d.y + 0.16, 0.05);
	float cl = texture(noise_tex, cp * vec2(0.085, 0.16) + TIME * 0.0011).r * 0.62 + texture(noise_tex, cp * vec2(0.23, 0.41) - TIME * 0.0014).r * 0.38;
	vec3 cc = mix(vec3(0.34, 0.25, 0.36), vec3(1.1, 0.66, 0.40), pow(toward, 1.6));
	c = mix(c, cc * 0.85, step(0.53, cl) * 0.42 * smoothstep(0.02, 0.14, up));
	c = mix(c, cc * 1.25, step(0.62, cl) * 0.50 * smoothstep(0.02, 0.14, up));
	float a = max(dot(d, s), 0.0);
	c += vec3(1.4, 0.80, 0.36) * (pow(a, 9.0) * 0.16 + pow(a, 60.0) * 0.45);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float h = (0.145 - fi * 0.040) * smoothstep(0.32, 0.75, ridge(az * 0.55 + 3.0, 1.3 + fi * 2.7)) + 0.004;
		vec3 rc = mix(mix(vec3(0.40, 0.27, 0.36), vec3(1.0, 0.52, 0.28), pow(toward, 3.0)), vec3(0.075, 0.095, 0.125), 0.30 + fi * 0.30);
		c = mix(c, rc, step(up, h));
	}
	c = mix(c, mix(vec3(0.17, 0.20, 0.25), vec3(0.95, 0.52, 0.28), pow(toward, 3.0)), smoothstep(0.035, -0.03, up) * 0.9);
	ALBEDO = c * mix(vec3(1.0), dusk, 0.8);
}
