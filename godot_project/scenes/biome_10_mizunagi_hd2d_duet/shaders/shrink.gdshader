shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Halves a picture with a soft 9-tap filter; with pick = 1 it keeps only what is brighter than paper in the sun.
uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform float pick = 0.0;
uniform float knee = 1.0;

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(source_tex, 0));
	vec3 c = texture(source_tex, UV).rgb * 4.0;
	c += (texture(source_tex, UV + px * vec2(1.6, 0.0)).rgb + texture(source_tex, UV - px * vec2(1.6, 0.0)).rgb + texture(source_tex, UV + px * vec2(0.0, 1.6)).rgb + texture(source_tex, UV - px * vec2(0.0, 1.6)).rgb) * 2.0;
	c += texture(source_tex, UV + px * vec2(1.6, 1.6)).rgb + texture(source_tex, UV + px * vec2(-1.6, 1.6)).rgb + texture(source_tex, UV + px * vec2(1.6, -1.6)).rgb + texture(source_tex, UV + px * vec2(-1.6, -1.6)).rgb;
	c /= 16.0;
	if (pick > 0.5) {
		float hi = max(c.r, max(c.g, c.b));
		c *= max(hi - knee, 0.0) / max(hi, 0.001);
		c = min(c, vec3(6.0));
	}
	COLOR = vec4(c, 1.0);
}
