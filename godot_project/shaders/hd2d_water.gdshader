shader_type spatial;
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled;

// Alveria Tactics — valley river at dusk. A dark indigo body; everything bright on it is a reflection:
//   planar reflection sliced into pixel rows -> two-tone current -> cool sky glints -> lamp glint columns,
//   then a dark wet contact band and thin broken foam where water meets stone.
// Opaque, so it Z-sorts and takes the ink contour. Rows and dashes are anchored to the world, not the screen.

uniform sampler2D reflection_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform bool use_reflection = true;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.42;
uniform vec3 deep_col : source_color = vec3(0.038, 0.068, 0.172);
uniform vec3 shallow_col : source_color = vec3(0.066, 0.118, 0.232);
uniform vec3 sky_west : source_color = vec3(0.420, 0.225, 0.290);   // last afterglow
uniform vec3 sky_east : source_color = vec3(0.110, 0.135, 0.320);
uniform vec3 glint_col : source_color = vec3(0.500, 0.620, 0.920);  // moon and open sky
uniform vec3 foam_col : source_color = vec3(0.430, 0.510, 0.690);
uniform float flow_speed = 1.0;
uniform vec4 foam_src[8];   // x, z, radius, stretch (0 = unused)
uniform vec4 lamp_pos[8];   // xyz = flame, w = strength (0 = unused)
uniform vec3 lamp_col[8];
uniform float bank_z0 = 7.0;
uniform float bank_z1 = 10.0;

const float PX = 44.0;      // world pixels per metre
const float ROWS = 24.0;    // ground rows per metre along the view: one row is one screen pixel in the battle view

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 q = (floor(p * PX) + 0.5) / PX;
	float t = floor(TIME * 8.0) / 8.0 * flow_speed; // water is animated on eights, like the sprites

	// Ground axes of the fixed-angle camera: R = screen right, B = towards the viewer.
	vec2 R = normalize(INV_VIEW_MATRIX[0].xz);
	vec2 B = vec2(-R.y, R.x);
	float s = dot(p, R);
	float row = floor(dot(p, B) * ROWS);
	float row_rnd = hash(vec2(row, 7.0));

	float swell = texture(noise_tex, vec2(q.x * 0.050 - t * 0.016, q.y * 0.34)).r;
	float flow = texture(noise_tex, vec2(q.x * 0.085 - t * 0.034, q.y * 1.55 + 0.31)).r * 0.62
			+ texture(noise_tex, vec2(q.x * 0.210 - t * 0.055, q.y * 2.90 + swell * 0.20)).r * 0.38;

	float dusk = smoothstep(-2.0, 10.0, p.x);
	vec3 sky = mix(sky_west, sky_east, dusk);
	float bank = min(p.y - bank_z0, bank_z1 - p.y);
	vec3 body = mix(shallow_col, deep_col, smoothstep(0.05, 0.95, bank + (swell - 0.5) * 0.7));

	// Reflection: each row slides sideways on its own, which reads as calm ripples in pixel art.
	vec3 refl = sky * 0.75;
	if (use_reflection) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		float slide = texture(noise_tex, vec2(row * 0.071, t * 0.055 + row_rnd * 0.15)).r - 0.5;
		uv += vec2(slide * 0.022, (flow - 0.5) * 0.020);
		vec4 r = texture(reflection_tex, clamp(uv, vec2(0.001), vec2(0.999)));
		refl = r.rgb * vec3(0.46, 0.56, 0.96) + sky * 0.75 * (1.0 - r.a);
	}
	vec3 col = mix(body, refl, reflection_strength * (0.55 + 0.45 * smoothstep(0.35, 0.62, swell)));

	// Current: long flat bands, one tone darker and one lighter
	col *= mix(1.0, 0.74, step(flow, 0.425));
	col += (sky * 0.10 + glint_col * 0.022) * step(0.560, flow);
	col += (sky * 0.13 + glint_col * 0.050) * step(0.622, flow);

	// Sky glints: sparse one-row dashes that blink on and off
	float cell = floor(s * 5.5 + row_rnd * 9.0 - t * 0.35);
	float inside = fract(s * 5.5 + row_rnd * 9.0 - t * 0.35);
	float blink = hash(vec2(cell, row + floor(t * 1.6 + row_rnd * 4.0) * 17.0));
	float dash = step(0.955 - 0.030 * smoothstep(0.50, 0.65, flow), blink) * step(inside, 0.30 + 0.55 * row_rnd);
	col += mix(sky_west * 1.25, glint_col, 0.35 + 0.65 * dusk) * dash * 0.50 * smoothstep(0.10, 0.35, bank);

	// Lamps: a warm pool plus a column of horizontal dashes running from the lamp foot towards the viewer
	vec3 V = CAMERA_POSITION_WORLD - v_world;
	float cot_v = length(V.xz) / max(V.y, 0.01);
	for (int i = 0; i < 8; i++) {
		vec4 l = lamp_pos[i];
		if (l.w <= 0.0) {
			continue;
		}
		float h = l.y - v_world.y;
		vec2 d = p - (l.xz + B * h * cot_v * 0.80);
		float across = dot(d, R);
		float along = dot(d, B);
		float len = 0.55 + h * 0.55;
		float fall = exp(-(along * along) / (len * len));
		// Every row draws one dash of its own width and offset, and skips a beat now and then.
		float beat = floor(t * 2.0 + row_rnd * 5.0);
		float r1 = hash(vec2(row, beat + float(i) * 13.0));
		float r2 = hash(vec2(row + 41.0, beat));
		float wide = (0.05 + 0.10 * abs(along) + 0.03 * h) * (0.35 + 1.15 * r1);
		float core = clamp(1.0 - abs(across + (r2 - 0.5) * 0.12) / wide, 0.0, 1.0);
		float lit = step(0.001, core) * step(r2, 0.30 + 0.62 * fall) * fall;
		float pool = exp(-dot(d, d) * 1.1 / (0.6 + h));
		vec3 warm = mix(lamp_col[i] * vec3(1.0, 0.52, 0.22), lamp_col[i] * vec3(1.15, 0.90, 0.62), core); // amber rim, pale heart
		col = mix(col, warm, clamp(l.w * lit * (0.34 + 0.56 * step(0.45, core)), 0.0, 1.0));
		col += lamp_col[i] * vec3(1.0, 0.46, 0.20) * l.w * pool * (0.05 + 0.08 * step(0.52, flow));
	}

	// Distance to anything that stands in the water; wakes drag downstream (+X)
	// (squashed and wobbled, so no stone sits in a drawn circle)
	float ripple = (texture(noise_tex, vec2(q.x * 0.62 - t * 0.030, q.y * 0.80 + 0.2)).r - 0.5) * 0.46;
	float fd = bank;
	for (int i = 0; i < 8; i++) {
		vec4 f = foam_src[i];
		if (f.z > 0.0) {
			vec2 d = p - f.xy;
			d.x -= clamp(d.x, 0.0, f.w);
			fd = min(fd, length(d) - f.z + ripple * 0.55);
		}
	}
	float lap = 0.018 * sin(t * 1.9 + q.x * 2.3);
	float wob = (texture(noise_tex, vec2(q.x * 0.42 - t * 0.040, q.y * 0.9)).r - 0.5) * 0.17;
	float edge = fd + wob + lap;
	col *= mix(0.40, 1.0, smoothstep(0.0, 0.24, edge));                 // wet, shaded contact band
	float broken = texture(noise_tex, vec2(q.x * 0.75 - t * 0.050, q.y * 1.7 + 0.6)).r;
	float foam = step(abs(edge - 0.045), 0.017) * step(0.50, broken) * 0.70;
	foam += step(abs(edge - 0.165 - 0.02 * sin(t * 1.1)), 0.012) * step(0.60, broken) * 0.34;
	col = mix(col, foam_col * mix(vec3(1.10, 0.84, 0.82), vec3(0.82, 0.90, 1.05), dusk), clamp(foam, 0.0, 1.0));

	// Far reaches sink into the valley haze
	float far = smoothstep(14.0, 24.0, p.x) + smoothstep(0.0, -9.0, p.x);
	ALBEDO = mix(col, sky * 0.42, clamp(far, 0.0, 1.0) * 0.55);
}
