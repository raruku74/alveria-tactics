shader_type canvas_item;
render_mode unshaded;

// Alveria Tactics — small-viewport bloom pass. pass 0: bright extract, 1/2: separable gaussian.

uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform int u_pass = 0;
uniform vec2 u_texel = vec2(0.004, 0.007);
uniform float u_threshold = 0.72;
uniform float u_knee = 0.25;
uniform float u_warm_bias = 0.6;

void fragment() {
	vec3 acc = vec3(0.0);
	if (u_pass == 0) {
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(float(i & 1) - 0.5, float(i >> 1) - 0.5) * u_texel;
			vec3 c = texture(source_tex, UV + o).rgb;
			float hi = max(c.r, max(c.g, c.b));
			acc += c * smoothstep(u_threshold, u_threshold + u_knee, hi) * (1.0 + u_warm_bias * clamp(c.r - c.b, 0.0, 1.0));
		}
		acc *= 0.25;
	} else {
		vec2 dir = (u_pass == 1 ? vec2(1.0, 0.0) : vec2(0.0, 1.0)) * u_texel;
		// 13-tap gaussian in 7 fetches (linear sampling)
		acc = texture(source_tex, UV).rgb * 0.1370;
		acc += (texture(source_tex, UV + dir * 1.45).rgb + texture(source_tex, UV - dir * 1.45).rgb) * 0.2393;
		acc += (texture(source_tex, UV + dir * 3.38).rgb + texture(source_tex, UV - dir * 3.38).rgb) * 0.1391;
		acc += (texture(source_tex, UV + dir * 5.31).rgb + texture(source_tex, UV - dir * 5.31).rgb) * 0.0531;
	}
	COLOR = vec4(acc, 1.0);
}
