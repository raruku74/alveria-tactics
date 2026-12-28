shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The surface of the sea. What lies below is already coloured by its depth (tide.gdshaderinc); this sheet adds what the surface
// itself shows: the mirrored bay pulled long by the waves, the sky, foam where water meets sand, posts and rocks, and glitter.

#include "air.gdshaderinc"

uniform sampler2D sea_tex : filter_linear, repeat_disable;       // height of the bed, distance to things in the water, distance to land, slope of the bed
uniform sampler2D sealight_tex : filter_linear, repeat_disable;  // light of the lanterns on the water
uniform vec4 sea_rect = vec4(-34.0, -56.0, 96.0, 90.0);
uniform float mirror_k = 0.4;                // how much of the surface is mirror
uniform float glint = 1.0;
uniform vec3 foam_light = vec3(0.9);
uniform float surge = 0.0;                   // -1 ebbing .. 1 rising
uniform float low = 0.0;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Single lights on the water, at least two pixels wide, each with a life of its own.
float twinkle(vec2 p, float cell, mat2 to_px, float seed) {
	vec2 i = floor(p / cell);
	vec3 r = fract(sin(vec3(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9))) + seed) * 43758.5453);
	vec2 d = to_px * (p - (i + 0.5 + (r.xy - 0.5) * 0.6) * cell);
	float on = pow(max(sin(TIME * (0.9 + 1.7 * r.z) + r.x * 40.0), 0.0), 9.0);
	float size = 0.7 + 1.1 * r.y;
	return on * (smoothstep(size + 0.9, size - 0.5, length(d)) + 0.35 * exp(-abs(d.x) * 0.55 / size - abs(d.y) * 2.6) + 0.35 * exp(-abs(d.y) * 0.55 / size - abs(d.x) * 2.6));
}

void fragment() {
	vec2 p = v_pos.xz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	vec2 suv = (p - sea_rect.xy) / sea_rect.zw;
	vec4 sea = texture(sea_tex, suv);
	float slack = smoothstep(0.02, 0.60, level - sea.r);                         // the sea grows calm where it is shallow
	vec2 sw = swell(p);
	vec2 s = sw * mix(0.16, 0.42, slack);
	float n1 = texture(noise_tex, p * 0.115 + vec2(TIME * 0.0040, 0.0)).r;
	float n2 = texture(noise_tex, p * 0.470 - vec2(0.0, TIME * 0.0090)).r;
	float lap = 0.026 * sin(TIME * 0.85 + n1 * 16.0) + 0.012 * sin(TIME * 0.6 + p.x * 0.8);
	float d = level + lap - sea.r;
	float shore = d / max(sea.a, 0.14);                                          // metres to the water's edge
	float post = sea.g + (n2 - 0.5) * 0.10;
	// rings that run away from posts, rocks and hulls
	float ring = exp(-max(post, 0.0) * 3.0);
	vec2 from = vec2(dFdx(sea.g), dFdy(sea.g));
	s += normalize(vec2(0.35, 1.0)) * sin(post * 21.0 - TIME * 2.8 + n1 * 5.0) * ring * 0.10;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));                                     // slopes point downhill
	vec3 r = reflect(-to_eye, n);
	r.y = abs(r.y);
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.2);
	float f = mirror_k * (0.16 + 2.3 * graze) * mix(0.55, 1.0, slack);

	// mirror: the sky, and over it the bay; waves pull it long towards the eye
	vec3 sky = sky_in(r);
	float sl = texture(sealight_tex, suv).r;
	vec3 warm = sl * sl * 5.0 * lamp_light;
	vec2 shake = vec2(sw.x * 0.022, sw.y * 0.045);
	vec4 mir = vec4(0.0);
	float all = 0.0;
	for (int i = 0; i < 8; i++) {
		float q = float(i) - 2.5;                                                // more below the thing than above it
		float w = exp(-q * q * 0.10);
		mir += mirrored_at(v_pos, VIEW_MATRIX, PROJECTION_MATRIX, shake * (0.55 + 0.11 * float(i)) + vec2(0.0, q * 0.0085 * (0.25 + 0.75 * slack))) * w;
		all += w;
	}
	mir /= all;
	float a_ = clamp(mir.a, 0.0, 1.0);
	vec3 surf = mix(sky, mir.rgb / max(mir.a, 0.05), a_);
	f = clamp(mix(f, f * 1.45 + 0.05, a_), 0.0, 0.92);

	// foam: lace that breathes at the edge of the sand, collars round posts and rocks, a thin line that the last wave left behind
	float lace = texture(noise_tex, p * 0.62 + s * 0.05 + vec2(TIME * 0.006, TIME * 0.004)).g * 0.62 + texture(noise_tex, p * 1.37 - vec2(TIME * 0.007, 0.0)).g * 0.50;
	float reach = 0.10 + 0.30 * smoothstep(0.35, 0.70, n1) + 0.16 * abs(surge);
	float level_sand = 1.0 - smoothstep(0.05, 0.20, sea.a);                      // over level sand the front comes as thin seams, not as a sheet of foam
	float front = smoothstep(reach, 0.0, shore) * mix(1.0, 0.55, level_sand);
	reach *= 0.35 + 1.5 * smoothstep(0.36, 0.66, texture(noise_tex, p * 0.29 + vec2(TIME * 0.003, 0.0)).r);
	front = smoothstep(reach, 0.0, shore) * mix(1.0, 0.55, level_sand);
	float foam = clamp(front * 1.05 + lace * smoothstep(reach * 3.6, 0.0, shore) * 1.3 - 0.42, 0.0, 1.0) * smoothstep(-0.006, 0.012, d);
	float back = reach * 2.1 + 0.12 * sin(TIME * 0.6 + n1 * 12.0);
	foam = max(foam, smoothstep(0.045, 0.0, abs(shore - back)) * smoothstep(0.42, 0.60, n2) * 0.55 * (1.0 - level_sand));
	float collar = 0.05 + 0.13 * smoothstep(0.40, 0.66, texture(noise_tex, p * 0.24 + vec2(TIME * 0.012, TIME * 0.010)).r);
	foam = max(foam, clamp(smoothstep(collar + 0.14, collar - 0.05, post) * (lace * 1.5 - 0.10), 0.0, 0.8) * smoothstep(-0.25, -0.05, sea.g));
	foam = max(foam, lace * smoothstep(0.40, 0.0, abs(post - 0.28)) * ring * 0.45);
	float caps = smoothstep(0.62, 0.95, lace) * smoothstep(0.56, 0.74, n1) * slack * 0.22;
	foam = max(foam, caps);

	// glitter: waves that throw the sun straight into the eye. It gathers where the sun stands over the sea, in drifting fields
	vec3 h = normalize(to_eye - sun_dir);
	float path = pow(max(dot(normalize(vec3(h.x * 0.50, h.y, h.z * 0.50)), normalize(vec3(s.x * 1.4, 1.0, s.y * 1.4))), 0.0), 26.0);
	float field = smoothstep(0.42, 0.72, n1 + (n2 - 0.5) * 0.5) * slack * glint;
	mat2 to_px = inverse(mat2(dFdx(p), dFdy(p)));
	float spark = (twinkle(p, 0.31, to_px, 0.0) + twinkle(p, 0.19, to_px, 7.0) * 0.8) * path * field;
	float sheen = pow(path, 6.0) * field * 0.35;
	vec3 shine = foam_light * (spark * 5.0 + sheen);
	spark += sheen * 0.4;

	vec3 c = surf * f + shine;
	float lean = dot(s, normalize(vec2(-0.55, -0.83)));                          // flanks that look at the sky glow, the others fall dark
	c += (water_body * 1.6 + sky_low * 0.05) * max(lean, 0.0) * 1.7 * slack;
	float dark = clamp(-lean * 0.9, 0.0, 0.35) * slack;
	float al = clamp(f + spark + dark * (1.0 - f), 0.0, 1.0);
	c += warm * water_body * 1.2;
	vec3 white = foam_light * (0.70 + 0.35 * n2) + warm * 0.55;
	float fa = clamp(foam, 0.0, 1.0) * 0.94;
	c = mix(c, white, fa);
	al = mix(al, 1.0, fa);
	float k = veil(v_pos, eye);
	c = mix(c, haze_color, k);
	al = mix(al, 1.0, k);
	ALBEDO = c / max(al, 0.02);
	ALPHA = al * smoothstep(-0.012, 0.004, d);
}
