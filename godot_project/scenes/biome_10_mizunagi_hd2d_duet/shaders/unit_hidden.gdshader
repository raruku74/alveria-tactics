shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Only where something covers a figure: its silhouette in the colour of its side.
#include "card.gdshaderinc"
uniform vec4 tone = vec4(0.4, 0.7, 1.0, 0.7);

void fragment() {
	vec2 w = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y))));
	float a = drawing(UV, w).a;
	if (v_row < 3.0 || a < 0.02) {
		discard;
	}
	ivec2 q = ivec2(floor(UV));
	float inner = dot_at(q + ivec2(1, 0)).a * dot_at(q - ivec2(1, 0)).a * dot_at(q + ivec2(0, 1)).a * dot_at(q - ivec2(0, 1)).a;
	ALBEDO = tone.rgb * tone.rgb * mix(1.25, 0.42, inner);
	ALPHA = tone.a * a * mix(1.0, 0.26, inner);
}
