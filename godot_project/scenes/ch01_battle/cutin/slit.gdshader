shader_type canvas_item;
render_mode unshaded;

// Pattern A: a slit of light across the dark. First only the eyes, then it tears open.

#include "portrait.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 centre = vec2(960.0, 500.0);
uniform vec2 along = vec2(0.978, -0.208);  // direction of the slit
uniform float half_h = 90.0;
uniform float sweep = 1.0;                 // the first line runs in from the left
uniform float dark = 0.0;
uniform float pop = 0.0;                   // 1: the head may break out of the upper edge
uniform float heat = 1.0;                  // brightness of the edges
uniform float run = 0.0;                   // streaks have travelled this far
uniform float flash = 0.0;

const vec3 GOLD = vec3(1.0, 0.80, 0.42);

void fragment() {
	vec2 p = UV * canvas;
	vec2 n = vec2(-along.y, along.x);
	vec2 r = p - centre;
	float a = dot(r, along);
	float s = dot(r, n);
	float px = canvas.y / 1080.0;

	float torn = texture(noise_tex, vec2(a / (900.0 * px) + run * 0.35, 0.13 + step(0.0, s) * 0.4)).r - 0.5;
	float fine = texture(noise_tex, vec2(a / (210.0 * px) + run * 0.9, 0.71 + step(0.0, s) * 0.2)).r - 0.5;
	float open_k = clamp(half_h / (90.0 * px), 0.0, 1.0);
	float edge = half_h + (torn * 16.0 + fine * 7.0) * px * open_k;
	float d = abs(s) - edge;                                   // < 0 inside
	float reach = step(a, (sweep * 2.2 - 1.1) * canvas.x * 0.6);

	// the world outside
	vec3 col = mix(vec3(0.012, 0.010, 0.030), theme * 0.16, 0.5);
	float alpha = dark * (0.62 + 0.24 * smoothstep(0.0, 420.0 * px, abs(s)));

	// inside: cloth-deep theme colour, light rushing past
	float inside = smoothstep(0.8, -0.8, d);
	float v = s / max(half_h, 1.0);
	vec3 band = mix(theme * 0.26, theme * 1.05 + glow * 0.05, smoothstep(1.1, -0.9, v));
	float lane = floor(s / (5.0 * px));
	float streak = texture(noise_tex, vec2(a / (2600.0 * px) + run * (0.7 + 0.6 * hash(vec2(lane, 3.0))), hash(vec2(lane, 1.0)))).r;
	streak = smoothstep(0.60, 0.80, streak);
	band += (glow * 0.62 + GOLD * 0.16) * streak * (0.14 + 0.50 * hash(vec2(lane, 9.0)));
	float soft = texture(noise_tex, vec2(a / (1500.0 * px) + run * 0.5, s / (900.0 * px))).r;
	band += glow * 0.13 * smoothstep(0.45, 0.85, soft);
	vec4 f = face(p);
	vec2 e = face_edge(p, 3.2 * px);
	float rim = f.a * (1.0 - e.x);                              // pale fringe of the cut-out becomes a rim light
	vec3 skin = f.rgb * mix(1.0, 0.86, smoothstep(0.1, 1.0, v));
	skin = mix(skin, glow * 0.75 + 0.22, face_pixels ? 0.0 : rim * 0.62);
	float shade = face(p - along * 16.0 * px - n * 10.0 * px).a * (1.0 - f.a);
	band *= 1.0 - 0.45 * shade;
	band = mix(band, skin, f.a);
	col = mix(col, band, inside);
	alpha = max(alpha, inside);

	// hair and shoulders in front of the upper edge
	float over = f.a * pop * step(s, 0.0) * step(0.0, d) * smoothstep(half_h + 200.0 * px * pop, half_h + 190.0 * px * pop, -s);

	// burning edges
	float ad = abs(d);
	float core = smoothstep(4.6 * px, 1.4 * px, ad);
	float halo = exp(-ad / (13.0 * px)) * 0.85 + exp(-ad / (52.0 * px)) * 0.34;
	float hair_line = smoothstep(1.6 * px, 0.4 * px, abs(ad - 21.0 * px)) * step(0.0, d) * 0.6 * open_k;
	float front = 1.0 - f.a * pop * step(s, 0.0);               // the head stands before the upper edge
	core *= front;
	halo *= front;
	hair_line *= front;
	vec3 fire = mix(GOLD, glow, 0.30) * halo * heat + vec3(1.0, 0.98, 0.90) * core * heat + GOLD * hair_line;
	float lit = clamp(max(max(core, halo * 0.9), hair_line) * heat, 0.0, 1.0);
	col = col * alpha * (1.0 - core * reach) + fire * reach;
	alpha = clamp(alpha + lit * reach * (1.0 - alpha), 0.0, 1.0);
	col = mix(col, skin, over);
	alpha = max(alpha, over);
	col += flash * vec3(1.0, 0.98, 0.94) * alpha;
	COLOR = vec4(col / max(alpha, 0.001), alpha);
}
