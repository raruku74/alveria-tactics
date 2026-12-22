shader_type spatial;
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled;

// Alveria Tactics — valley river: planar reflection (mirrored low-res camera), stepped flow streaks,
// foam rings around piers, rocks and banks. Opaque, so it Z-sorts and takes the ink contour.

uniform sampler2D reflection_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform bool use_reflection = true;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.60;
uniform vec3 deep_col : source_color = vec3(0.050, 0.200, 0.290);
uniform vec3 shallow_col : source_color = vec3(0.150, 0.400, 0.450);
uniform vec3 sky_west : source_color = vec3(0.700, 0.460, 0.430);
uniform vec3 sky_east : source_color = vec3(0.250, 0.300, 0.540);
uniform vec3 foam_col : source_color = vec3(0.640, 0.720, 0.820);
uniform float flow_speed = 1.0;
uniform vec4 foam_src[8]; // x, z, radius, stretch (0 = unused)
uniform float bank_z0 = 7.0;
uniform float bank_z1 = 10.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 q = floor(p * 40.0) / 40.0;
	float t = floor(TIME * 10.0) / 10.0 * flow_speed; // water is animated on tens, like the sprites
	float n1 = texture(noise_tex, vec2(q.x * 0.075 - t * 0.022, q.y * 0.42)).r;
	float n2 = texture(noise_tex, vec2(q.x * 0.19 - t * 0.047, q.y * 1.10 + 0.31)).r;
	float n3 = texture(noise_tex, vec2(q.x * 0.33 + t * 0.013, q.y * 0.85 + t * 0.021)).r;
	float ripple = n1 * 0.45 + n2 * 0.38 + n3 * 0.17;

	float dusk = smoothstep(-3.0, 11.0, p.x);
	vec3 sky = mix(sky_west, sky_east, dusk);
	vec3 refl = sky;
	if (use_reflection) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		uv += vec2((n2 - 0.5) * 0.012, (n1 - 0.5) * 0.050 + (n2 - 0.5) * 0.030);
		vec4 r = texture(reflection_tex, clamp(uv, vec2(0.001), vec2(0.999)));
		refl = r.rgb + sky * (1.0 - r.a);
	}
	float bank = min(p.y - bank_z0, bank_z1 - p.y);
	vec3 body = mix(shallow_col, deep_col, smoothstep(0.0, 1.1, bank + (n1 - 0.5) * 0.6));
	vec3 col = mix(body, refl, reflection_strength * (0.62 + 0.38 * smoothstep(0.30, 0.65, ripple)));

	// Flow streaks in two flat tones
	col = mix(col, col * 0.70, step(ripple, 0.40));
	col += sky * 0.16 * step(0.565, ripple);
	col += sky * 0.34 * step(0.625, ripple);

	// Foam
	float fd = bank * 1.0;
	for (int i = 0; i < 8; i++) {
		vec4 s = foam_src[i];
		if (s.z > 0.0) {
			vec2 d = p - s.xy;
			d.x -= clamp(d.x, 0.0, s.w); // wake drags downstream (+X)
			fd = min(fd, length(d) - s.z);
		}
	}
	float wob = (texture(noise_tex, vec2(q.x * 0.45 - t * 0.055, q.y * 0.9)).r - 0.5) * 0.20;
	float ring = fd + wob;
	float broken = step(0.42, texture(noise_tex, vec2(q.x * 0.8 - t * 0.04, q.y * 1.7 + 0.6)).r);
	float foam = step(abs(ring), 0.045) * (0.45 + 0.55 * broken) + 0.40 * step(abs(ring - 0.17), 0.022) * broken;
	col = mix(col, foam_col * mix(vec3(1.10, 0.86, 0.80), vec3(0.78, 0.84, 1.0), dusk), clamp(foam, 0.0, 1.0) * 0.62);

	ALBEDO = col;
}
