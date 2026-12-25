shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;
// Only behind a tall wall or tower (veil is raised by the main scene): the outline of the figure in the colour of its side.
#include "card.gdshaderinc"
uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 0.7);
uniform float veil = 0.0;

void vertex() {
	vec2 cell;
	vec3 p = stand(VERTEX, MODEL_MATRIX, INV_VIEW_MATRIX, cell);
	v_cell = cell;
	v_foot = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz *= 1.0 - 0.10 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 c = floor(v_cell) + 0.5;
	if (veil < 0.01 || c.y > foot - 3.0 || at(c).a < 0.5) {
		discard;
	}
	float inner = solid(c + vec2(1.0, 0.0)) * solid(c - vec2(1.0, 0.0)) * solid(c + vec2(0.0, 1.0)) * solid(c - vec2(0.0, 1.0));
	ALBEDO = tone.rgb * mix(1.0, 0.55, inner);
	ALPHA = tone.a * veil * mix(0.62, 0.20, inner) * mix(0.55, 1.0, clamp(1.5 - length(fwidth(v_cell)) * 0.8, 0.0, 1.0));
}
