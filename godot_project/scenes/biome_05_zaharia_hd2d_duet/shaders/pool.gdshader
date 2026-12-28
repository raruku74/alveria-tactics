shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// オアシスの水面 without a depth texture. What lies below is already coloured by its depth (sunk() in air.gdshaderinc) and carries the
// net of light; this sheet adds what the surface shows: mirrored palms and gate, sky, ripples, sparks, a bright seam at the shore.
// pool_tex (made by tools/bake.py): height of the bed, metres to things that stand in the water, metres to the shore, lamp light.
#include "air.gdshaderinc"
uniform sampler2D pool_tex : filter_linear, repeat_disable;
uniform sampler2D mirror_tex : filter_linear, repeat_disable;                 // the town seen from below the surface, see stage/mirror.gd
uniform float mirror_on = 1.0;
uniform float mirror_k = 0.42;               // how much of the surface is mirror
uniform float glint = 1.0;                   // sparks of the sun or the moon
uniform vec3 seam_light = vec3(0.9);         // colour of foam and seams
uniform vec2 chute = vec2(8.0, 11.32);       // where falling water meets the pool, x and z in metres; far away = none
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	vec2 puv = (p - pool_rect.xy) / pool_rect.zw;
	vec4 m = texture(pool_tex, puv);
	float depth = -(m.r - 0.75) * 2.0;
	float post = (m.g - 0.25) * 2.0;
	float shore = -(m.b - 0.5) * 4.0;
	float slack = smoothstep(0.02, 0.50, depth);
	float n1 = texture(noise_tex, p * 0.115 + vec2(TIME * 0.0040, 0.0)).r;
	float n2 = texture(noise_tex, p * 0.470 - vec2(0.0, TIME * 0.0090)).r;
	float breeze = smoothstep(0.40, 0.62, texture(noise_tex, p * 0.040 - vec2(TIME * 0.010, TIME * 0.004)).r);      // calm patches and patches where the wind touches down
	vec2 sw = swell(p);
	vec2 s = sw * mix(0.10, 0.24, breeze) * mix(0.5, 1.0, slack);
	float d0 = max(post, 0.0);
	float ring = exp(-d0 * 3.0);
	s += normalize(vec2(0.35, 1.0)) * sin(d0 * 24.0 - TIME * 2.4 + n1 * 5.0) * ring * 0.055;
	vec2 c = p - chute;                                              // rings from the chute that feeds the pool
	float cr = length(c);
	s += c / max(cr, 0.05) * sin(cr * 17.0 - TIME * 5.0) * exp(-cr * 0.85) * 0.12;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));
	vec3 r = reflect(-to_eye, n);
	r.y = abs(r.y);
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.4);
	float f = mirror_k * (0.13 + 2.2 * graze) * mix(0.45, 1.0, slack);
	vec3 sky = sky_in(r);
	float lamp = m.a * m.a * 5.0;
	vec3 warm = lamp * lamp_light;
	vec2 shake = vec2(sw.x * 0.016, sw.y * 0.034) * mix(0.45, 1.0, breeze);
	vec4 mir = mirrored(SCREEN_UV + shake) * 0.34 + mirrored(SCREEN_UV + shake * 1.25 + vec2(0.0, 0.0035)) * 0.26 + mirrored(SCREEN_UV + shake * 1.5 + vec2(0.0, 0.0085)) * 0.20 + mirrored(SCREEN_UV + shake * 0.8 - vec2(0.0, 0.0035)) * 0.20;
	float a_ = clamp(mir.a, 0.0, 1.0);
	vec3 surf = mix(sky, mir.rgb / max(mir.a, 0.05), a_);
	f = clamp(mix(f, f * 1.35 + 0.05 * slack, a_), 0.0, 0.92);
	// a seam of light where water meets sand and stone; it breathes
	float lap = 0.030 * sin(TIME * 0.8 + n1 * 16.0) + 0.016 * sin(TIME * 0.55 + p.x * 0.9);
	float edge = shore + lap;
	float lace = texture(noise_tex, p * 0.66 + s * 0.05 + vec2(TIME * 0.005, TIME * 0.004)).g;
	float foam = smoothstep(0.075, 0.015, abs(edge - 0.055)) * (0.45 + 0.55 * smoothstep(0.35, 0.6, n2)) * 0.75;
	foam = max(foam, smoothstep(0.030, 0.0, abs(edge - 0.30 - 0.12 * n1)) * smoothstep(0.46, 0.60, n2) * 0.35);
	foam = max(foam, smoothstep(0.07, 0.0, abs(d0 - 0.03)) * (0.35 + 0.65 * lace) * 0.7);
	foam = max(foam, smoothstep(0.55, 0.05, cr) * (0.25 + 0.9 * lace));
	// sparks
	vec3 h = normalize(to_eye - sun_dir);
	float path = pow(max(dot(normalize(vec3(h.x * 0.5, h.y, h.z * 0.5)), normalize(vec3(s.x * 1.6, 1.0, s.y * 1.6))), 0.0), 26.0);
	float spark = (twinkle(p, 0.31, 0.0) + twinkle(p, 0.19, 7.0) * 0.8) * path * path * smoothstep(0.46, 0.70, n1 + (n2 - 0.5) * 0.5) * slack * glint * (1.0 - 0.8 * a_);
	vec3 col = surf * f + seam_light * spark * 4.0;
	float lean = dot(s, normalize(vec2(-0.5, -0.86)));                           // flanks that look at the sky glow, the others fall dark
	col += (water_body * 1.4 + sky_low * 0.05) * max(lean, 0.0) * 1.6 * slack;
	float dark = clamp(-lean * 0.9, 0.0, 0.30) * slack;
	float al = clamp(f + spark + dark * (1.0 - f), 0.0, 1.0);
	col += warm * water_body * 1.1;
	vec3 white = seam_light * (0.75 + 0.35 * n2) + warm * 0.45;
	float fa = clamp(foam, 0.0, 1.0) * 0.85;
	col = mix(col, white, fa);
	al = mix(al, 1.0, fa);
	float k = veil(v_pos, eye);
	ALBEDO = mix(col / max(al, 0.02), air_color(v_pos, eye), k);
	ALPHA = clamp(al, 0.0, 1.0) * smoothstep(-0.010, 0.012, depth);
}
