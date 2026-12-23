shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

// Small, flat facets painted in world space. Retain hard edges on the native grid.
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
