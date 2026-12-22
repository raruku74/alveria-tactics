shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled, shadows_disabled;

// Alveria Tactics — pixel-perfect character billboard.
// The quad is snapped so 1 sprite texel == N whole render pixels (N = 1 in pixel-grid mode):
// characters never get uneven / doubled pixels and share the world's grain exactly.
// OPAQUE CUTOUT: discard only, ALPHA is never written (AGENTS.md rule 6).

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : filter_nearest, repeat_disable;
uniform sampler2D emissive_tex : source_color, filter_nearest, repeat_disable, hint_default_transparent;
uniform vec2 sheet_cells = vec2(4.0, 1.0);
uniform float cell_px = 64.0;
uniform float feet_px = 2.0;      // empty rows under the feet inside a cell
uniform float metres_per_px = 0.0159;
uniform int frame = 0;
uniform float self_fill : hint_range(0.0, 1.0) = 0.24; // readability fill so units never sink into shadow
uniform float emissive_energy = 1.3;

#include "hd2d_band_light.gdshaderinc"

void vertex() {
	vec2 px = vec2((UV.x - 0.5) * cell_px, (1.0 - UV.y) * cell_px - feet_px);
	vec3 anchor = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 upright = anchor + right * px.x * metres_per_px + vec3(0.0, 1.0, 0.0) * px.y * metres_per_px;

	vec4 ca = PROJECTION_MATRIX * VIEW_MATRIX * vec4(anchor, 1.0);
	vec4 cr = PROJECTION_MATRIX * VIEW_MATRIX * vec4(anchor + right * metres_per_px, 1.0);
	vec4 cu = PROJECTION_MATRIX * VIEW_MATRIX * vec4(anchor + INV_VIEW_MATRIX[1].xyz * metres_per_px, 1.0);
	vec4 cz = PROJECTION_MATRIX * VIEW_MATRIX * vec4(upright, 1.0);
	vec2 half_vp = VIEWPORT_SIZE * 0.5;
	vec2 a_px = floor((ca.xy / ca.w) * half_vp + half_vp + 0.5) - half_vp; // snap from the corner: odd sizes stay aligned
	float ratio = abs(cr.x / cr.w - ca.x / ca.w) * half_vp.x;
	float n = ratio < 0.62 ? 0.5 : max(1.0, floor(ratio + 0.5)); // zoomed-out map view: exactly every 2nd texel
	float up_sign = sign(cu.y / cu.w - ca.y / ca.w); // render targets may be Y-flipped
	vec2 ndc = (a_px + vec2(px.x, px.y * up_sign) * n) / half_vp;

	// World-correct depth of an upright card, pixel-snapped screen position.
	POSITION = vec4(ndc * ca.w, cz.z / cz.w * ca.w, ca.w);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(upright, 1.0)).xyz;
	UV = (UV + vec2(float(frame), 0.0)) / sheet_cells;
}

void fragment() {
	vec4 alb = texture(albedo_tex, UV);
	if (alb.a < 0.5) {
		discard;
	}
	vec3 n = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	NORMAL = normalize(vec3(n.xy, max(n.z, 0.35)));
	vec4 emi = texture(emissive_tex, UV);
	ALBEDO = alb.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = alb.rgb * self_fill + emi.rgb * emi.a * emissive_energy;
}
