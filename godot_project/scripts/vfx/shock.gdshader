shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 origin;
uniform float age;

void fragment() {
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (SCREEN_UV - origin) * ratio;
	float r = max(length(d), 0.0001);
	float f = clamp(age / 0.32, 0.0, 1.0);
	float band = (r - (0.065 + 0.54 * (1.0 - pow(1.0 - f, 2.0)))) / (0.044 + 0.045 * f);
	float pulse = exp(-band * band) * (1.0 - f);
	vec2 n = (d / r) / ratio;
	vec2 uv = SCREEN_UV - n * (0.014 * band * pulse);
	// Subtle dispersion confined to the pressure front. Keep the rest of the grid crisp.
	vec2 fringe = n * 0.00155 * pulse;
	vec3 c = texture(scene, uv).rgb;
	c.r = texture(scene, uv - fringe).r;
	c.b = texture(scene, uv + fringe).b;
	COLOR = vec4(c, 1.0);
}
