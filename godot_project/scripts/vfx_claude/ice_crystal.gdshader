shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_disabled, shadows_disabled, fog_disabled;

// Hard ice. Each facet refracts what stands behind it by its own fixed offset, so the enemy inside breaks into
// cut-glass pieces; on top come a stepped facet tone, one-pixel ridges and amber glints from the lanterns.
// INSTANCE_CUSTOM: x = birth (s), y = growth time (s), z = seed, w = melt time (s, 0 = never)

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform sampler2D behind : hint_screen_texture, filter_nearest, repeat_disable;
uniform float clock = -1.0;
uniform bool refraction = true;
uniform float heat = 0.0;       // 1 = just born, glowing
uniform float crack = 0.0;      // 0..1 fracture lines before the shatter
uniform float sweep = -1.0;     // height (m) of the travelling highlight
uniform float bend = 0.035;

varying vec3 v_pos;
varying vec3 v_world;
varying flat float v_tone;
varying flat float v_seed;

void vertex() {
	float t = (clock - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001);
	float s = 1.70158 * 1.15;
	float q = clamp(t, 0.0, 1.0) - 1.0;
	float g = t <= 0.0 ? 0.0 : 1.0 + q * q * ((s + 1.0) * q + s); // shoots past its height, settles back
	float melt = INSTANCE_CUSTOM.w > 0.0 ? smoothstep(INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.w + 0.55, clock) : 0.0;
	VERTEX.y *= g * (1.0 - melt);
	VERTEX.xz *= mix(0.45, 1.0, clamp(g, 0.0, 1.0)) * step(0.001, g) * (1.0 - 0.6 * melt);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_tone = COLOR.r;
	v_seed = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(v_pos), dFdy(v_pos)));
	n *= sign(n.z);
	NORMAL = n;
	vec3 to_eye = normalize(-v_pos);
	float rim = 1.0 - abs(dot(n, to_eye));
	float r = fract(v_tone * 7.13 + v_seed * 3.7);

	// facet tone, quantised to five inks
	float l = dot(n, normalize(vec3(-0.45, 0.62, 0.55))) * 0.55 + 0.30 + (r - 0.5) * 0.42 + UV.y * 0.16;
	float bands = sin((UV.y * 9.0 + UV.x * 3.0 + r * 20.0)) * 0.5 + 0.5; // growth lines
	l += (step(0.80, bands) - 0.4) * 0.10;
	l = max(l, rim * 0.62);
	vec3 ink = vec3(0.055, 0.125, 0.270);
	ink = l > 0.22 ? vec3(0.105, 0.265, 0.450) : ink;
	ink = l > 0.42 ? vec3(0.225, 0.500, 0.680) : ink;
	ink = l > 0.62 ? vec3(0.520, 0.810, 0.915) : ink;
	ink = l > 0.86 ? vec3(0.900, 0.980, 1.000) : ink;

	vec3 col = ink;
	if (refraction) {
		vec2 off = (n.xy + (r - 0.5) * 0.7) * bend;
		vec4 b = texture(behind, SCREEN_UV + off * vec2(0.5625, -1.0));
		vec3 through = mix(vec3(0.10, 0.17, 0.33), b.rgb, b.a) * vec3(0.62, 0.92, 1.12) + vec3(0.02, 0.06, 0.10);
		col = mix(through, ink, clamp(0.40 + 0.45 * step(0.62, l) + 0.25 * rim, 0.0, 1.0));
	}
	// ridges: exactly one world pixel
	float e = min(UV.x, 1.0 - UV.x) / max(fwidth(UV.x), 0.0001);
	col = mix(col, vec3(0.78, 0.95, 1.0), step(e, 0.9) * 0.62);
	float band = abs(v_world.y - sweep + (v_world.x) * 0.35);
	col = mix(col, vec3(1.0), step(band, 0.07) * 0.85 + step(band, 0.16) * step(0.07, band) * 0.35);
	if (crack > 0.0) {
		vec2 g = vec2(UV.x * 1.4 + r * 5.0, v_world.y * 3.1 + r * 9.0);
		float c = abs(fract(g.x + sin(g.y * 2.3) * 0.42 + g.y * 0.37) - 0.5);
		col = mix(col, vec3(1.0), step(c, 0.085 * crack) * step(hash21(floor(g) + v_seed), crack));
	}
	col = mix(col, vec3(0.80, 0.97, 1.0), clamp(heat * (1.25 - UV.y * 0.35), 0.0, 1.0));

	// Emission carries the finished picture; light() only adds the lantern glint.
	vec3 lin = paint(clamp(col, 0.0, 1.0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	lin = mix(lin / 12.92, pow((lin + 0.055) / 1.055, vec3(2.4)), step(0.04045, lin));
#endif
	EMISSION = lin;
	ALBEDO = vec3(0.6);
	ROUGHNESS = 1.0;
	ALPHA = 1.0;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float g = max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (step(0.72, g) * 0.30 + step(0.93, g) * 0.75);
	}
}
