shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 川の水面 without a depth texture. The bed is already coloured by its depth (sunk() in air.gdshaderinc); this sheet adds the body of the
// water, the current, mirrored bridge and sky, foam at piers, stones and banks, sparks of the sun. Its height is the uniform `level`: move
// it and shores, foam and colours follow, because river_tex knows the height of the ground everywhere.
// river_tex: height (-2..2 m), metres to things that stand in the water, metres to the shore at mean water, lamps. flow_tex: direction, speed, open sky.
#include "air.gdshaderinc"
uniform sampler2D flow_tex : filter_linear, repeat_disable;
uniform sampler2D mirror_tex : filter_linear, repeat_disable;                 // the town seen from below the surface, see stage/mirror.gd
uniform float mirror_on = 1.0;
uniform float mirror_k = 0.42;               // how much of the surface is mirror
uniform float glint = 1.0;                   // sparks of the sun
uniform vec3 foam_light = vec3(0.9);
uniform float current = 1.0;                 // how fast it runs: 1 mean water, 1.9 flood, 0.45 low
uniform float run = 0.0;                     // metres the river has run so far (stage/stage.gd adds them up, so a change of speed never jumps)
uniform vec4 wheel = vec4(0.0, 0.0, 0.0, 0.0);       // where a water wheel dips in: x, z, half length, strength
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos.y = level;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_pos, 1.0);
}

vec4 mirrored(vec2 at) {
	at.y = 1.0 - at.y;                                                          // the mirror camera hangs upside down below the surface
	return textureLod(mirror_tex, clamp(at, vec2(0.002), vec2(0.998)), 0.0) * mirror_on;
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
	vec2 uv = (p - river_rect.xy) / river_rect.zw;
	vec4 m = texture(river_tex, uv);
	vec4 fl = texture(flow_tex, uv);
	float depth = level - (m.r - 0.5) * 4.0;
	if (depth < -0.03 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	float post = m.g * 4.0;
	vec2 rise = vec2(dFdx(depth), dFdy(depth)) / max(vec2(length(dFdx(p)), length(dFdy(p))), vec2(1e-4));       // how steeply the bed falls, metres for a metre
	float bank = clamp(length(rise) / 0.30, 0.18, 1.0);                           // on a flat bed the seam of foam would grow into a sheet
	vec2 dir = fl.xy * 2.0 - 1.0;
	float swift = fl.z * 2.0 * smoothstep(0.0, 0.30, depth) + 0.15;
	float shallow = smoothstep(0.42, 0.08, depth);
	// the pattern rides along the current in two turns that fade into each other, so it never tears where the river bends
	float a_ = fract(run * 0.30), b_ = fract(run * 0.30 + 0.5);
	float w = abs(a_ - 0.5) * 2.0;
	vec2 step_ = dir * swift * 3.33;
	vec2 pa = p - step_ * (a_ - 0.5), pb = p - step_ * (b_ - 0.5) + 3.7;
	vec4 ra = texture(noise_tex, vec2(pa.x * 0.30, pa.y * 0.105)), rb = texture(noise_tex, vec2(pb.x * 0.30, pb.y * 0.105));
	vec4 fa = texture(noise_tex, vec2(pa.x * 0.86, pa.y * 0.36) + 0.3), fb = texture(noise_tex, vec2(pb.x * 0.86, pb.y * 0.36) + 0.3);
	vec4 r4 = mix(ra, rb, w), f4 = mix(fa, fb, w);
	float slack = smoothstep(0.02, 0.45, depth);
	float near_ = smoothstep(95.0, 22.0, far_);
	vec2 s = ((r4.ba - 0.5) * 0.9 + (f4.ba - 0.5) * (0.55 + 0.9 * shallow)) * mix(0.35, 1.0, slack) * (0.42 + 0.33 * current) * near_;
	float ring = exp(-post * 2.6);
	s += dir * sin(post * 21.0 - run * 5.0 + r4.r * 5.0) * ring * 0.10;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));
	vec3 r = reflect(-to_eye, n);
	r.y = abs(r.y);
	float open_ = fl.w * fl.w * light_scale.x;
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.2);
	float f = mirror_k * (0.16 + 2.1 * graze) * mix(0.35, 1.0, slack);
	vec3 surf = sky_in(r) * mix(0.35, 1.0, clamp(open_, 0.0, 1.0));
	vec2 shake = vec2(dot(s, vec2(0.866, 0.5)) * 0.030, dot(s, vec2(-0.5, 0.866)) * 0.060) * near_;
	vec4 mir = mirrored(SCREEN_UV + shake) * 0.34 + mirrored(SCREEN_UV + shake * 1.25 + vec2(0.0, 0.0035)) * 0.26 + mirrored(SCREEN_UV + shake * 1.5 + vec2(0.0, 0.0085)) * 0.20 + mirrored(SCREEN_UV + shake * 0.8 - vec2(0.0, 0.0035)) * 0.20;
	float seen = clamp(mir.a, 0.0, 1.0) * near_;
	surf = mix(surf, mir.rgb / max(mir.a, 0.05), seen);
	f = clamp(mix(f, f * 1.35 + 0.06 * slack, seen), 0.0, 0.88) * (1.0 - 0.80 * murk);
	float lamp = m.a * m.a * light_scale.z;
	vec3 body = mix(water_body, vec3(0.330, 0.205, 0.092), murk * 0.92) * (sky_light * open_ * 1.9 + sun_light * 0.30 * open_ + shade_floor + fire(lamp) * 0.8 + embers(v_pos, vec3(0.0, 1.0, 0.0)) * 0.6);
	body *= 0.86 + 0.30 * r4.r;
	float thick = 1.0 - exp(-max(depth, 0.0) * mix(0.95, 3.4, murk));
	// foam: a seam on the bank, collars and wakes at piers and stones, broken water on the ford
	float lace = f4.g * 0.6 + r4.g * 0.4;
	float net = smoothstep(0.30, 0.62, texture(noise_tex, mix(pa, pb, step(0.5, w)) * vec2(0.55, 0.30)).g * 0.55 + f4.g * 0.45);          // foam hangs together in threads
	float fuzz = (r4.r - 0.5) * 0.10 + 0.018 * sin(TIME * 0.9 + p.x * 1.3 + p.y * 0.7);
	float seam = smoothstep(0.070, 0.012, abs(depth - 0.030 + fuzz * 0.4)) * (0.35 + 0.65 * smoothstep(0.40, 0.62, f4.r));
	float collar = smoothstep(0.17, 0.02, post) * (0.30 + 0.95 * lace) * smoothstep(0.05, 0.4, swift);
	float broken = shallow * smoothstep(0.02, 0.10, depth) * smoothstep(0.56, 0.78, f4.r * 0.62 + r4.r * 0.38 + 0.11 * (current - 1.0) + 0.05 * fl.z) * (0.45 + 0.9 * lace);
	float wake = smoothstep(1.7, 0.1, post) * smoothstep(0.58, 0.80, r4.r + 0.07 * current) * 0.45 * smoothstep(0.35, 0.8, swift);
	float churn = 0.0;
	if (wheel.w > 0.001) {
		vec2 q = p - wheel.xy;
		churn = smoothstep(1.1, 0.0, length(q / vec2(wheel.z, 0.75 + 1.4 * step(0.0, q.y)))) * wheel.w * (0.35 + 1.0 * lace) * smoothstep(0.36, 0.55, f4.r + 0.1);
	}
	float crest = smoothstep(0.62, 0.80, f4.r + 0.06 * murk) * murk * 0.40 * slack;
	broken *= 0.25 + 0.95 * net;
	wake *= 0.25 + 0.95 * net;
	crest *= 0.20 + 0.95 * net;
	float foam = clamp(max(max(seam * 0.70 * bank, collar), max(max(broken * 0.85, wake), max(churn, crest))), 0.0, 1.0) * near_;
	// sparks
	vec3 h = normalize(to_eye - sun_dir);
	float path = pow(max(dot(normalize(vec3(h.x * 0.5, h.y, h.z * 0.5)), normalize(vec3(s.x * 1.4, 1.0, s.y * 1.4))), 0.0), 22.0);
	float spark = (twinkle(p, 0.31, 0.0) + twinkle(p, 0.19, 7.0) * 0.8) * path * path * smoothstep(0.44, 0.66, r4.r) * slack * glint * (1.0 - 0.8 * seen) * smoothstep(0.35, 0.7, open_);
	float lean = dot(s, normalize(vec2(0.5, -0.86)));                            // flanks that look at the sky glow, the others fall dark
	vec3 col = mix(body, body + sky_low * open_ * 0.35, clamp(lean * 1.6, 0.0, 1.0));
	col *= 1.0 - clamp(-lean * 1.3, 0.0, 0.38);
	float al = thick * 0.88;
	col = mix(col * al, surf, f);
	al = f + al * (1.0 - f);
	float hint = clamp(lean * 0.9, 0.0, 0.25) * (1.0 - al);
	col += sky_low * open_ * hint;
	al += hint;
	col += foam_light * spark * 4.0;
	al = clamp(al + spark, 0.0, 1.0);
	vec3 white = (foam_light * (0.35 + 0.75 * open_) + fire(lamp) * 0.7 + embers(v_pos, vec3(0.0, 1.0, 0.0)) * 0.4) * mix(vec3(1.0), vec3(0.88, 0.78, 0.62), murk * 0.7);
	col = mix(col, white, foam * 0.88);
	al = mix(al, 1.0, foam * 0.88);
	vec4 air = airy(v_pos, eye);
	ALBEDO = mix(col / max(al, 0.02), air.rgb, air.a);
	ALPHA = clamp(mix(al, 1.0, air.a * 0.9), 0.0, 1.0) * smoothstep(-0.012, 0.014, depth);
}
