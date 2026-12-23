shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Steel slash and projectile tails: hard two-tone bands instead of a soft gradient, to match the 270p world.
uniform vec4 color : source_color = vec4(0.86, 0.94, 1.0, 1.0);
uniform float energy = 1.2;

void fragment() {
	float side = abs(UV.y - 0.5) * 2.0;
	float tone = side < 0.40 ? 1.0 : (side < 0.78 ? 0.66 : 0.34);
	ALBEDO = color.rgb * energy * tone;
	ALPHA = color.a * (side < 0.78 ? 0.94 : 0.62);
}
