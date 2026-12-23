shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float age;
uniform vec4 hue : source_color;
uniform sampler2D noise_tex : filter_linear, repeat_enable;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = clamp(age / 0.52, 0.0, 1.0);
	float r = length(p);
	float angle = atan(p.y, p.x);
	float n = texture(noise_tex, p * 0.46 + 0.3).r;
	float wave = 0.14 + 0.83 * (1.0 - pow(1.0 - t, 3.2));
	float d = r - wave + (n - 0.5) * 0.07 * (0.4 + t);
	float grain = sin(angle * 12.0 + n * 5.0 + t * 3.0) * 0.38 + n;
	float rim = (1.0 - smoothstep(0.009, 0.027, abs(d))) * smoothstep(0.0, 0.43, grain);
	float drift = exp(-abs(d) * 21.0) * 0.46;
	float twin = (1.0 - smoothstep(0.004, 0.014, abs(d + 0.068))) * step(grain, 0.29);
	float cracks = pow(max(0.0, cos(angle * 11.0 + n * 13.0)), 10.0) * (1.0 - smoothstep(0.14, 0.73, r)) * step(0.45, n);
	float power = (1.0 - t) * (rim * 0.80 + drift + twin * 0.50 + cracks * 0.62);
	ALBEDO = mix(hue.rgb, vec3(1.0), rim * 0.55);
	ALPHA = min(power, 1.0);
}
