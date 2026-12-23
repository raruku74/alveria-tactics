shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Pattern B: the board stays, the light goes. A spot on the duel, the attacker as a back-lit figure in the dark.
// Premultiplied output, so one pass can both darken the board and add light to it.

#include "portrait.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float dim = 0.0;
uniform vec2 spot = vec2(650.0, 600.0);
uniform float spot_r = 230.0;
uniform float beam = 0.0;
uniform float shown = 0.0;        // portrait fades up
uniform float scatter = 0.0;      // and leaves as square embers
uniform vec2 toward = vec2(-1.0, 0.0);
uniform float bars = 0.0;         // letterbox height
uniform float clock = 0.0;
uniform float look = -1.0;

const vec3 WARM = vec3(1.0, 0.78, 0.50);

vec4 figure(vec2 p, float px) {
	vec4 f = face(p);
	if (f.a < 0.02) {
		return vec4(0.0);
	}
	// key light from the duel, cold dusk on the far side
	float across = (p.x - face_at.x) * look / (canvas.y * 0.34);
	float lit = smoothstep(-0.95, 0.75, across);
	vec3 c = f.rgb * mix(vec3(0.34, 0.33, 0.62), vec3(1.12, 1.0, 0.88), lit);
	float rim = 1.0 - face(p + vec2(look, -0.55) * 9.0 * px).a;
	float rim2 = 1.0 - face(p + vec2(look, -0.55) * 3.5 * px).a;
	vec3 edge = mix(glow, WARM, 0.35);
	c = mix(c, edge * 1.25, (face_pixels ? 0.35 : 1.0) * clamp(rim * 0.45 + rim2 * 0.65, 0.0, 1.0) * (0.35 + 0.65 * lit));
	float inner = face_edge(p, 2.6 * px).x;
	c *= mix(face_pixels ? 1.0 : 0.45, 1.0, max(inner, rim2));
	float fade = smoothstep(canvas.y * 0.98, canvas.y * 0.66, p.y);
	return vec4(c, f.a * fade);
}

void fragment() {
	vec2 p = UV * canvas;
	float px = canvas.y / 1080.0;

	// the board goes dark except for a pool of light
	vec2 r = (p - spot) / vec2(1.30, 1.0);
	float pool = smoothstep(spot_r * 1.35, spot_r * 0.55, length(r - vec2(0.0, 18.0 * px)));
	float up = spot.y - p.y;
	float half_w = spot_r * mix(1.05, 0.34, clamp(up / (canvas.y * 0.62), 0.0, 1.0));
	float cone = smoothstep(half_w, half_w * 0.35, abs(p.x - spot.x - up * 0.16)) * step(0.0, up + spot_r * 0.4) * smoothstep(canvas.y * 0.80, 0.0, up);
	float dust = texture(noise_tex, p / (820.0 * px) + vec2(clock * 0.05, -clock * 0.09)).r;
	float shade = dim * 0.90 * (1.0 - 0.92 * pool) * (1.0 - 0.30 * cone * beam);
	vec3 night = mix(vec3(0.022, 0.020, 0.062), theme * 0.20, 0.35);
	vec3 col = night * shade;
	float alpha = shade;
	col += WARM * cone * beam * (0.03 + 0.17 * smoothstep(0.35, 0.8, dust));
	col += WARM * pool * beam * 0.025;

	// portrait, breaking into 8 px squares that stream to the target
	vec2 cell = floor(p / (8.0 * px));
	float order = hash(cell) * 0.55 + 0.45 * clamp((p.x - face_at.x) * -look / (canvas.x * 0.30) * 0.5 + 0.5, 0.0, 1.0);
	float gone = smoothstep(order - 0.05, order + 0.05, scatter * 1.1);
	vec4 f = figure(p, px);
	float back = exp(-pow(length((p - face_at - vec2(0.0, 110.0 * px)) / vec2(1.0, 1.25)) / (430.0 * px), 2.0));
	col += glow * back * shown * 0.20 * (1.0 - scatter) * (0.6 + 0.8 * dust);
	float a = f.a * shown * (1.0 - gone);
	col = mix(col, f.rgb, a);
	alpha = mix(alpha, 1.0, a);
	if (scatter > 0.0) {
		for (int i = 1; i <= 3; i++) {
			vec2 q = p - toward * canvas.x * 0.11 * float(i) * scatter * (0.6 + 0.8 * hash(floor(p / (8.0 * px)).yx + float(i)));
			vec2 c2 = floor(q / (8.0 * px));
			float on = step(0.80 + 0.05 * float(i), hash(c2 + float(i) * 7.0));
			vec4 g = figure((c2 + 0.5) * 8.0 * px, px);
			float k = on * g.a * scatter * (1.0 - scatter) * 3.2;
			col += mix(g.rgb, glow + 0.2, 0.55) * k;
		}
	}

	// embers in the air, on the pixel grid of the world
	vec2 grid = p / (4.0 * px);
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		vec2 g = grid / (30.0 + 16.0 * fi) + vec2(0.13 * clock * (1.0 + fi), clock * (0.9 + 0.5 * fi));
		vec2 id = floor(g);
		vec2 at = vec2(hash(id + fi * 3.0), hash(id.yx + 5.0 + fi)) * 0.8 + 0.1;
		vec2 dd = abs(floor((fract(g) - at) * (30.0 + 16.0 * fi)));
		float on = step(max(dd.x, dd.y), 0.5 + fi * 0.5) * step(0.62, hash(id + 11.0));
		col += mix(glow, WARM, hash(id + 2.0)) * on * dim * (0.35 + 0.6 * hash(id + 21.0));
	}

	float bar = max(step(p.y, bars), step(canvas.y - bars, p.y));
	col = mix(col, vec3(0.012, 0.010, 0.020), bar);
	alpha = mix(alpha, 1.0, bar);
	float trim = step(abs(p.y - bars - 5.0 * px), 1.1 * px) + step(abs(canvas.y - bars - 5.0 * px - p.y), 1.1 * px);
	col = mix(col, vec3(0.94, 0.79, 0.50), clamp(trim, 0.0, 1.0) * 0.75 * step(2.0 * px, bars));
	COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}
