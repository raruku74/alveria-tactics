shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 草原の川 for phones: a ribbon along the course of the river, no depth texture, no screen texture, no second picture of the world. The bed below is already
// coloured by its depth (sunk() in air.gdshaderinc); this sheet adds the body of the water, waves that follow every bend, white water behind stones, the sky
// and sparks of the sun. What stands at the water is mirrored by glass_tex: the camera never turns, so tools/bake.py traced once what every spot
// of the water throws back (a = how surely), one layer for each of the three hours.
// The ribbon: UV = metres from its middle, metres down the river; UV2.x = half its width; NORMAL = the way it runs.
// sea_tex: height of the ground (-12..4 m), metres to stones, metres to the shore, lamps. sky_tex: open sky. Beyond them the ribbon itself knows where the banks are.
#include "air.gdshaderinc"
uniform sampler2D sky_tex : filter_linear, repeat_disable;
uniform sampler2DArray glass_tex : filter_linear, repeat_disable;
uniform vec4 glass_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);
uniform vec2 glass_hour = vec2(1.0, 0.0);    // layer, and how far on the way to the next one
uniform float glass_k = 1.0;                 // 0: only the sky (light mode keeps the picture, it costs next to nothing)
uniform float mirror_k = 0.42;               // how much of the surface is mirror
uniform float glint = 1.0;                   // sparks of the sun
uniform float veil_ = 0.03;                  // how much of its own colour even a hand's breadth of water has: more in the evening, when the bed lies dark
uniform float calm = 0.0;                    // 0 rushing water .. 1 a still pool
uniform float speed = 0.85;                   // metres a second
uniform vec3 foam_light = vec3(0.9);
uniform float foam_k = 1.0;                  // white water: 0 none .. 1 a torrent
varying vec3 v_pos;
varying vec3 v_way;                          // x, z the way the river runs here, y half its width
varying float v_shade;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = level;
	v_way = vec3(NORMAL.x, UV2.x, NORMAL.z);
	v_shade = cloud_shade(v_pos.xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_pos, 1.0);
}

float twinkle(vec2 p, float cell, float seed) {
	vec2 i = floor(p / cell);
	vec3 r = fract(sin(vec3(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9))) + seed) * 43758.5453);
	mat2 to_px = inverse(mat2(dFdx(p), dFdy(p)));
	vec2 d = to_px * (p - (i + 0.5 + (r.xy - 0.5) * 0.6) * cell);
	float on = pow(max(sin(TIME * (0.9 + 1.7 * r.z) + r.x * 40.0), 0.0), 9.0);
	float size = 0.7 + 0.9 * r.y;
	return on * (smoothstep(size + 0.9, size - 0.5, length(d)) + 0.3 * exp(-abs(d.x) * 0.55 / size - abs(d.y) * 2.6) + 0.3 * exp(-abs(d.y) * 0.55 / size - abs(d.x) * 2.6));
}

void fragment() {
	vec2 p = v_pos.xz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	float far_ = distance(v_pos, eye);
	vec2 uv = (p - sea_rect.xy) / sea_rect.zw;
	vec2 rim = min(uv, 1.0 - uv) * sea_rect.zw;
	float side_ = v_way.y - abs(UV.x);                                             // metres to the bank, as the ribbon knows it
	vec4 m = vec4(0.5 + (level - clamp(side_ * 0.55, -0.3, 1.2) + 4.0) / 16.0, 1.0, 0.5 - side_ / 16.0, 0.0);
	float known = clamp(min(rim.x, rim.y) * 0.5, 0.0, 1.0);
	float open_ = 1.05;
	if (known > 0.0) {
		m = mix(m, texture(sea_tex, uv), known);
		open_ = mix(open_, texture(sky_tex, uv).r * texture(sky_tex, uv).r * light_scale.x, known);
	}
	float depth = level - ((m.r - 0.5) * 16.0 - 4.0);
	if (depth < -0.03) {
		discard;
	}
	float post = m.g * 4.0;
	float land = -(m.b - 0.5) * 16.0;                                              // metres to the nearest land
	// two sheets of small waves that run down the stream at different speeds, drawn out along it
	float near_ = smoothstep(120.0, 24.0, far_);
	float ford_ = smoothstep(0.55, 0.20, depth) * smoothstep(0.35, 0.9, land);       // over a shallow bed the water runs quick and broken: one sees where to ride through
	float quick = speed;
	vec2 along = normalize(v_way.xz);
	mat2 lay = mat2(vec2(along.y, along.x), vec2(-along.x, along.y));                // x across the stream, y down it
	vec2 q = UV;
	vec4 a4 = texture(noise_tex, vec2(q.x * 0.52, (q.y - TIME * quick) * 0.205));
	vec4 b4 = texture(noise_tex, vec2(q.x * 1.45, (q.y - TIME * quick * 1.35) * 0.62) + 0.37);
	float bay = mix(0.60, 1.0, smoothstep(0.1, 0.9, land)) * mix(1.0, 0.30, calm);  // at its banks the water lies stiller
	vec2 s = ((a4.ba - 0.5) * 0.55 + (b4.ba - 0.5) * 0.60) * bay * mix(0.30, 1.0, near_);
	float ring = exp(-post * 3.2) * (1.0 - 0.6 * calm);
	s += vec2(sin(post * 24.0 - TIME * 2.2 + a4.r * 6.0)) * ring * 0.07;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));
	vec3 r = reflect(-to_eye, normalize(vec3(s.x * 0.45, 1.0, s.y * 0.45)));
	r.y = abs(r.y);
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.0);
	float f = mirror_k * (0.20 + 1.9 * graze);
	vec3 surf = sky_in(r) * mix(0.45, 1.0, clamp(open_, 0.0, 1.0));
	vec2 guv = (p - glass_rect.xy) / glass_rect.zw;
	if (guv.x > 0.0 && guv.x < 1.0 && guv.y > 0.0 && guv.y < 1.0 && glass_k > 0.0) {
		vec2 way = normalize(to_eye.xz);                                               // waves stretch a mirrored picture along the line of sight
		vec2 lie = (way * dot(s, way) * 1.55 + vec2(-way.y, way.x) * dot(s, vec2(-way.y, way.x)) * 0.55) * 0.95;
		vec4 g = texture(glass_tex, vec3((p + lie - glass_rect.xy) / glass_rect.zw, glass_hour.x));
		if (glass_hour.y > 0.01) {
			g = mix(g, texture(glass_tex, vec3((p + lie - glass_rect.xy) / glass_rect.zw, glass_hour.x + 1.0)), glass_hour.y);
		}
		vec2 ge = min(guv, 1.0 - guv) * glass_rect.zw;
		float seen = g.a * glass_k * clamp(min(ge.x, ge.y) * 0.5, 0.0, 1.0);
		surf = mix(surf, g.rgb * g.rgb * 4.0, seen);
		f = mix(f, f * 1.05 + 0.03, seen);
	}
	f = clamp(f, 0.0, 0.88);
	// seen flat, half of every wave leans away from the light sky: long dark strokes between bright ones, or the river would look like sand
	float stroke = texture(noise_tex, vec2(dot(p, vec2(to_eye.z, -to_eye.x)) * 0.16, dot(p, to_eye.xz) * 0.85 - TIME * 0.10)).r * 0.6 + b4.r * 0.4;
	float flat_ = smoothstep(0.42, 0.14, to_eye.y);
	float dark_ = smoothstep(0.36, 0.60, stroke);
	surf = mix(surf, mix(surf * 1.35, surf * vec3(0.16, 0.20, 0.30) + water_body * (sky_light + vec3(0.25)) * 1.1, dark_), flat_ * (1.0 - calm) * near_);
	float lamp = m.a * m.a * light_scale.z;
	float deep = smoothstep(0.08, 1.00, depth) * (0.83 - veil_) + veil_;                      // a hand's breadth is clear as glass, below that the green of the river begins
	vec3 body = water_body * mix(1.25, 0.62, smoothstep(1.4, 3.4, depth)) * (sky_light * open_ * 1.7 + sun_light * 0.32 * open_ * v_shade + shade_floor + fire(lamp) * 0.8);
	body *= 0.88 + 0.24 * a4.r;
	// white water: a collar round every boulder, a long tail below it, streaks in the race between them, a thread along the banks
	float lace = b4.r * 0.6 + a4.r * 0.4;
	float tail = 0.0;
	for (int i = 1; i <= 3; i++) {
		float up_ = float(i) * 0.42;
		tail = max(tail, known * smoothstep(0.14, 0.0, texture(sea_tex, uv - along * up_ / sea_rect.zw).g * 4.0) * (1.0 - up_ * 0.55));
	}
	float edge_ = min(land, post);
	float seam = smoothstep(0.20, 0.02, edge_ + (a4.r - 0.5) * 0.30);
	float fleck = texture(noise_tex, vec2(q.x * 1.9, (q.y - TIME * quick * 1.2) * 0.80)).r * 0.55 + b4.r * 0.45;
	float race = smoothstep(0.58, 0.70, lace) * smoothstep(0.05, 0.45, land);
	float foam = clamp(max(seam * 0.50, max(tail * 0.50, race * (0.04 + 0.60 * ford_))) * smoothstep(0.46, 0.62, fleck + 0.04) * foam_k, 0.0, 1.0) * near_ * (1.0 - 0.75 * calm) * clamp(to_eye.y * 3.2 - 0.25, 0.04, 1.0);
	// sparks
	vec3 h = normalize(to_eye - sun_dir);
	float path = pow(max(dot(normalize(vec3(h.x * 0.45, h.y, h.z * 0.45)), normalize(vec3(s.x * 1.4, 1.0, s.y * 1.4))), 0.0), 18.0);
	float spark = (twinkle(p, 0.37, 0.0) + twinkle(p, 0.23, 7.0) * 0.7) * path * path * smoothstep(0.47, 0.66, a4.r) * glint * v_shade * smoothstep(0.35, 0.7, open_) * near_;
	float lean = dot(s, normalize(vec2(0.5, -0.86)));                              // flanks that look at the sky glow, the others fall dark
	vec3 col = mix(body, body + sky_low * open_ * 0.30, clamp(lean * 1.5, 0.0, 1.0) * clamp(to_eye.y * 3.0, 0.15, 1.0));
	col *= 1.0 - clamp(-lean * 1.1, 0.0, 0.32);
	float al = deep * 0.95;
	col = mix(col * al, surf, f);
	al = f + al * (1.0 - f);
	col += foam_light * spark * 4.0;
	al = clamp(al + spark, 0.0, 1.0);
	vec3 white = foam_light * (0.35 + 0.75 * open_) + fire(lamp) * 0.7;
	col = mix(col, white, foam * 0.86);
	al = mix(al, 1.0, foam * 0.86);
	vec4 air = airy(v_pos, eye);
	ALBEDO = mix(col / max(al, 0.02), air.rgb, air.a);
	ALPHA = clamp(mix(al, 1.0, air.a * 0.9), 0.0, 1.0) * smoothstep(-0.012, 0.014, depth);
}
