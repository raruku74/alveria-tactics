shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Half-size copy of the picture. Whatever lies far out at sea is spread over a small disc, so that glitter turns into round lights;
// the board itself is only halved. Alpha of the source: 1 = near, 0 = far.
uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform float radius = 9.0;                  // pixels of this copy
uniform float low = 0.0;

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(source_tex, 0));
	vec4 m = texture(source_tex, UV);
	float c = 1.0 - m.a;
	vec3 sum = m.rgb;
	float w = 1.0;
	if (low < 0.5 && c > 0.02) {
		for (int i = 0; i < 26; i++) {
			float r = sqrt((float(i) + 0.6) / 26.0);
			float a = float(i) * 2.399963;
			vec4 s = texture(source_tex, UV + vec2(cos(a), sin(a)) * r * radius * 2.0 * c * px);
			float k = smoothstep(0.0, 0.10, 1.0 - s.a) * (1.0 + 0.5 * min(max(s.r, max(s.g, s.b)), 6.0));
			sum += s.rgb * k;
			w += k;
		}
	}
	COLOR = vec4(sum / w, m.a);
}
