// Marks on the board. INSTANCE_CUSTOM: kind (0 none, 1 move, 2 strike, 3 the chosen tile, 4 and 5 a place
// from which bridge or plank can be moved), seconds since it appeared, unevenness of the ground.
uniform float night = 0.0;
uniform float exposure = 1.0;
uniform float level = -0.3;
varying vec4 v_data;
varying vec3 v_pos;

void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = max(v_pos.y, level + 0.02);                        // no mark ever lies below the water
	vec4 v = VIEW_MATRIX * vec4(v_pos, 1.0);
	v.xyz *= 1.0 - (0.05 + v_data.z) / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

float line(float d, float half_width, float w) {                     // a line with soft edges, never thinner than a pixel
	float h = max(half_width, w * 0.55);
	return 1.0 - smoothstep(h - w * 0.5, h + w * 0.5, abs(d));
}

void fragment() {
	int kind = int(v_data.x + 0.5);
	if (kind == 0) {
		discard;
	}
	float grow = clamp(v_data.y * 5.0, 0.0, 1.0);
	grow = 1.0 - (1.0 - grow) * (1.0 - grow);
	vec2 q = abs(UV - 0.5) * 2.0;
	vec2 px = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y)))) * 2.0 + 1e-5;
	vec3 white = vec3(0.90, 0.95, 1.0) * mix(1.0, 0.72, night);
	float side = mix(0.3, 0.955, grow);
	vec2 in2 = vec2(side) - q;
	float body = min(smoothstep(0.0, px.x, in2.x), smoothstep(0.0, px.y, in2.y));
	if (body <= 0.0) {
		discard;
	}
	float rim = max(line(in2.x - 0.020, 0.018, px.x), line(in2.y - 0.020, 0.018, px.y));
	float edge = smoothstep(0.30, 1.0, max(q.x, q.y) / side);
	vec3 c;
	float a;
	if (kind == 1) {
		c = mix(vec3(0.004, 0.050, 0.62), vec3(0.020, 0.230, 1.0), edge);
		a = 0.42 + 0.24 * edge;
	} else {
		float w = fwidth(UV.x + UV.y) * 4.0;
		float s = abs(fract((UV.x + UV.y) * 4.0) - 0.5) * 2.0;
		float bars = smoothstep(0.55 - w, 0.55 + w, s);
		c = mix(vec3(0.36, 0.002, 0.006), vec3(1.0, 0.045, 0.024), bars);
		a = 0.46 + 0.24 * bars;
	}
	c = mix(c * mix(1.0, 0.70, night), white, rim);
	a = max(a, rim * 0.95) * body;
	if (kind == 3) {                                                            // four amber corners, breathing a little
		vec2 far_ = vec2(0.955 - 0.03 * (0.5 + 0.5 * sin(TIME * 3.0))) - q;
		float bar = max(step(0.0, far_.x) * (1.0 - smoothstep(0.085 - px.x, 0.085 + px.x, far_.x)), step(0.0, far_.y) * (1.0 - smoothstep(0.085 - px.y, 0.085 + px.y, far_.y))) * step(0.0, min(far_.x, far_.y));
		bar *= step(0.52, min(q.x, q.y));
		c = vec3(1.0, 0.60, 0.13) * mix(1.25, 0.85, night);
		a = bar;
	}
	if (kind >= 4) {                                                            // a frame of light on the floor, breathing slowly; the middle stays calm
		vec2 far_ = vec2(0.90) - q;
		float near_ = min(far_.x, far_.y);
		float beat = 0.80 + 0.20 * sin(TIME * 2.1);
		float w = max(px.x, px.y);
		float core = smoothstep(-w, w, near_) * (1.0 - smoothstep(0.085 - w, 0.085 + w, near_));
		float glow = exp(-abs(near_ - 0.04) * 5.0) * 0.72 * step(0.0, near_ + 0.10);
		float notch = smoothstep(0.30, 0.34, min(q.x, q.y));      // open in the middle of each side
		c = (kind == 4 ? vec3(1.0, 0.30, 0.004) : vec3(0.02, 0.74, 0.58)) * mix(1.30, 1.45, night);
		a = clamp(core * mix(0.35, 1.0, notch) + glow, 0.0, 1.0) * beat;
	}
#ifdef HIDDEN
	a *= kind >= 4 ? 0.40 : mix(0.10, 0.52, rim);                              // behind a wall only its outline
#endif
	ALBEDO = c / exposure;
	ALPHA = a;
}
