shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Halves the picture with a soft tent; the first step keeps only what shines.
uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform float pick = 0.0;

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(source_tex, 0));
	vec3 c = texture(source_tex, UV).rgb * 0.25;
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i & 1) * 2.0 - 1.0, float(i >> 1) * 2.0 - 1.0);
		c += texture(source_tex, UV + o * px * 1.5).rgb * 0.1875;
	}
	if (pick > 0.5) {
		c *= c;
		float l = max(c.r, max(c.g * 1.1, c.b));
		c *= smoothstep(0.58, 1.0, l) * mix(0.55, 1.0, smoothstep(0.0, 0.5, c.r - c.b));
		c = sqrt(c);
	}
	COLOR = vec4(c, 1.0);
}
