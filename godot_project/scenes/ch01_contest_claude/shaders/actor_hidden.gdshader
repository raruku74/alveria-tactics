shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Side-coloured silhouette, drawn only where the ruins hide a unit. An overlay pass; the body stays an opaque cutout.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 0.6);

#include "billboard.gdshaderinc"

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 || v_row < 5.0) {
		discard;
	}
	vec2 uv = leaned(UV);
	if (uv.x < -0.5) {
		discard;
	}
	vec2 tx = 1.0 / (sheet_cells * cell_px);
	float a = step(0.5, texture(albedo_tex, uv).a);
	float inner = step(0.5, texture(albedo_tex, uv + vec2(tx.x, 0.0)).a) * step(0.5, texture(albedo_tex, uv - vec2(tx.x, 0.0)).a)
			* step(0.5, texture(albedo_tex, uv + vec2(0.0, tx.y)).a) * step(0.5, texture(albedo_tex, uv - vec2(0.0, tx.y)).a);
	ALBEDO = tone.rgb * mix(1.1, 0.34, inner);
	ALPHA = a * tone.a * mix(1.0, 0.62, inner);
}
