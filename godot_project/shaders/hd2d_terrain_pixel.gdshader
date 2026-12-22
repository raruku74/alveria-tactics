shader_type spatial;
render_mode specular_disabled;

// Alveria Tactics — world-aligned terrain. 64 texels = 1 m on EVERY face, so boxes of any size
// never stretch their bricks, and the ground shares the character sprites' pixel grain.

uniform sampler2D top_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D side_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_metres = 2.0;
uniform vec4 top_tint : source_color = vec4(1.0);
uniform vec4 side_tint : source_color = vec4(1.0);
uniform float grid_strength : hint_range(0.0, 1.0) = 0.10; // 1 m tactical grid hint on walkable tops
uniform float edge_fade_x = 0.0; // >0: darken terrain beyond |x| so the diorama falls off into dusk

#include "hd2d_sharp_sample.gdshaderinc"
#include "hd2d_band_light.gdshaderinc"

varying vec3 v_world;
varying vec3 v_wnormal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 an = abs(v_wnormal);
	vec3 col;
	if (an.y > 0.7) {
		col = sample_sharp(top_tex, v_world.xz / tile_metres, 0.8) * top_tint.rgb;
		vec2 cell = abs(fract(v_world.xz) - 0.5);
		vec2 aa = fwidth(v_world.xz);
		vec2 line = smoothstep(0.5 - aa * 1.0, vec2(0.5), cell);
		col += vec3(0.30, 0.34, 0.42) * grid_strength * max(line.x, line.y);
	} else {
		vec2 uv = (an.x > an.z ? vec2(v_world.z, -v_world.y) : vec2(v_world.x, -v_world.y)) / tile_metres;
		col = sample_sharp(side_tex, uv, 0.8) * side_tint.rgb;
	}
	if (edge_fade_x > 0.0) {
		col *= 1.0 - 0.65 * smoothstep(edge_fade_x, edge_fade_x + 2.5, abs(v_world.x));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
