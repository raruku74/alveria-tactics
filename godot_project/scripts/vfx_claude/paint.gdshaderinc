// Exact palette control for unshaded effects. The world is tonemapped (filmic, white 2.6) before the
// compositor sees it; paint() returns the value that comes out of the tonemapper as the given sRGB colour.

vec3 paint(vec3 srgb) {
	vec3 lin = mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, srgb));
	const float KA = 0.88;
	const float KB = 0.60;
	const float KC = 0.10;
	const float KD = 0.20;
	const float KE = 0.01;
	const float KF = 0.30;
	const float KW = 2.6;
	float white = (KW * (KA * KW + KC * KB) + KD * KE) / (KW * (KA * KW + KB) + KD * KF) - KE / KF;
	vec3 y = clamp(lin, 0.0, 0.995) * white + KE / KF;
	vec3 a = KA * (1.0 - y);
	vec3 b = KB * (KC - y);
	vec3 c = KD * (KE - KF * y);
	vec3 x = (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Measured on 4.8: the compatibility renderer reads the ALBEDO of unshaded materials as sRGB.
	x = mix(x * 12.92, 1.055 * pow(max(x, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, x));
#endif
	return x;
}

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float bayer4x4(vec2 px) {
	ivec2 q = ivec2(mod(px, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | (x & 2) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}
