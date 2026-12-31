shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;   // never paints over a unit

// Heraldry on the floor (signs.gd). Every sign has its own shape, not only its own colour; no words float over the board.
// 1 the place on the pier: an anchor in a double frame, two tiles wide      2 the winch: an amber frame of light
// 3 the four tiles of the bridge, for whoever could move it now             4 a wheel: here a wagon will stand next
// 5 somebody stands in the way of a wagon: a barred ring                    6 a reinforcement will appear: four corners of light, closing in

uniform int kind = 1;
uniform vec3 tone = vec3(1.0, 0.80, 0.34);
uniform float faint = 1.0;
uniform float alarm = 0.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.06 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

float stroke(float d, float w) {
	float e = fwidth(d) * 0.8 + 1e-4;
	return 1.0 - smoothstep(w - e, w + e, d);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float anchor(vec2 p) {                        // y down the picture
	float d = abs(length(p - vec2(0.0, -0.46)) - 0.10);
	d = min(d, seg(p, vec2(0.0, -0.36), vec2(0.0, 0.46)));
	d = min(d, seg(p, vec2(-0.22, -0.22), vec2(0.22, -0.22)));
	vec2 q = p - vec2(0.0, 0.04);
	float arc = abs(length(q) - 0.44);
	d = min(d, q.y > 0.06 ? arc : 1.0);
	vec2 m = vec2(abs(p.x), p.y);
	d = min(d, seg(m, vec2(0.44, 0.08), vec2(0.30, 0.16)));
	d = min(d, seg(m, vec2(0.44, 0.08), vec2(0.52, 0.22)));
	return d;
}

float frame(vec2 q, float outer, float width) {
	float d = max(abs(q.x), abs(q.y));
	return step(d, outer) * step(outer - width, d);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 b = abs(q);
	float d = max(b.x, b.y);
	float r = length(q);
	float a = 0.0;
	vec3 c = vec3(1.0);
	float beat = 0.5 + 0.5 * sin(TIME * 2.4);
	if (kind == 1) {
		vec3 gold = mix(tone, vec3(1.0, 0.30, 0.18), alarm);
		// the camera looks from the south-west: the anchor is turned so that it stands upright in the picture
		vec2 p = vec2(q.x * 0.866 + q.y * 0.5, -q.x * 0.5 + q.y * 0.866);
		float an = anchor(p / 0.98);
		float line = max(frame(q, 0.965, 0.030), frame(q, 0.885, 0.014));
		float knot = step(0.80, min(b.x, b.y)) * step(d, 0.965);
		float ink = max(stroke(an, 0.040), max(line, knot));
		float dark = max(stroke(an, 0.075), max(frame(q, 0.985, 0.070), frame(q, 0.900, 0.045)));
		c = mix(vec3(0.05, 0.05, 0.07), gold * (0.98 + 0.22 * beat), ink);
		a = max(ink * 0.90, dark * 0.50);
		float glow = smoothstep(0.25, 0.95, d) * step(d, 0.965);
		c = mix(gold, c, step(0.02, a));
		a = max(a, glow * (0.10 + 0.09 * beat));
	} else if (kind == 2) {
		vec3 amber = vec3(1.0, 0.63, 0.16);
		float ink = max(frame(q, 0.93, 0.060) * step(0.36, min(b.x, b.y) + 0.10 * beat), frame(q, 0.80, 0.022));
		float dark = frame(q, 0.965, 0.13);
		c = mix(vec3(0.10, 0.05, 0.01), amber * (1.05 + 0.45 * beat), ink);
		a = max(ink * 0.95, dark * 0.55);
		float glow = smoothstep(0.30, 0.90, d) * step(d, 0.93);
		c = mix(amber, c, step(0.02, a));
		a = max(a, glow * (0.16 + 0.16 * beat));
	} else if (kind == 3) {
		vec3 amber = vec3(1.0, 0.70, 0.24);
		float dash = step(0.40, fract((q.x + q.y) * 3.0 + TIME * 0.5));
		float rim = frame(q, 0.965, 0.045);
		c = amber * (1.0 + 0.3 * beat);
		a = max(rim * mix(0.40, 1.0, dash), 0.13 * step(d, 0.965));
	} else if (kind == 4) {
		float ang = atan(q.y, q.x);
		float spoke = abs(sin(ang * 4.0)) * r;
		float ink = stroke(abs(r - 0.74), 0.085);
		ink = max(ink, stroke(r, 0.16));
		ink = max(ink, stroke(spoke, 0.17) * step(r, 0.74));
		float dark = stroke(r, 0.95);
		c = mix(vec3(0.03, 0.035, 0.05), mix(tone, vec3(1.0), 0.18) * (1.0 + 0.18 * beat), ink);
		a = max(ink * 0.96, dark * 0.46);
	} else if (kind == 6) {
		float low = min(b.x, b.y);
		float corners = frame(q, 0.955, 0.115) * step(0.46, low);
		float run = fract(TIME * 0.7);                    // a second set runs inwards and fades
		float at = mix(0.80, 0.42, run);
		float inner = frame(q, at, 0.070) * step(at * 0.52, low) * (1.0 - run * run);
		float dark = max(step(d, 0.99) * step(0.80, d) * step(0.42, low), step(d, 0.99) * 0.55);
		float ink = max(corners, inner * 0.85);
		c = mix(vec3(0.16, 0.0, 0.04), tone * (1.15 + 0.55 * beat) + vec3(0.10), ink);
		a = max(ink * 0.98, dark * 0.62);
		float glow = smoothstep(0.35, 0.95, d) * step(d, 0.955);
		c = mix(c, tone, glow * (1.0 - ink) * 0.55);
		a = max(a, glow * (0.30 + 0.22 * beat));
	} else {
		float ring = stroke(abs(r - 0.76), 0.085);
		float bar = stroke(abs(q.x - q.y) * 0.707, 0.085) * step(r, 0.76);
		float ink = max(ring, bar);
		c = mix(vec3(0.12, 0.01, 0.02), vec3(1.0, 0.33, 0.22) * (1.0 + 0.35 * beat), ink);
		a = max(ink * 0.96, stroke(r, 0.95) * 0.42);
	}
	a *= faint;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = c;
	ALPHA = a;
}
