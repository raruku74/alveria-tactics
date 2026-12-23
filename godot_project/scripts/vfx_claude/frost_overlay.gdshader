shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_disabled, shadows_disabled;

// Rime on stone. Put on GeometryInstance3D.material_overlay, so any terrain or prop can take it without
// touching its own material. Lit by the lamps, so the frost next to a lantern turns amber.

#include "res://scripts/vfx_claude/paint.gdshaderinc"
#include "res://scripts/vfx_claude/frost_field.gdshaderinc"
#include "res://shaders/hd2d_band_light.gdshaderinc"

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float up = smoothstep(0.25, 0.8, v_normal.y);
	vec2 p = (floor(v_world.xz * 56.0) + 0.5) / 56.0;
	float d = frost_depth(p);
	if (d < 0.0) {
		discard;
	}
	// Feathered crystals: two directions of stretched noise, thresholded into flat tones.
	float n = texture(frost_noise, p * vec2(1.9, 0.75)).r;
	float m = texture(frost_noise, vec2(p.x * 0.85 + p.y * 1.5, p.y * 0.9 - p.x * 1.5)).r;
	float feather = max(n, m);
	float cover = smoothstep(0.0, 0.7, d);
	float a = 0.0;
	a = mix(a, 0.34, step(0.62 - 0.30 * cover, feather));
	a = mix(a, 0.62, step(0.74 - 0.18 * cover, feather));
	a = mix(a, 0.90, step(0.85 - 0.13 * cover, feather));
	float rim = step(d, 0.045);
	a = max(a, rim * 0.92);
	float side_grip = step(0.60, texture(frost_noise, v_world.xy * vec2(1.7, 0.5) + v_world.z).r) * 0.45;
	a = mix(side_grip * step(0.1, d), a, up);
	ALBEDO = mix(vec3(0.32, 0.50, 0.60), vec3(0.74, 0.86, 0.88), a);
	EMISSION = vec3(0.035, 0.085, 0.13) * a + vec3(0.45, 1.05, 1.35) * rim * frost_fresh;
	ROUGHNESS = 1.0;
	ALPHA = a * min(1.0, frost_amount * 3.0);
}
