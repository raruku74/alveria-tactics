shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float altitude;
void fragment() {
	float d = length(2.0*UV-1.0);
	float penumbra = clamp(altitude * 0.53, 0.0, 1.0);
	ALBEDO = vec3(0.051,0.037,0.106);
	ALPHA = (1.0 - smoothstep(0.48-0.46*penumbra,1.0,d)) * (0.78-penumbra*0.29);
}
