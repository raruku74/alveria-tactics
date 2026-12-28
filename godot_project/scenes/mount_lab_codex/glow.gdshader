shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float r = length(UV-0.5)*2.0;
	ALBEDO = vec3(1.0,0.46,0.11);
	ALPHA = pow(max(0.0,1.0-r),3.5);
}
