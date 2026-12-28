// What the tide does to anything solid: weed and shells where it stands in the sea, wet stone and sand, colour under water.
varying vec2 v_sunk;                         // what drown() returns, handed on to light()

// 0 above the spring tide, 1 in the zone the sea reaches every day. The zones follow the three water lines, so a leg is a gauge.
void tide_marks(inout vec3 alb, inout float gloss, vec3 p, float mask, float grit, vec3 worn) {
	float n = texture(noise_tex, vec2(p.x + p.z, p.y * 0.6) * 0.31).r;
	float y = p.y + (grit - 0.5) * 0.10 + (n - 0.5) * 0.10;
	float reach = mask * smoothstep(0.05, -0.05, y);
	if (reach <= 0.0) {
		return;
	}
	float shells = smoothstep(0.44, 0.58, texture(noise_tex, vec2(p.x + p.z, p.y) * 0.62).r) * smoothstep(0.75, 0.10, texture(noise_tex, vec2(p.x + p.z, p.y) * vec2(3.1, 2.9)).g);
	vec3 c = mix(worn * 0.80, vec3(0.330, 0.300, 0.240) * (0.45 + 0.8 * grit), shells * 0.62);                          // between mid and high water: shells
	vec3 weed = mix(vec3(0.016, 0.026, 0.008), vec3(0.090, 0.115, 0.030), grit);
	c = mix(c, weed, smoothstep(-0.46, -0.62, y) * 0.90);                                                      // below mid water: weed
	alb = mix(alb, c, clamp(reach, 0.0, 1.0));
	float line = max(1.0 - abs(p.y + 0.055 + (grit - 0.5) * 0.02) / 0.018, 1.0 - abs(p.y + 0.555 + (grit - 0.5) * 0.02) / 0.014);
	alb = mix(alb, vec3(0.46, 0.43, 0.36), clamp(line * 1.6, 0.0, 1.0) * mask * 0.50 * smoothstep(0.36, 0.56, n));                         // pale rims the water leaves
	gloss = max(gloss, reach * 0.30);
}

float soaked(vec3 p, float grit) {
	return smoothstep(wet_line + 0.05, wet_line - 0.05, p.y + (grit - 0.5) * 0.06 + (texture(noise_tex, p.xz * 0.23).r - 0.5) * 0.07);
}

// Colour seen through the water above it. Returns what the sun still does down there: x = threads of light, y = share that is left.
vec2 drown(inout vec3 e, inout vec3 alb, vec3 p, vec3 n, vec3 to_eye) {
	float d = level - p.y;
	if (d <= 0.0) {
		return vec2(0.0, 1.0);
	}
	float path = d * (1.0 + 0.55 / max(to_eye.y, 0.25));
	vec3 through = pow(water_tint, vec3(path * 1.15));
	float t = threads(p.xz + sun_dir.xz * d) * smoothstep(0.0, 0.22, d) * exp(-d * 0.9) * smoothstep(0.1, 0.8, n.y);
	e *= 1.0 + 0.45 * t;
	e = e * through + water_body * (1.0 - through);
	alb *= through;
	return vec2(t, 0.92);
}
