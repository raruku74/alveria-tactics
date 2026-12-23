shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_add, shadows_disabled, fog_disabled;

uniform float phase;
uniform float power;

float line(float d, float w) {
	return 1.0 - smoothstep(w, w + 0.012, abs(d));
}

vec2 sector(float angle, float r, float count) {
	float a = mod(angle + PI / count, TAU / count) - PI / count;
	return vec2(cos(a), abs(sin(a))) * r;
}

void fragment() {
	vec2 v = (UV - 0.5) * 2.0;
	float a = atan(v.y, v.x);
	float r = length(v);
	vec2 p = sector(a + phase, r, 8.0);
	vec2 q = sector(a - phase * 0.64, r, 12.0);
	vec2 ticks = sector(a - phase * 0.64, r, 48.0);
	float diamonds = line(abs(p.x - 0.80) + p.y * 1.75 - 0.16, 0.009);
	float jewel = step(abs(p.x - 0.80) + p.y * 1.7, 0.075);
	float border = line(r - 0.79, 0.012) * smoothstep(0.09, 0.14, p.y);
	border += line(r - 0.70, 0.004);
	float spokes = line(p.y - 0.54 * (0.65 - p.x), 0.010) * step(0.30, r);
	spokes += line(p.y - 0.94 * (0.50 - p.x), 0.004);
	float runes = line(ticks.y, 0.006) * line(r - 0.885, 0.024);
	runes += line(q.y, 0.009) * line(r - 0.90, 0.056);
	runes += line(r - 0.94, 0.004) * smoothstep(0.065, 0.12, q.y);
	float core = max(jewel, line(r - 0.32, 0.014) + spokes);
	float glow = exp(-abs(r - 0.76) * 13.0) + exp(-abs(r - 0.39) * 18.0);
	vec3 ink = vec3(0.31, 0.075, 1.0) * (0.45 * glow + runes * 0.86);
	ink += vec3(0.14, 0.59, 1.0) * (spokes * 0.84 + border);
	ink += vec3(0.55, 0.82, 1.0) * (jewel + diamonds + 0.36 * core);
	ALBEDO = ink;
	ALPHA = power;
}
