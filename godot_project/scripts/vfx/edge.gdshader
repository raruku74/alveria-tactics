shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

uniform vec4 hue : source_color;
uniform float head;
uniform float heel;
uniform float fade;
uniform bool wide;
uniform bool trails;
uniform float span;
uniform vec3 hand_delta;

// Keep the grip on the moving rider and the cutting edge pinned at contact (u=1).
void vertex() {
	float u = UV.x * span;
	VERTEX += hand_delta * (1.0 - (wide ? sin(u * PI * 0.5) : u));
}

// The analytical ribbon survives sparse samples, including a jump straight to impact.
// A silver edge, an open channel and a second hairline read even without bloom.
void fragment() {
	float s = clamp((UV.x - heel) / max(head - heel, 0.001), 0.0, 1.0);
	float width = pow(max(0.0, sin(PI * s)), wide ? 0.55 : 0.76);
	if (width < 0.015) { discard; }
	float v = (UV.y * 2.0 - 1.0) / width;
	float tooth = (trails ? 0.0 : 0.019) * sin(37.0 * UV.x + v * 1.25);
	float k = v + tooth;
	if (k < -1.0 || k > 1.0 || (k > 0.68 && k < 0.83)) { discard; }
	float light = smoothstep(0.03, 0.32, s);
	vec3 deep = hue.rgb * vec3(0.38, 0.24, 0.44);
	vec3 color = mix(deep, hue.rgb, 0.70 + 0.30 * s);
	float opacity = 0.93;
	if (k < -0.45) {
		color = deep;
		opacity = 0.73;
	} else if (k < -0.14) {
		color = mix(deep, hue.rgb, 0.72);
	} else if (k < 0.33) {
		color = mix(hue.rgb, vec3(1.0, 1.0, 0.99), 0.94);
		opacity = 1.0;
	}
	if (k > 0.83) { opacity = 0.80; }
	if (wide) {
		// Broken orange inner edge, leaving air between the chipped teeth.
		float chip = sin(s * 32.0 + k * 3.71) * sin(s * 48.0 - k * 5.09);
		if (k < -0.32 && k + 0.89 + 0.42 * chip < 0.27) { discard; }
		if (k < -0.17) { color = mix(vec3(0.82, 0.18, 0.06), hue.rgb, step(-0.37, k + chip * 0.17)); }
		if (k > 0.33 && k < 0.43) { color = vec3(1.0, 0.83, 0.39); }
	}
	ALBEDO = color;
	ALPHA = fade * light * opacity;
}
