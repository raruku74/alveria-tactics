shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled, shadows_disabled;
stencil_mode write, compare_always, 1; // marks unit pixels, so hd2d_sprite_hidden never paints over another unit

// Production character sheets on the twilight board: hd2d_sprite_pixel with a gentler light response.
// The scene still paints light and shadow on them, but steel stays steel and lilac hair stays lilac.
// OPAQUE CUTOUT: discard only, ALPHA is never written (AGENTS.md rule 6).

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : filter_nearest, repeat_disable;
uniform sampler2D emissive_tex : source_color, filter_nearest, repeat_disable, hint_default_transparent;
uniform float self_fill : hint_range(0.0, 1.0) = 0.24; // readability fill so units never sink into shadow
uniform float emissive_energy = 1.3;
uniform float spent : hint_range(0.0, 1.0) = 0.0;      // 1 = has acted this turn: greyed out
uniform float light_gain = 0.62;  // how strongly the lamps and the sun act on the drawing
uniform float light_tint = 0.30;  // how much of their colour it takes over
uniform float chroma = 0.86;      // offsets the saturation that the evening grade adds afterwards
uniform float light_knee = 1.1;   // compresses near-lamp hot spots
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0); // hit flash; a = strength
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;   // defeat: pixels break away from the head down

#include "res://shaders/hd2d_sprite_billboard.gdshaderinc"

void fragment() {
	vec4 alb = texture(albedo_tex, UV);
	if (alb.a < 0.5) {
		discard;
	}
	if (dissolve > 0.0) {
		vec2 g = floor(fract(UV * sheet_cells) * cell_px * 0.5);
		float r = fract(sin(dot(g, vec2(12.99, 78.23))) * 43758.55);
		if (r * 0.6 + g.y / (cell_px * 0.5) * 0.4 < dissolve) {
			discard;
		}
	}
	vec3 n = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	if (flip_h) {
		n.x = -n.x;
	}
	NORMAL = normalize(vec3(n.xy, max(n.z, 0.35)));
	vec4 emi = texture(emissive_tex, UV);
	float lum = dot(alb.rgb, vec3(0.30, 0.59, 0.11));
	// Acted units turn cool slate grey; a dark rim keeps soft-edged outfits from melting into the ground.
	vec3 grey = pow(lum, 0.85) * vec3(0.60, 0.74, 1.02);
	vec2 tx = 1.0 / (sheet_cells * cell_px);
	float inside = step(0.5, texture(albedo_tex, UV + vec2(tx.x, 0.0)).a) * step(0.5, texture(albedo_tex, UV - vec2(tx.x, 0.0)).a)
			* step(0.5, texture(albedo_tex, UV + vec2(0.0, tx.y)).a) * step(0.5, texture(albedo_tex, UV - vec2(0.0, tx.y)).a);
	grey *= mix(0.22, 1.0, inside);
	vec3 col = mix(mix(vec3(lum), alb.rgb, chroma), grey, spent * 0.80);
	ALBEDO = col * (1.0 - flash.a);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = col * (self_fill + 0.16 * spent) * (1.0 - flash.a) + flash.rgb * flash.a * 1.6 + emi.rgb * emi.a * emissive_energy;
}

// The 3-step ramp of hd2d_band_light, with part of the light's colour taken out.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = 0.10 + 0.38 * smoothstep(0.065, 0.135, ndl) + 0.52 * smoothstep(0.485, 0.555, ndl);
	float att = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		att = att / (1.0 + att * light_knee);
	}
	vec3 tone = mix(vec3(dot(LIGHT_COLOR, vec3(0.30, 0.59, 0.11))), LIGHT_COLOR, light_tint);
	DIFFUSE_LIGHT += band * att * tone * light_gain / PI;
}
