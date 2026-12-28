shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The surface of the sea. What lies below is already coloured by its depth (matter.gdshader); this sheet adds what the surface
// itself shows: the mirrored bay, the sky, foam where the water meets sand, posts and rocks, glints, and the trails of the lanterns.

#include "air.gdshaderinc"

uniform sampler2D sea_tex : filter_linear, repeat_disable;       // height of the bed, distance to things in the water, distance to land, slope of the bed
uniform vec4 sea_rect = vec4(-14.0, -22.0, 56.0, 50.0);
uniform float mirror_k = 0.4;                // how much of the surface is mirror
uniform float glint = 1.0;
uniform vec3 foam_light = vec3(0.9);
uniform float surge = 0.0;                   // -1 ebbing .. 1 rising
uniform vec4 lamps[12];                      // xyz, strength
uniform int lamp_count = 0;
uniform float low = 0.0;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return soft(p * vec2(0.060, 0.115) + vec2(TIME * 0.0048, TIME * 0.0070)) * 0.62 + soft(p * vec2(0.17, 0.29) - vec2(TIME * 0.0085, TIME * 0.0050)) * 0.38;
}

void fragment() {
	float grid = px_per_m < 26.0 ? 20.0 : 40.0;
	vec2 p = (floor(v_pos.xz * grid) + 0.5) / grid;
	vec2 suv = (p - sea_rect.xy) / sea_rect.zw;
	vec4 sea = texture(sea_tex, suv);
	float n1 = soft(p * 0.42 + vec2(TIME * 0.010, 0.0));
	float n2 = soft(p * 1.35 - vec2(0.0, TIME * 0.012));
	float lap = 0.020 * sin(TIME * 1.15 + soft(p * 0.11) * 14.0) + 0.010 * sin(TIME * 0.7 + p.x * 0.8);
	float d = level + lap - sea.r;
	float shore = d / max(sea.a, 0.16);                       // metres to the water's edge
	float post = sea.g;
	float open = smoothstep(0.0, 0.55, d);

	float h = swell(p);
	vec2 s = vec2(swell(p + vec2(0.10, 0.0)) - h, swell(p + vec2(0.0, 0.10)) - h) * 5.5;
	s += normalize(vec2(0.3, 1.0)) * sin(post * 26.0 - TIME * 3.4) * exp(-max(post, 0.0) * 3.6) * 0.16;
	vec3 to = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 r = normalize(reflect(to, normalize(vec3(-s.x * 0.16, 1.0, -s.y * 0.16))));

	// mirror: sky, and over it the picture of the bay, pulled apart by the waves
	float away = clamp((v_pos.x * 0.5 - v_pos.z * 0.866 + 12.0) / 34.0, 0.0, 1.0);      // the far sea holds the light of the horizon, the near one the sky above
	vec3 sky = mix(sky_high, sky_low, clamp(0.10 + 0.72 * away + (h - 0.5) * 1.5 + (soft(p * 0.017 + 0.3) - 0.5) * 0.7, 0.0, 1.0));
	vec2 wob = vec2(s.x * 0.007, (h - 0.5) * 0.050 + s.y * 0.018) * (0.45 + 0.55 * open);
	vec4 mir = mirrored_at(v_pos, VIEW_MATRIX, PROJECTION_MATRIX, wob, VIEWPORT_SIZE);
	mir += mirrored_at(v_pos, VIEW_MATRIX, PROJECTION_MATRIX, wob * 1.7 + vec2(0.0, 0.010), VIEWPORT_SIZE);
	mir *= 0.5;
	vec3 surf = mix(sky, mir.rgb / max(mir.a, 0.05), clamp(mir.a, 0.0, 1.0));
	float f = mirror_k * mix(0.50, 1.0, open) * (0.72 + 0.62 * smoothstep(0.40, 0.66, h));
	f = mix(f, min(f * 1.55, 0.88), mir.a);

	// lanterns: a broken trail of light towards the eye below each of them
	vec3 warm = vec3(0.0);
	if (lamp_light.r > 0.05) {
		float cut = soft(p * vec2(0.55, 1.70) + vec2(0.0, TIME * 0.030)) * 0.6 + n2 * 0.4;
		vec3 rf = reflect(to, vec3(0.0, 1.0, 0.0));
		for (int i = 0; i < lamp_count; i++) {
			vec3 q = lamps[i].xyz - v_pos;
			float t = q.y / max(rf.y, 0.05);
			vec2 miss = q.xz - rf.xz * t;
			vec2 fwd = normalize(rf.xz);
			float along = dot(miss, fwd);
			float side = dot(miss, vec2(-fwd.y, fwd.x)) + (h - 0.5) * 0.9;
			float w = 0.11 + 0.055 * abs(along);
			float k = exp(-side * side / (w * w)) * exp(-along * along / 2.6) * lamps[i].w;
			warm += lamp_light * k * smoothstep(0.38, 0.62, cut + 0.16 * exp(-along * along * 1.5)) * 0.55;
			warm += lamp_light * exp(-dot(q, q) * 0.11) * 0.020 * lamps[i].w;
		}
	}

	// foam: a broken line that breathes at the edge, a thinner one behind it, collars round posts and rocks
	float reach = 0.055 + 0.13 * smoothstep(0.38, 0.62, n1) + 0.10 * abs(surge);
	float foam = step(shore, reach) * step(0.40 - 0.18 * abs(surge), n2);
	float flat_ = 1.0 - smoothstep(0.06, 0.22, sea.a);                 // over level sand the front comes as thin running seams, not as a sheet of foam
	float seam = step(abs(n1 - 0.5 - d * 1.6), 0.012 + 0.010 * abs(surge)) * step(d, 0.16) * step(0.36, n2);
	foam = mix(foam, seam * 0.85, flat_);
	float back = 0.26 + 0.16 * n1 + 0.10 * sin(TIME * 0.6 + n1 * 9.0);
	foam = max(foam, 0.55 * (1.0 - flat_) * step(abs(shore - back), 0.022 + 0.030 * abs(surge)) * step(0.46, n2));
	float collar = 0.030 + 0.065 * smoothstep(0.42, 0.62, soft(p * 0.9 + vec2(TIME * 0.022, TIME * 0.016)));
	foam = max(foam, step(post, collar) * step(-0.10, post) * step(0.44, n2) * 0.85);
	foam = max(foam, 0.40 * step(abs(post - 0.20 - 0.05 * sin(TIME * 1.4 + p.x)), 0.018) * step(0.50, n2));
	foam *= step(0.004, d + 0.02) * (0.62 + 0.38 * step(0.53, n2));         // thin foam lets the water through

	// glints: few, small and slow, so the sea stays calm in a small picture
	float g1 = soft(p * vec2(0.9, 2.1) + vec2(TIME * 0.016, -TIME * 0.010));
	float g2 = soft(p * vec2(1.4, 3.1) - vec2(TIME * 0.012, TIME * 0.018));
	float near = smoothstep(16.0, 34.0, px_per_m);
	float crest = smoothstep(0.045, 0.0, abs(h - 0.575)) * near;
	float spark = smoothstep(0.590, 0.640, g1 * 0.55 + g2 * 0.45) * step(0.5, crest) * open;
	float line = smoothstep(0.012, 0.004, abs(h - 0.545 - 0.03 * (n1 - 0.5))) * smoothstep(0.50, 0.60, soft(p * 0.045 + 0.7)) * (1.0 - near) * open;       // from afar: long light crests instead of dots
	vec3 shine = foam_light * (glint * spark * 0.75 + line * 0.30);

	vec3 c = surf * f + warm * (0.35 + 0.65 * f) + shine;
	float a = clamp(f + spark * 0.5 * glint + line * 0.22 + max(warm.r, max(warm.g, warm.b)) * 0.45, 0.0, 0.96);
	c /= max(a, 0.02);
	vec3 white = foam_light * (0.86 + 0.18 * n2) + warm * 0.4;
	float fa = foam * 0.90;
	c = mix(c * a, white, fa) / max(mix(a, 1.0, fa), 0.02);
	a = mix(a, 1.0, fa);
	c = haze(c, v_pos, CAMERA_POSITION_WORLD);
	float k = 1.0 - (haze(vec3(1.0), v_pos, CAMERA_POSITION_WORLD).r - haze(vec3(0.0), v_pos, CAMERA_POSITION_WORLD).r);
	ALBEDO = c;
	ALPHA = mix(a, 1.0, clamp(k * 1.3, 0.0, 1.0));
}
