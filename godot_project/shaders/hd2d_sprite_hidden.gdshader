shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Alveria Tactics — faction-coloured silhouette, drawn only where a unit is hidden behind the scenery.
// It is an overlay pass (blended on purpose); the body itself stays an opaque cutout.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 0.6);

#include "hd2d_sprite_billboard.gdshaderinc"

void fragment() {
	vec2 texel = 1.0 / (sheet_cells * cell_px);
	float a = step(0.5, texture(albedo_tex, UV).a);
	float inner = step(0.5, texture(albedo_tex, UV + vec2(texel.x, 0.0)).a) * step(0.5, texture(albedo_tex, UV - vec2(texel.x, 0.0)).a)
			* step(0.5, texture(albedo_tex, UV + vec2(0.0, texel.y)).a) * step(0.5, texture(albedo_tex, UV - vec2(0.0, texel.y)).a);
	vec2 g = floor(UV * sheet_cells * cell_px);
	ALBEDO = tone.rgb * mix(1.0, 0.30, inner); // bright outline, dark even body
	ALPHA = step(mod(g.y, cell_px), cell_px - feet_px - 4.0) * a * mix(0.95, 0.62, inner);
}
