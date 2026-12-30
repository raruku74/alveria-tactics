shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;   // never paints over a unit

// What is announced on a tile (omens.gd). Every kind has its own shape, not only its own colour:
// 1 a place to hold: brackets at the corners   2 water comes: blue, arrows running in towards the middle
// 3 water goes: ochre, arrows running out      4 enemies come: crimson hatching round a dark diamond

uniform int kind = 1;
uniform float faint = 1.0;
uniform float alarm = 0.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.06 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

float chevron(vec2 p, float run) {          // p.x along the way, tips point to +x
	float k = fract(p.x * 1.7 + abs(p.y) * 1.25 - run);
	return step(0.62, k) * step(abs(p.y), 0.30);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 b = abs(q);
	float d = max(b.x, b.y);
	float a = 0.0;
	vec3 c = vec3(1.0);
	float beat = 0.5 + 0.5 * sin(TIME * 3.0);
	if (kind == 1) {
		vec3 gold = mix(vec3(1.0, 0.82, 0.34), vec3(1.0, 0.24, 0.16), alarm);
		float ring = step(d, 0.97) * step(0.86, d) * step(0.42, min(b.x, b.y));
		float line = step(d, 0.79) * step(0.745, d);
		float dark = step(d, 1.0) * step(0.83, d) * step(0.38, min(b.x, b.y));
		c = mix(vec3(0.10, 0.06, 0.02), gold * (1.0 + 0.35 * beat), max(ring, line));
		a = max(max(ring, line * 0.85), dark * 0.75);
		float pool = smoothstep(0.30, 0.80, d) * step(d, 0.79);
		c = mix(gold, c, step(0.01, a));
		a = max(a, pool * (0.16 + (0.10 + 0.20 * alarm) * beat));
	} else if (kind == 2 || kind == 3) {
		bool comes = kind == 2;
		vec3 tone = comes ? vec3(0.16, 0.62, 1.0) : vec3(1.0, 0.70, 0.30);
		vec3 deep = comes ? vec3(0.01, 0.10, 0.26) : vec3(0.26, 0.14, 0.04);
		float side = comes ? (q.x < 0.0 ? q.x : -q.x) : abs(q.x);           // towards the middle, or away from it
		float arrows = chevron(vec2(side, q.y), TIME * 0.9) * step(b.x, 0.80);
		float rim = step(d, 0.95) * step(0.85, d);
		float dash = step(0.35, fract((q.x + q.y) * 2.2 + TIME * 0.35));
		c = deep;
		a = 0.42 * step(d, 0.95);
		c = mix(c, tone, max(arrows, rim * dash));
		a = max(a, max(arrows * 0.95, rim * mix(0.55, 1.0, dash)));
	} else {
		vec3 tone = vec3(1.0, 0.20, 0.34);
		float hatch = step(0.5, fract((q.x - q.y) * 1.8 - TIME * 0.45));
		float rim = step(d, 0.95) * step(0.84, d);
		float gem = b.x + b.y;
		c = mix(vec3(0.24, 0.01, 0.08), tone, hatch * 0.65);
		a = step(d, 0.95) * mix(0.46, 0.62, hatch);
		c = mix(c, vec3(0.13, 0.0, 0.05), step(gem, 0.86));
		a = mix(a, 0.80, step(gem, 0.86));
		float edge = step(gem, 0.86) * step(0.74, gem);
		c = mix(c, vec3(1.0, 0.62, 0.58) * (0.9 + 0.3 * beat), max(edge, rim));
		a = max(a, max(edge, rim) * 0.96);
	}
	a *= faint;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = c;
	ALPHA = a;
}
