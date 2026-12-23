shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float phase;
uniform float opacity;
uniform bool trail;
uniform float front;
uniform float tail;
uniform sampler2D plume : filter_linear, repeat_enable;

// Both strips use the same coordinates: X follows the blade, Y spans its width.
void fragment() {
	float u = UV.x;
	float v = UV.y;
	vec2 drift = vec2(u * 0.91 - phase * 1.21, v * 0.93 + phase * 0.51);
	float n = texture(plume, drift).r;
	float detail = texture(plume, drift * vec2(2.6, 1.95)).r;
	float tooth = n * 0.66 + detail * 0.34;
	if (trail) {
		float d = abs(v * 2.0 - 1.0);
		float hot = 1.12 - d + 0.54 * (tooth - 0.5);
		if (hot < 0.13) { discard; }
		vec3 col = mix(vec3(1.0, 0.24, 0.016), vec3(1.0, 0.72, 0.09), step(0.25, hot));
		col = mix(col, vec3(1.0, 0.97, 0.69), step(0.49, hot));
		ALBEDO = mix(col, vec3(1.0, 1.0, 0.98), step(0.66, hot));
		ALPHA = opacity;
	} else {
		float bevel = sin(u * PI) * 0.036;
		float taper = smoothstep(tail, tail + 0.27, u) * smoothstep(0.0, 0.165, front - u);
		if (taper < 0.01) { discard; }
		v = (v - 0.42) / taper + 0.42;
		if (v > 1.0) { discard; }
		// Pin a thin gold line to the blade, then shear the outer layers into tongues
		// that separate from the trailing end. At this scale gaps must exceed one texel.
		float sd = v - 0.39 - bevel;
		float edge = abs(sd);
		float lean = u - phase * 1.26 + edge * (0.62 + 0.25 * sin(u * 17.0));
		vec2 streak = vec2(lean * 0.80, v * 1.46 + u * 0.44);
		float plume_noise = texture(plume, streak).r * 0.58 + texture(plume, streak * 2.9).r * 0.42;
		float rip = sin(lean * 67.0 + detail * 6.0) * 0.14 + sin(lean * 29.0 + n * 6.0) * 0.19;
		float hot = 0.88 - edge * (sd > 0.0 ? 1.54 : 2.28);
		hot += (plume_noise - 0.53) * (1.13 + 2.0 * edge) + (rip + tooth - 0.58) * smoothstep(0.0, 0.29, edge);
		hot -= (1.0 - smoothstep(tail, tail + 0.38, u)) * 0.38;
		if (sd > 0.22 && abs(sin(lean * 16.0) * 0.085 + sd - 0.37) < 0.038) { hot += 0.33; }
		if (sd < -0.14 && sd > -0.20) { hot -= 0.46 * smoothstep(0.3, 0.72, n); }
		if (hot < 0.11 || v < 0.035) { discard; }
		vec3 col = mix(vec3(0.73, 0.034, 0.10), vec3(1.0, 0.105, 0.012), step(0.22, hot));
		col = mix(col, vec3(1.0, 0.34, 0.014), step(0.43, hot));
		col = mix(col, vec3(1.0, 0.74, 0.09), step(0.63, hot));
		ALBEDO = mix(col, vec3(1.0, 0.96, 0.67), step(0.86, hot));
		ALPHA = opacity * (hot < 0.26 ? 0.73 : 0.97);
	}
}
