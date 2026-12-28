shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Only where something covers a figure: its silhouette in the colour of its side.

uniform float px_per_m = 40.0;
#include "card.gdshaderinc"
uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 0.7);

void fragment() {
	if (v_row < 3.0 || texture(sheet, UV).a < 0.5) {
		discard;
	}
	vec2 tx = 1.0 / vec2(cells * cell_px.x, cell_px.y);
	float inner = solid(UV + vec2(tx.x, 0.0)) * solid(UV - vec2(tx.x, 0.0)) * solid(UV + vec2(0.0, tx.y)) * solid(UV - vec2(0.0, tx.y));
	float mesh = step(0.5, fract((floor(UV.x * cells * cell_px.x) + floor(UV.y * cell_px.y)) * 0.5));
	ALBEDO = tone.rgb * mix(1.10, 0.62, inner);
	ALPHA = tone.a * mix(1.0, 0.16 + 0.34 * mesh, inner);
}
