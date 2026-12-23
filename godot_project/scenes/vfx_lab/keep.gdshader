shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_opaque, shadows_disabled;

// Distant roof silhouettes. The actual sky, moon, haze and ridges come from HD2DPostProcessor.
uniform float rank;

float dice(float k) {
	return fract(sin(17.45 * k + 3.45) * 1285.665);
}

void fragment() {
	float s = UV.x * mix(23.0, 36.0, rank) + 0.28 + rank * 0.70;
	float id = floor(s);
	float n = dice(id + 13.4 * rank);
	float x = fract(s) - 0.5;
	float y = 1.0 - UV.y;
	bool tall = n > 0.78;
	float base = 0.28 + n * 0.22 + 0.04 * rank;
	float w = tall ? 0.275 : 0.495;
	float eave = tall ? base + 0.048 : base;
	float peak = eave + (tall ? 0.26 : 0.094) * (1.0 - abs(x) / w);
	float antenna = tall && abs(x) < 0.018 ? 0.096 : 0.0;
	if (y > peak + antenna || (abs(x) > w && y > 0.26)) {
		discard;
	}
	vec3 hue = mix(vec3(0.105, 0.082, 0.205), vec3(0.26, 0.215, 0.39), rank);
	float shade = (x < -0.14 ? 1.12 : 0.92) + n * 0.13;
	if (y > eave) {
		shade *= x < 0.0 ? 0.85 : 0.65;
		shade += step(0.77, fract((y - eave) * 49.0)) * 0.095;
		if (y > peak - 0.012 && x < 0.0) {
			hue += vec3(0.09, 0.042, 0.025);
		}
	} else {
		vec2 q = vec2(x * 6.0, (eave - y) * 12.0);
		vec2 pane = abs(fract(q) - 0.5);
		if (abs(x) < w - 0.05 && dice(floor(q.x) + floor(q.y) * 37.0 + id * 13.0) > 0.63) {
			float warmth = exp(-dot(pane,pane) * 19.0);
			hue += vec3(0.20, 0.055, 0.009) * warmth;
			if (pane.x < 0.14 && pane.y < 0.21) {
				hue = mix(vec3(1.0, 0.61, 0.36), vec3(0.68, 0.39, 0.38), rank);
			}
		}
		shade += (dice(floor(q.y * 3.0) + floor(q.x * 2.5) * 31.0) - 0.5) * 0.10;
		if (eave - y < 0.018) {
			shade *= 0.62;
		}
	}
	ALBEDO = mix(hue * shade, vec3(0.27, 0.22, 0.40), 0.15 + 0.28 * rank + 0.35 * (1.0 - smoothstep(0.24, 0.60, y)));
}
