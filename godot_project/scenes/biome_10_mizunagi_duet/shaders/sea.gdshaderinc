// What the tide does to anything solid: weed and shells where it stands in the sea, wet stone and sand, colour under water.
varying float v_threads;                     // light threads on the bed, handed on to light()
varying float v_dim;                         // sunlight that is left at this depth

// 0 above the spring tide, 1 in the zone the sea reaches every day. Zones follow the three water lines, so a leg is a gauge.
void tide_marks(inout vec3 alb, inout float gloss, vec3 p, float mask, float grit, float dither, vec3 worn) {
	float y = p.y + (grit - 0.5) * 0.07;
	float reach = mask * smoothstep(0.02, -0.05, y);
	if (reach <= 0.0) {
		return;
	}
	float shells = smoothstep(0.56, 0.66, soft(vec2(p.x + p.z, p.y) * 1.35) * 0.62 + grit * 0.42);
	vec3 c = mix(worn, vec3(0.200, 0.185, 0.150) * (0.6 + 0.6 * grit), shells * 0.42);                          // between mid and high water: shells
	vec3 weed = mix(vec3(0.050, 0.070, 0.026), vec3(0.125, 0.150, 0.050), grit);
	c = mix(c, weed, smoothstep(-0.50, -0.60, y + (grit - 0.5) * 0.10) * (0.72 + 0.28 * dither));            // below mid water: weed
	alb = mix(alb, c, clamp(reach, 0.0, 1.0));
	float line = max(1.0 - abs(p.y + 0.055) / 0.020, 1.0 - abs(p.y + 0.555) / 0.016);
	alb = mix(alb, vec3(0.40, 0.38, 0.32), clamp(line * 1.6, 0.0, 1.0) * mask * 0.75);                      // pale rims the water leaves
	gloss = max(gloss, reach * 0.25);
}

float soaked(vec3 p, float grit) {
	return smoothstep(wet_line + 0.035, wet_line - 0.05, p.y + (grit - 0.5) * 0.05);
}

// Colour through d metres of water; also fills the varyings for the sun.
vec3 below(vec3 lit, vec3 p, float d) {
	vec3 through = pow(water_tint, vec3(d * 2.1));
	return lit * through + water_body * (1.0 - through) * 1.6;
}
