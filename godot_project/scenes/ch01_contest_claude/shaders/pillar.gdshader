shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Standing light: a tube whose mantle streams upwards and tears into pixels near the top.

uniform sampler2D noise_tex : filter_nearest, repeat_enable;
uniform vec3 color = vec3(1.0, 0.8, 0.4);
uniform float power = 1.0;
uniform float flow = 1.6;
uniform float twist = 0.0;

void fragment() {
	vec2 g = floor(vec2(UV.x * 40.0, UV.y * 70.0)) / vec2(40.0, 70.0);
	float up = 1.0 - g.y;
	float n = texture(noise_tex, vec2(g.x * 1.0 + up * twist, g.y * 0.55 + TIME * flow)).r;
	float n2 = texture(noise_tex, vec2(g.x * 3.0 - up * twist, g.y * 0.9 + TIME * flow * 1.7)).r;
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float body = smoothstep(0.38 + up * 0.35, 0.62 + up * 0.35, n * 0.6 + n2 * 0.5 + 0.12);
	float a = (body * 0.85 + 0.18) * (1.0 - up * up) * (0.35 + 0.65 * (1.0 - face)) * power;
	a = floor(a * 6.0 + 0.5) / 6.0;
	ALBEDO = mix(color, vec3(1.0), clamp(a - 0.55, 0.0, 0.6)) * a;
}
