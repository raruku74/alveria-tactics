shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Only where something covers a figure: its silhouette in the colour of its side.
#include "air.gdshaderinc"
#include "card.gdshaderinc"
uniform vec4 tone = vec4(0.4, 0.7, 1.0, 0.7);
uniform float exposure = 1.0;
uniform float loud = 0.0;                     // 1: really hidden. 0: only a post or a branch in front, then a thin line is enough

uniform float wade = 3.0;                    // rows of pixels from the ground that never show: more in reeds or tall grass

void fragment() {
	vec2 w = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y))));
	float a = drawing(UV, w).a;
	if (v_row < wade || a < 0.02) {
		discard;
	}
	ivec2 q = ivec2(floor(UV));
	float inner = dot_at(q + ivec2(1, 0)).a * dot_at(q - ivec2(1, 0)).a * dot_at(q + ivec2(0, 1)).a * dot_at(q - ivec2(0, 1)).a;
	ALBEDO = tone.rgb * tone.rgb * mix(1.5, 0.55, inner) / exposure;
	ALPHA = clamp(tone.a * a * mix(mix(0.42, 1.0, loud), 0.52 * loud, inner), 0.0, 1.0);
}
