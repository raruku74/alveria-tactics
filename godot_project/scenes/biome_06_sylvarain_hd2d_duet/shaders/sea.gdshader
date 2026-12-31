shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 湿原の水面 for phones: one flat sheet, no depth texture, no screen texture, no second picture of the world. The bed below is already
// coloured by its depth (sunk() in air.gdshaderinc); this sheet adds the body of the water, small waves, the sky, foam at walls and hulls and
// sparks of the sun. What stands at the water is mirrored by glass_tex: the camera never turns, so tools/bake.py traced once what every spot
// of the water throws back (a = how surely), one layer for each of the three hours.
// sea_tex: height of the ground (-4..4 m), metres to posts and hulls, metres to the shore, lamps. sky_tex: open sky.
#include "air.gdshaderinc"
uniform sampler2D sky_tex : filter_linear, repeat_disable;
uniform sampler2DArray glass_tex : filter_linear, repeat_disable;
uniform vec4 glass_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);
uniform vec2 glass_hour = vec2(1.0, 0.0);    // layer, and how far on the way to the next one
uniform float glass_k = 1.0;                 // 0: only the sky (light mode keeps the picture, it costs next to nothing)
uniform float mirror_k = 0.42;               // how much of the surface is mirror
uniform float glint = 1.0;                   // sparks of the sun
uniform float calm = 0.0;                    // 0 breeze .. 1 夕凪: the waves lie down
uniform vec3 foam_light = vec3(0.9);
uniform float foam_k = 0.22;                 // a marsh hardly foams; 1 = a harbour
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = level;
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
	float known = clamp(min(rim.x, rim.y) * 0.25, 0.0, 1.0);                       // beyond the map of the coast lies open sea
	vec4 m = mix(vec4(0.36, 1.0, 0.0, 0.0), texture(sea_tex, uv), known);
	float depth = level - (m.r - 0.5) * 8.0;
	if (depth < -0.03) {
		discard;
	}
	float open_ = mix(0.85, texture(sky_tex, uv).r, known);
	open_ = open_ * open_ * light_scale.x;
	float post = m.g * 4.0;
	float land = -(m.b - 0.5) * 16.0;                                              // metres to the nearest land
	// two sheets of small waves that drift through each other, one long swell far out
	float near_ = smoothstep(120.0, 24.0, far_);
	vec4 a4 = texture(noise_tex, p * vec2(0.150, 0.235) + vec2(TIME * 0.006, TIME * 0.009));
	vec4 b4 = texture(noise_tex, p * vec2(0.47, 0.61) + vec2(-TIME * 0.012, TIME * 0.016) + 0.37);
	float bay = mix(0.55, 1.0, smoothstep(1.0, 9.0, land)) * mix(1.0, 0.36, calm);  // between walls the water lies stiller
	vec2 s = ((a4.ba - 0.5) * 1.05 + (b4.ba - 0.5) * 0.80) * bay * mix(0.30, 1.0, near_);
	float ring = exp(-post * 3.2) * (1.0 - 0.6 * calm);
	s += vec2(sin(post * 24.0 - TIME * 2.2 + a4.r * 6.0)) * ring * 0.07;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));
	vec3 r = reflect(-to_eye, n);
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
	float lamp = m.a * m.a * light_scale.z;
	float deep = smoothstep(0.10, 1.30, depth) * 0.72 + 0.04;                      // a hand's breadth is clear as glass, beyond the drop the green begins
	vec3 body = water_body * mix(1.25, 0.62, smoothstep(1.4, 3.4, depth)) * (sky_light * open_ * 1.7 + sun_light * 0.32 * open_ + shade_floor + fire(lamp) * 0.8);
	body *= 0.88 + 0.24 * a4.r;
	// foam: a thread along rock and stone, a collar round posts and hulls. Nothing breaks in this bay
	float lace = b4.g * 0.6 + a4.g * 0.4;
	float breath = 0.045 * sin(TIME * 0.8 + p.x * 0.9 + p.y * 0.6) + (a4.r - 0.5) * 0.20;
	float edge_ = min(land, post);
	float seam = smoothstep(0.17, 0.03, abs(edge_ - 0.07 + breath * 0.7)) * (0.35 + 0.65 * smoothstep(0.42, 0.60, b4.r)) * (0.75 + 0.5 * lace);
	float beach = smoothstep(0.075, 0.012, abs(depth - 0.035 + breath * 0.25)) * smoothstep(0.40, 0.60, b4.r);
	float foam = clamp(max(seam * 0.46, beach * 0.60) * foam_k, 0.0, 1.0) * near_ * (1.0 - 0.55 * calm);
	// sparks
	vec3 h = normalize(to_eye - sun_dir);
	float path = pow(max(dot(normalize(vec3(h.x * 0.45, h.y, h.z * 0.45)), normalize(vec3(s.x * 1.4, 1.0, s.y * 1.4))), 0.0), 18.0);
	float spark = (twinkle(p, 0.37, 0.0) + twinkle(p, 0.23, 7.0) * 0.7) * path * path * smoothstep(0.47, 0.66, a4.r) * glint * smoothstep(0.35, 0.7, open_) * near_;
	float lean = dot(s, normalize(vec2(0.5, -0.86)));                              // flanks that look at the sky glow, the others fall dark
	vec3 col = mix(body, body + sky_low * open_ * 0.30, clamp(lean * 1.5, 0.0, 1.0));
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
