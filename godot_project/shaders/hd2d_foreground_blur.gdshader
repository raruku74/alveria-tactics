shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Alveria Tactics — big lens blur for the framing layer in front of the diorama.
// Input is a transparent SubViewport, so averaging it yields premultiplied alpha.

uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform vec2 u_radius = vec2(0.012, 0.021); // UV units
uniform int u_taps = 32;

void fragment() {
	vec4 acc = vec4(0.0);
	for (int i = 0; i < u_taps; i++) {
		float a = float(i) * 2.399963;
		float r = sqrt((float(i) + 0.5) / float(u_taps));
		acc += texture(source_tex, UV + vec2(cos(a), sin(a)) * r * u_radius);
	}
	COLOR = acc / float(u_taps);
}
