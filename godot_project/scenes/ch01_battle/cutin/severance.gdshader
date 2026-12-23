shader_type canvas_item;
render_mode unshaded;

// Pattern C: ink, paper and one colour. The finished picture is cut in two and the board shows through.

#include "portrait.gdshaderinc"

uniform sampler2D hitsu_tex : filter_linear, repeat_disable;
uniform sampler2D satsu_tex : filter_linear, repeat_disable;
uniform vec3 ink : source_color = vec3(0.05, 0.04, 0.08);
uniform vec3 paper : source_color = vec3(0.98, 0.95, 0.89);
uniform bool close_up = false;     // first frames: eyes only, on paper
uniform bool negative = false;
uniform vec3 hitsu_box = vec3(360.0, 540.0, 1000.0); // centre, side
uniform vec3 satsu_box = vec3(1560.0, 540.0, 1000.0);
uniform float written = 0.0;       // 0..1 per character, 2 = both done
uniform vec2 cut_at = vec2(960.0, 660.0);
uniform vec2 cut_dir = vec2(0.9, -0.43);
uniform float line = 0.0;          // the blade has crossed this much of the screen
uniform float part = 0.0;          // canvas pixels between the halves
uniform float slide = 0.0;
uniform float grain = 0.0;         // changes every drawing, 12 per second

float brush(sampler2D tex, vec3 box, vec2 p, float progress) {
	vec2 q = (p - box.xy) / box.z + 0.5;
	if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) {
		return 0.0;
	}
	vec4 c = textureLod(tex, q, 0.0);
	return smoothstep(0.30, 0.62, c.a) * step(c.r, progress);
}

float rays(vec2 p, vec2 from, float count, float calm, float seed) {
	vec2 r = p - from;
	float ang = atan(r.y, r.x) / 6.2831853 + 0.5;
	float lane = floor(ang * count);
	float w = hash(vec2(lane, seed));
	float inside = abs(fract(ang * count) - 0.5) * 2.0;
	float start = calm * (0.75 + 0.7 * hash(vec2(lane, seed + 4.0)));
	float grow = clamp((length(r) - start) / (canvas.y * 0.75), 0.0, 1.0);
	return step(0.42, w) * step(inside, grow * (0.35 + 0.65 * w));
}

void fragment() {
	vec2 p = UV * canvas;
	float px = canvas.y / 1080.0;
	vec2 n = vec2(-cut_dir.y, cut_dir.x);
	float side = dot(p - cut_at, n) < 0.0 ? -1.0 : 1.0;
	float alpha = 1.0;
	if (part > 0.0) {
		vec2 off = n * part * 0.5 + cut_dir * slide;
		vec2 low = p - off;
		vec2 high = p + off;
		if (dot(low - cut_at, n) > 0.0) {
			p = low;
			side = 1.0;
		} else if (dot(high - cut_at, n) < 0.0) {
			p = high;
			side = -1.0;
		} else {
			alpha = 0.0;
		}
	}
	float wound = abs(dot(p - cut_at, n));

	vec3 ground = close_up ? paper : ink;
	vec3 ink_c = ink;
	vec3 paper_c = paper;
	vec3 lively = glow;

	vec3 col = ground;
	vec2 heart = face_at + vec2(0.0, 40.0 * px);
	float ray = rays(p, heart, 150.0, (close_up ? 620.0 : 400.0) * px, grain);
	col = mix(col, close_up ? ink_c : theme * 0.95, ray);
	if (!close_up) {
		float word = max(brush(hitsu_tex, hitsu_box, p, written), brush(satsu_tex, satsu_box, p, written - 1.0));
		col = mix(col, lively, word);
	}

	// the figure in three tones; lines stay sharp at any size because they are re-cut here
	vec4 f = face(p);
	vec2 e = face_edge(p, (close_up ? 5.0 : 6.5) * px);
	if (!close_up) {
		col = mix(col, ink_c, smoothstep(0.35, 0.65, e.y));
	}
	float lum = dot(f.rgb, vec3(0.30, 0.59, 0.11));
	lum = mix(lum, 0.0, face_pixels ? 0.0 : (1.0 - smoothstep(0.2, 0.95, e.x)) * 0.75); // pale fringe -> ink contour
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / (8.0 * px);
	float dotted = length(fract(g) - 0.5);
	float mid = smoothstep(0.24, 0.50, lum);
	float tone = smoothstep(0.05, -0.05, dotted - (0.12 + 0.62 * mid));
	vec3 fig = mix(ink_c, lively, tone);
	fig = mix(ink_c, fig, smoothstep(0.17, 0.21, lum));
	fig = mix(fig, paper_c, smoothstep(0.50, 0.54, lum));
	col = mix(col, fig, smoothstep(0.4, 0.6, f.a));
	if (negative) {
		col = paper + ink - col;
	}

	// the blade
	float run = dot(p - cut_at, cut_dir) / canvas.x;
	float passed = step(run, line * 1.5 - 0.75);
	float lens = max(0.0, 1.0 - abs(run) * 1.1);
	col = mix(col, vec3(1.0), passed * smoothstep(7.0 * px, 4.0 * px, wound / max(lens, 0.05)));
	col = mix(col, ink, passed * smoothstep(15.0 * px, 12.0 * px, wound) * step(8.0 * px, wound) * 0.9);
	COLOR = vec4(col, alpha);
}
