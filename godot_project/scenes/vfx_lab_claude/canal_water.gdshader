shader_type spatial;
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled;

// Night canal. Everything bright on it is a mirror image: moon path, lamp columns, the painted city, and
// whatever a spell lights up. Where the frost field covers it, the same mirror turns into plated ice.

#include "res://scripts/vfx_claude/paint.gdshaderinc"
#include "res://scripts/vfx_claude/frost_field.gdshaderinc"

uniform sampler2D far_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D near_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 far_rect;   // centre x, base y, width, height (metres)
uniform vec4 near_rect;
uniform float far_z = -9.0;
uniform float near_z = -5.5;
uniform vec4 lamp_pos[8];  // xyz, w = strength
uniform vec3 lamp_col[8];
uniform vec4 spell_pos[2];
uniform vec4 spell_col[2]; // a = power
uniform float moon_x = 0.5; // screen UV
uniform float bank_w = -1.7;
uniform float bank_e = 1.7;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec4 layer(sampler2D tex, vec4 rect, float z, vec3 p, vec3 r) {
	float t = (z - p.z) / min(r.z, -0.001);
	vec3 h = p + r * t;
	vec2 uv = vec2((h.x - rect.x) / rect.z + 0.5, 1.0 - (h.y - rect.y) / rect.w);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return vec4(0.0);
	}
	return texture(tex, uv);
}

void fragment() {
	vec2 p = (floor(v_world.xz * vec2(56.0, 22.0)) + 0.5) / vec2(56.0, 22.0);
	float t = floor(TIME * 8.0) / 8.0;
	float row = floor(v_world.z * 22.0);
	float rnd = hash21(vec2(row, 3.0));
	float d = frost_depth((floor(v_world.xz * 56.0) + 0.5) / 56.0);
	bool ice = d > 0.0;

	float swell = texture(frost_noise, vec2(p.x * 0.11 - t * 0.012, p.y * 0.42 + t * 0.010)).r;
	float flow = texture(frost_noise, vec2(p.x * 0.17 - t * 0.020, p.y * 1.75 + 0.3)).r;
	vec3 view = normalize(v_world - CAMERA_POSITION_WORLD);
	vec3 r = reflect(view, vec3(0.0, 1.0, 0.0));
	float slide = ice ? 0.0 : (texture(frost_noise, vec2(row * 0.071, t * 0.060 + rnd * 0.2)).r - 0.5) * 0.045 + (flow - 0.5) * 0.030;
	r = normalize(r + vec3(slide, 0.0, 0.0));

	// Sky, then the painted city and bridge, upside down.
	vec3 sky = mix(vec3(0.200, 0.150, 0.330), vec3(0.060, 0.075, 0.190), smoothstep(0.18, 0.55, r.y));
	vec4 far = layer(far_tex, far_rect, far_z, v_world, r);
	vec4 near = layer(near_tex, near_rect, near_z, v_world, r);
	vec3 mirror = mix(sky, far.rgb * 0.80, step(0.5, far.a));
	mirror = mix(mirror, near.rgb * 0.72, step(0.5, near.a));

	vec3 col;
	float shore = (v_world.z > -2.55) ? min(v_world.x - bank_w, bank_e - v_world.x) : 9.0;
	if (!ice) {
		vec3 deep = mix(vec3(0.030, 0.052, 0.130), vec3(0.052, 0.098, 0.200), smoothstep(0.35, 0.65, swell));
		col = mix(deep, mirror, 0.52 + 0.14 * step(0.52, swell));
		col *= mix(1.0, 0.80, step(flow, 0.42));
		col += vec3(0.020, 0.032, 0.060) * step(0.58, flow);
		col *= mix(0.45, 1.0, smoothstep(0.0, 0.22, shore + (flow - 0.5) * 0.12));
	} else {
		// Plates: nearest and second-nearest cell centre, stretched along the travel of the frost.
		vec2 q = (floor(v_world.xz * 56.0) + 0.5) / 56.0 * vec2(1.75, 2.3);
		q += (texture(frost_noise, q * 0.31).r - 0.5) * 0.55;
		vec2 cell = floor(q);
		float a = 9.0;
		float b = 9.0;
		vec2 id = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 c = cell + vec2(float(x), float(y));
				float l = length(c + hash22(c) * 0.86 + 0.07 - q);
				if (l < a) {
					b = a;
					a = l;
					id = c;
				} else if (l < b) {
					b = l;
				}
			}
		}
		float seam = b - a;
		float tone = hash21(id + 4.0);
		vec3 base = mix(vec3(0.115, 0.235, 0.350), vec3(0.185, 0.345, 0.460), tone);
		col = mix(base, mirror + vec3(0.02, 0.05, 0.07), 0.36);
		float dust = texture(frost_noise, p * vec2(0.9, 1.9) + tone).r;
		col = mix(col, vec3(0.38, 0.56, 0.68), 0.50 * step(0.57, dust) + 0.30 * step(0.68, dust));
		col = mix(col, vec3(0.055, 0.120, 0.205), step(seam, 0.075) * 0.65);
		col = mix(col, vec3(0.62, 0.82, 0.92), step(seam, 0.032) * 0.80);
		// deeper cracks under the surface, offset by parallax
		vec2 u = (v_world.xz + view.xz * 0.16) * vec2(1.1, 1.5);
		float vein = abs(texture(frost_noise, u * 0.55).r - 0.5);
		col = mix(col, vec3(0.44, 0.68, 0.80), step(vein, 0.0075) * 0.55);
		col = mix(col, vec3(0.80, 0.93, 1.0), step(shore + (dust - 0.5) * 0.5, 0.05) * 0.62);
		float rim = step(d, 0.055);
		col = mix(col, vec3(0.72, 0.92, 1.0), rim * 0.9);
		col += vec3(0.10, 0.30, 0.42) * frost_fresh * exp(-d * 2.6);
	}

	// Moon path: wide at the viewer, narrow at the horizon; dashes on water, a satin streak on ice.
	float mx = (SCREEN_UV.x - moon_x) * VIEWPORT_SIZE.x;
	float near_eye = smoothstep(0.30, 1.0, SCREEN_UV.y);
	float reach = 5.0 + 20.0 * near_eye;
	float beat = hash21(vec2(row, floor(t * 1.4 + rnd * 4.0)));
	if (!ice) {
		float w = reach * (0.25 + 1.0 * beat);
		float off = (hash21(vec2(row + 9.0, floor(t * 1.4 + rnd * 4.0))) - 0.5) * reach * 0.9;
		float hit = step(abs(mx - off), w * 0.5) * step(0.30 + 0.30 * near_eye, beat);
		col += vec3(0.42, 0.50, 0.66) * hit * (0.75 - 0.45 * near_eye);
	} else {
		col += vec3(0.20, 0.27, 0.36) * (step(abs(mx), reach * 1.1) * 0.5 + step(abs(mx), reach * 0.55) * 0.5) * (0.8 - 0.4 * near_eye);
	}

	// Lamps: mirror position on screen, then a column falling towards the viewer.
	for (int i = 0; i < 10; i++) {
		vec4 l = i < 8 ? lamp_pos[i] : vec4(spell_pos[i - 8].xyz, spell_col[i - 8].a);
		vec3 lc = i < 8 ? lamp_col[i] : spell_col[i - 8].rgb;
		if (l.w <= 0.002) {
			continue;
		}
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(l.x, 2.0 * v_world.y - l.y, l.z, 1.0);
		vec2 suv = clip.xy / clip.w * 0.5 + 0.5;
		vec4 here = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_world, 1.0);
		vec2 uv = here.xy / here.w * 0.5 + 0.5;
		vec4 below = PROJECTION_MATRIX * VIEW_MATRIX * vec4(l.x, 2.0 * v_world.y - l.y - 0.5, l.z, 1.0);
		float down = sign(below.y / below.w * 0.5 + 0.5 - suv.y);
		float dx = (uv.x - suv.x) * VIEWPORT_SIZE.x;
		float dy = (uv.y - suv.y) * down * VIEWPORT_SIZE.y;
		float len = dy > 0.0 ? 34.0 : 11.0;
		float fall = exp(-(dy * dy) / (len * len));
		float r1 = hash21(vec2(row, floor(t * 2.0 + rnd * 5.0) + float(i) * 13.0));
		float wide = 2.0 + max(dy, 0.0) * 0.13;
		vec3 rim_c = lc * vec3(1.0, 0.60, 0.42);
		if (!ice) {
			float off = (hash21(vec2(row + 41.0, floor(t * 2.0 + rnd * 5.0))) - 0.5) * wide * 1.2;
			float w = wide * (0.5 + 1.3 * r1);
			float body = step(abs(dx - off), w) * step(r1, 0.25 + 0.75 * fall) * step(0.05, fall);
			float core = step(abs(dx - off), w * 0.42);
			col = mix(col, mix(rim_c, lc, core), clamp(body * l.w * (0.35 + 0.65 * fall), 0.0, 1.0));
		} else {
			float s = exp(-(dx * dx) / (wide * wide * 5.0)) * fall;
			s = floor(s * 5.0 + 0.5) / 5.0;
			col += lc * s * l.w * 0.55;
		}
		vec2 g = v_world.xz - l.xz;
		col += lc * l.w * exp(-dot(g, g) * 0.55) * (ice ? 0.20 : 0.05);
	}
	ALBEDO = paint(clamp(col, 0.0, 1.0));
}
