shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float time;
uniform sampler2D plume : filter_linear, repeat_enable;

void fragment() {
	float u = UV.x;
	float n = texture(plume, vec2(u * 0.85 - time * 2.5, UV.y * 0.45)).r;
	float ridge = abs((UV.y - 0.5) * 2.0 + (n - 0.5) * 0.62 + sin(PI * u) * 0.30);
	float h = 1.0 - ridge / (0.14 + 0.64 * sin(u * PI)) - (1.0 - n) * 0.17;
	if (h < 0.03) { discard; }
	vec3 hue = mix(vec3(1.0, 0.15, 0.01), vec3(1.0, 0.71, 0.08), step(0.23, h));
	ALBEDO = mix(hue, vec3(1.0, 0.99, 0.78), step(0.51, h));
	ALPHA = 0.94;
}
