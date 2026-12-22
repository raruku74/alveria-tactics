shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Alveria Tactics — drifting valley mist card (adapted from the reference hd2d_mist.gdshader).

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec4 mist_color : source_color = vec4(0.62, 0.58, 0.78, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.35;
uniform float drift = 0.012;
uniform float seed = 0.0;

void fragment() {
	float env = pow(sin(clamp(UV.y, 0.0, 1.0) * PI), 1.4) * smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float n2 = texture(noise_tex, vec2(UV.x * 1.1 - TIME * drift * 0.6 + seed, UV.y * 0.35)).r;
	float n1 = texture(noise_tex, vec2(UV.x * 2.0 - TIME * drift + n2 * 0.10 + seed * 1.7, UV.y * 0.6 + n2 * 0.08)).r;
	ALBEDO = mist_color.rgb;
	ALPHA = smoothstep(0.32, 0.80, n1 * 0.65 + n2 * 0.35) * env * opacity;
}
